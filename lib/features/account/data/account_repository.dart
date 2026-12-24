import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beauty/core/command/command_client.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/account/data/phone_change_guard.dart';
import 'package:beauty/features/account/domain/account_models.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class AccountRepository {
  Future<AccountProfile> fetchProfile();

  Future<Result<int, CommandError>> updateDisplayName({
    required String displayName,
    required String intentId,
    int? expectedVersion,
  });

  Future<Result<bool, AuthOtpError>> sendPhoneChangeReauth();
  Future<Result<bool, AuthOtpError>> verifyPhoneChangeReauth(String code);
  Future<Result<bool, AuthOtpError>> initiatePhoneChange(String newPhoneE164);

  Future<Result<bool, AuthOtpError>> verifyPhoneChange({
    required String newPhoneE164,
    required String code,
  });

  Future<Result<int, CommandError>> requestAccountDeletion({
    required String intentId,
    int? expectedVersion,
  });

  Future<Result<int, CommandError>> requestDataExport({
    required String intentId,
  });
}

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  final env = ref.watch(envProvider);
  final isolated = SupabaseClient(
    env.supabaseUrl,
    env.supabasePublishableKey,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  final repository = SupabaseAccountRepository(
    ref.watch(supabaseClientProvider),
    () => ref.read(commandClientProvider),
    isolated,
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this._client, this._commandClient, this._isolated) {
    _guard = PhoneChangeGuard(currentSession: _sessionKey);
    _authSubscription = _client.auth.onAuthStateChange.listen((event) {
      if (event.event == AuthChangeEvent.signedOut ||
          event.event == AuthChangeEvent.signedIn) {
        _guard.reset();
        _flow = null;
      }
    });
  }

  final SupabaseClient _client;
  final CommandClient Function() _commandClient;
  final SupabaseClient _isolated;
  late final PhoneChangeGuard _guard;
  late final StreamSubscription<AuthState> _authSubscription;
  int? _flow;
  String? _oldPhone;
  String? _actor;
  bool _busy = false;

  void dispose() {
    _guard.reset();
    unawaited(_authSubscription.cancel());
    unawaited(_isolated.dispose());
  }

  String? _sessionKey() {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    try {
      final parts = session.accessToken.split('.');
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      ) as Map<String, dynamic>;
      final id = claims['session_id'];
      return id is String && id.isNotEmpty ? '${session.user.id}:$id' : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Result<bool, AuthOtpError>> sendPhoneChangeReauth() async {
    if (_busy) return const Result.failure(AuthOtpError.unknown);
    final session = _client.auth.currentSession;
    final flow = _guard.startReauthentication();
    _flow = flow;
    _oldPhone = null;
    _actor = session?.user.id;
    if (flow == null || session == null) {
      return const Result.failure(AuthOtpError.unknown);
    }
    _busy = true;
    try {
      final user = (await _client.auth.getUser(session.accessToken)).user;
      final phone = user?.phone;
      if (phone == null ||
          phone.isEmpty ||
          user?.id != _actor ||
          !_guard.canVerifyReauthentication(flow)) {
        return const Result.failure(AuthOtpError.unknown);
      }
      await _isolated.auth.signInWithOtp(phone: phone, shouldCreateUser: false);
      if (!_guard.canVerifyReauthentication(flow)) {
        return const Result.failure(AuthOtpError.unknown);
      }
      _oldPhone = phone;
      return const Result.success(true);
    } on AuthException catch (error) {
      return Result.failure(mapAuthException(error, isVerify: false));
    } on SocketException {
      return const Result.failure(AuthOtpError.networkError);
    } on TimeoutException {
      return const Result.failure(AuthOtpError.networkError);
    } catch (_) {
      return const Result.failure(AuthOtpError.sendFailed);
    } finally {
      _busy = false;
    }
  }

  @override
  Future<Result<bool, AuthOtpError>> verifyPhoneChangeReauth(
    String code,
  ) async {
    final flow = _flow;
    final phone = _oldPhone;
    final actor = _actor;
    if (_busy ||
        flow == null ||
        phone == null ||
        actor == null ||
        !_guard.canVerifyReauthentication(flow)) {
      return const Result.failure(AuthOtpError.unknown);
    }
    _busy = true;
    try {
      final response = await _isolated.auth.verifyOTP(
        phone: phone,
        token: code,
        type: OtpType.sms,
      );
      if (!_guard.finishReauthentication(
        flow,
        matchesUser: response.session?.user.id == actor,
      )) {
        return const Result.failure(AuthOtpError.wrongCode);
      }
      return const Result.success(true);
    } on AuthException catch (error) {
      return Result.failure(mapAuthException(error, isVerify: true));
    } on SocketException {
      return const Result.failure(AuthOtpError.networkError);
    } on TimeoutException {
      return const Result.failure(AuthOtpError.networkError);
    } catch (_) {
      return const Result.failure(AuthOtpError.unknown);
    } finally {
      _busy = false;
    }
  }

  @override
  Future<AccountProfile> fetchProfile() async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw StateError('No active authenticated session.');
    }
    final row = await _client
        .from('profiles')
        .select('user_id, display_name, phone_e164, account_status, version')
        .eq('user_id', session.user.id)
        .single();
    return AccountProfile(
      userId: row['user_id'] as String,
      displayName: row['display_name'] as String?,
      phoneE164: row['phone_e164'] as String? ?? session.user.phone,
      accountStatus: row['account_status'] as String? ?? 'ACTIVE',
      version: ((row['version'] as num?) ?? 1).toInt(),
    );
  }

  @override
  Future<Result<int, CommandError>> updateDisplayName({
    required String displayName,
    required String intentId,
    int? expectedVersion,
  }) async {
    final result = await _commandClient().send(
      'account.updateProfile',
      {'display_name': displayName},
      intentId: intentId,
      expectedVersion: expectedVersion,
    );
    return result.isSuccess
        ? Result.success(result.value!.version)
        : Result.failure(result.error!);
  }

  @override
  Future<Result<bool, AuthOtpError>> initiatePhoneChange(
    String newPhoneE164,
  ) async {
    if (_busy) return const Result.failure(AuthOtpError.unknown);
    if (_isolated.auth.currentUser?.id != _actor ||
        !_guard.beginChange(newPhoneE164)) {
      return const Result.failure(AuthOtpError.expired);
    }
    _busy = true;
    var sent = false;
    try {
      await _isolated.auth.updateUser(UserAttributes(phone: newPhoneE164));
      if (!_guard.canVerify(newPhoneE164)) {
        return const Result.failure(AuthOtpError.unknown);
      }
      sent = true;
      return const Result.success(true);
    } on AuthException catch (error) {
      return Result.failure(mapAuthException(error, isVerify: false));
    } on SocketException {
      return const Result.failure(AuthOtpError.networkError);
    } on TimeoutException {
      return const Result.failure(AuthOtpError.networkError);
    } catch (_) {
      return const Result.failure(AuthOtpError.sendFailed);
    } finally {
      if (!sent) _guard.clearPending();
      _busy = false;
    }
  }

  @override
  Future<Result<bool, AuthOtpError>> verifyPhoneChange({
    required String newPhoneE164,
    required String code,
  }) async {
    if (_busy) return const Result.failure(AuthOtpError.unknown);
    if (_isolated.auth.currentUser?.id != _actor ||
        !_guard.canVerify(newPhoneE164)) {
      return const Result.failure(AuthOtpError.expired);
    }
    _busy = true;
    try {
      final response = await _isolated.auth.verifyOTP(
        phone: newPhoneE164,
        token: code,
        type: OtpType.phoneChange,
      );
      final verified = response.user ?? response.session?.user;
      if (!_guard.canVerify(newPhoneE164) ||
          verified?.id != _actor ||
          verified?.phone?.replaceFirst(RegExp(r'^\+'), '') !=
              newPhoneE164.replaceFirst(RegExp(r'^\+'), '')) {
        return const Result.failure(AuthOtpError.wrongCode);
      }
      _guard.reset();
      return const Result.success(true);
    } on AuthException catch (error) {
      return Result.failure(mapAuthException(error, isVerify: true));
    } on SocketException {
      return const Result.failure(AuthOtpError.networkError);
    } on TimeoutException {
      return const Result.failure(AuthOtpError.networkError);
    } catch (_) {
      return const Result.failure(AuthOtpError.unknown);
    } finally {
      _busy = false;
    }
  }

  @override
  Future<Result<int, CommandError>> requestAccountDeletion({
    required String intentId,
    int? expectedVersion,
  }) async {
    final result = await _commandClient().send(
      'account.requestDeletion',
      const <String, dynamic>{},
      intentId: intentId,
      expectedVersion: expectedVersion,
    );
    return result.isSuccess
        ? Result.success(result.value!.version)
        : Result.failure(result.error!);
  }

  @override
  Future<Result<int, CommandError>> requestDataExport({
    required String intentId,
  }) async {
    final result = await _commandClient().send(
      'account.requestDataExport',
      const <String, dynamic>{},
      intentId: intentId,
    );
    return result.isSuccess
        ? Result.success(result.value!.version)
        : Result.failure(result.error!);
  }
}
