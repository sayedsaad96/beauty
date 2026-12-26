import 'dart:async';
import 'dart:io';

import 'package:beauty/core/command/command_client.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class AuthRepository {
  AuthSessionSummary? currentSession();

  Future<Result<bool, AuthOtpError>> sendOtp(String phoneE164);

  Future<Result<AuthSessionSummary, AuthOtpError>> verifyOtp({
    required String phoneE164,
    required String code,
  });

  Future<AccountOnboardingStatus> fetchOnboardingStatus();

  Future<Result<int, CommandError>> updateDisplayName({
    required String displayName,
    required String intentId,
    int? expectedVersion,
  });

  Future<Result<int, CommandError>> acceptOnboardingConsents({
    required LegalDocument terms,
    required LegalDocument privacy,
    required String intentId,
    int? expectedVersion,
  });

  Future<void> signOut();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SupabaseAuthRepository(
    client: ref.watch(supabaseClientProvider),
    commandClient: ref.watch(commandClientProvider),
    legalDocumentsRepository: ref.watch(legalDocumentsRepositoryProvider),
    bookingDraftStore: ref.watch(bookingDraftStoreProvider),
    attributionTokenStore: ref.watch(attributionTokenStoreProvider),
  ),
);

/// Reactive sign-in status used by router guards and the account hub.
final currentAuthSessionProvider = Provider<AuthSessionSummary?>((ref) {
  ref.watch(supabaseAuthStateProvider);
  return ref.watch(authRepositoryProvider).currentSession();
});

final class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository({
    required SupabaseClient client,
    required CommandClient commandClient,
    required LegalDocumentsRepository legalDocumentsRepository,
    BookingDraftStore? bookingDraftStore,
    AttributionTokenStore? attributionTokenStore,
  }) : this._(
         client,
         commandClient,
         legalDocumentsRepository,
         bookingDraftStore,
         attributionTokenStore,
       );

  const SupabaseAuthRepository._(
    this._client,
    this._commandClient,
    this._legalDocumentsRepository,
    this._bookingDraftStore,
    this._attributionTokenStore,
  );

  final SupabaseClient _client;
  final CommandClient _commandClient;
  final LegalDocumentsRepository _legalDocumentsRepository;
  final BookingDraftStore? _bookingDraftStore;
  final AttributionTokenStore? _attributionTokenStore;

  Future<void> _clearBookingDraftQuietly() async {
    try {
      await _bookingDraftStore?.clear();
    } catch (_) {
      // Never block sign-out or account switch if local storage fails.
    }
  }

  Future<void> _clearAttributionTokensQuietly() async {
    try {
      await _attributionTokenStore?.clearAll();
    } catch (_) {
      // Never block sign-out if local storage fails.
    }
  }

  @override
  AuthSessionSummary? currentSession() {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    return AuthSessionSummary(
      userId: session.user.id,
      phoneE164: session.user.phone,
    );
  }

  @override
  Future<Result<bool, AuthOtpError>> sendOtp(String phoneE164) async {
    try {
      await _client.auth.signInWithOtp(phone: phoneE164);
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
  Future<Result<AuthSessionSummary, AuthOtpError>> verifyOtp({
    required String phoneE164,
    required String code,
  }) async {
    final previousUserId = _client.auth.currentSession?.user.id;
    try {
      final response = await _client.auth.verifyOTP(
        phone: phoneE164,
        token: code,
        type: OtpType.sms,
      );
      final user = response.user ?? response.session?.user;
      if (user == null) {
        return const Result.failure(AuthOtpError.wrongCode);
      }
      if (previousUserId != null && previousUserId != user.id) {
        await _clearBookingDraftQuietly();
      }
      return Result.success(
        AuthSessionSummary(userId: user.id, phoneE164: user.phone ?? phoneE164),
      );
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
  Future<AccountOnboardingStatus> fetchOnboardingStatus() async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw StateError('No active authenticated session.');
    }
    final userId = session.user.id;
    final profileRow = await _client
        .from('profiles')
        .select('display_name, phone_e164, version')
        .eq('user_id', userId)
        .maybeSingle();

    final consentsRows = await _client
        .from('user_consents')
        .select('consent_type, legal_document_id, granted')
        .eq('user_id', userId)
        .eq('granted', true);

    final latestLegal = await _legalDocumentsRepository
        .fetchLatestOnboardingDocuments();

    bool hasConsent(String type, String? requiredDocId) {
      for (final raw in consentsRows) {
        if (raw['consent_type'] != type || raw['granted'] != true) continue;
        if (requiredDocId == null) return true;
        if (raw['legal_document_id'] == requiredDocId) return true;
      }
      return false;
    }

    return AccountOnboardingStatus(
      userId: userId,
      profileVersion: ((profileRow?['version'] as num?) ?? 1).toInt(),
      displayName: profileRow?['display_name'] as String?,
      phoneE164: profileRow?['phone_e164'] as String? ?? session.user.phone,
      hasTermsConsent: hasConsent('TERMS', latestLegal?.terms.id),
      hasPrivacyConsent: hasConsent('PRIVACY', latestLegal?.privacy.id),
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
    if (result.isSuccess) {
      return Result.success(result.value!.version);
    }
    return Result.failure(result.error!);
  }

  @override
  Future<Result<int, CommandError>> acceptOnboardingConsents({
    required LegalDocument terms,
    required LegalDocument privacy,
    required String intentId,
    int? expectedVersion,
  }) async {
    final result = await _commandClient.send(
      'account.acceptConsents',
      {
        'consents': [
          {'consent_type': 'TERMS', 'legal_document_id': terms.id},
          {'consent_type': 'PRIVACY', 'legal_document_id': privacy.id},
        ],
      },
      intentId: intentId,
      expectedVersion: expectedVersion,
    );
    if (result.isSuccess) {
      return Result.success(result.value!.version);
    }
    return Result.failure(result.error!);
  }

  @override
  Future<void> signOut() async {
    await _clearBookingDraftQuietly();
    await _clearAttributionTokensQuietly();
    await _client.auth.signOut();
  }
}

AuthOtpError mapAuthException(AuthException error, {required bool isVerify}) {
  final code = (error.code ?? '').toLowerCase();
  final message = error.message.toLowerCase();
  final status = error.statusCode;

  if (status == '429' ||
      code == 'over_sms_send_rate_limit' ||
      code == 'over_request_rate_limit' ||
      message.contains('rate_limited') ||
      message.contains('rate limit') ||
      message.contains('too many')) {
    return AuthOtpError.rateLimited;
  }
  if (code == 'otp_expired' || message.contains('expired')) {
    return AuthOtpError.expired;
  }
  if (code == 'validation_failed' && !isVerify) {
    return AuthOtpError.invalidNumber;
  }
  if (code == 'sms_send_failed' ||
      code == 'phone_provider_disabled' ||
      code == 'otp_disabled' ||
      status == '503' ||
      status == '500') {
    return AuthOtpError.sendFailed;
  }
  if (isVerify) {
    if (code == 'invalid_credentials' ||
        code == 'bad_code_verifier' ||
        message.contains('invalid') ||
        message.contains('token') ||
        message.contains('otp')) {
      return AuthOtpError.wrongCode;
    }
    return AuthOtpError.unknown;
  }
  if (message.contains('invalid') && message.contains('phone')) {
    return AuthOtpError.invalidNumber;
  }
  if (message.contains('socket') ||
      message.contains('network') ||
      message.contains('failed host lookup')) {
    return AuthOtpError.networkError;
  }
  return AuthOtpError.sendFailed;
}
