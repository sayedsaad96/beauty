import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/verification/domain/verification_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VerificationCheckState {
  const VerificationCheckState({required this.result, this.expiresAt});

  final String result; // PENDING | PASSED | FAILED | EXPIRED | CANCELLED
  final DateTime? expiresAt;

  bool get isPassed =>
      result == 'PASSED' &&
      (expiresAt == null || expiresAt!.isAfter(DateTime.now().toUtc()));
  bool get isExpired =>
      result == 'EXPIRED' ||
      (result == 'PASSED' &&
          expiresAt != null &&
          !expiresAt!.isAfter(DateTime.now().toUtc()));
  bool get isFailed => result == 'FAILED' || result == 'CANCELLED';
}

abstract interface class VerificationRepository {
  Future<Result<String, CommandError>> startSession({required String intentId});

  Future<VerificationCheckState?> fetchLatestStatus();
}

final verificationRepositoryProvider = Provider<VerificationRepository>(
  (ref) =>
      SupabaseVerificationRepository(ref.watch(supabaseClientProvider), ref),
);

final verificationSdkProvider = Provider.family<VerificationSdk?, Env>(
  (ref, env) =>
      isFakeVerificationAllowed(env) ? FakeVerificationSdk(env: env) : null,
);

/// Read/start-only repository. Intentionally exposes NO method to set "passed".
final class SupabaseVerificationRepository implements VerificationRepository {
  SupabaseVerificationRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<Result<String, CommandError>> startSession({
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send('verification.start', const {}, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    final raw = res.value!.nextAction;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<dynamic, dynamic>) {
          final token =
              decoded['session_token'] as String? ??
              decoded['token'] as String?;
          if (token != null && token.isNotEmpty) {
            return Result.success(token);
          }
        }
      } catch (_) {
        // Fallback to entityId.
      }
    }
    return Result.success(res.value!.entityId);
  }

  @override
  Future<VerificationCheckState?> fetchLatestStatus() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;
    final rows = await _client
        .from('verification_checks')
        .select('result,expires_at')
        .eq('subject_user_id', userId)
        .order('created_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return VerificationCheckState(
      result: rows.first['result'] as String? ?? 'PENDING',
      expiresAt: DateTime.tryParse(rows.first['expires_at'] as String? ?? '')
          ?.toUtc(),
    );
  }
}
