import 'dart:async';
import 'dart:io';

import 'package:beauty/core/command/command_client.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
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

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => SupabaseAccountRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(commandClientProvider),
  ),
);

final class SupabaseAccountRepository implements AccountRepository {
  const SupabaseAccountRepository(this._client, this._commandClient);

  final SupabaseClient _client;
  final CommandClient _commandClient;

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
    final result = await _commandClient.send(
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
    try {
      await _client.auth.updateUser(UserAttributes(phone: newPhoneE164));
      return const Result.success(true);
    } on AuthException catch (error) {
      return Result.failure(mapAuthException(error, isVerify: false));
    } on SocketException {
      return const Result.failure(AuthOtpError.networkError);
    } on TimeoutException {
      return const Result.failure(AuthOtpError.networkError);
    } catch (_) {
      return const Result.failure(AuthOtpError.sendFailed);
    }
  }

  @override
  Future<Result<bool, AuthOtpError>> verifyPhoneChange({
    required String newPhoneE164,
    required String code,
  }) async {
    try {
      final response = await _client.auth.verifyOTP(
        phone: newPhoneE164,
        token: code,
        type: OtpType.phoneChange,
      );
      if (response.user == null && response.session == null) {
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
    }
  }

  @override
  Future<Result<int, CommandError>> requestAccountDeletion({
    required String intentId,
    int? expectedVersion,
  }) async {
    final result = await _commandClient.send(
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
    final result = await _commandClient.send(
      'account.requestDataExport',
      const <String, dynamic>{},
      intentId: intentId,
    );
    return result.isSuccess
        ? Result.success(result.value!.version)
        : Result.failure(result.error!);
  }
}
