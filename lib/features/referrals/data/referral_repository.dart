import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/referrals/domain/referral_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

abstract interface class ReferralRepository {
  Future<ReferralProgramState> fetchProgramState();

  Future<Result<String, CommandError>> claimReferral({
    required String code,
    required String deviceFingerprint,
    required String intentId,
  });
}

ReferralProgramState mapReferralProgramRow(Map<String, dynamic>? row) {
  if (row == null) {
    return const ReferralProgramState(
      referralCode: '',
      usedCount: 0,
      maxRewards: 5,
      termsAccepted: false,
    );
  }
  return ReferralProgramState(
    referralCode: row['referral_code'] as String? ?? '',
    usedCount: (row['used_count'] as num?)?.toInt() ?? 0,
    maxRewards: (row['max_rewards'] as num?)?.toInt() ?? 5,
    termsAccepted: row['terms_accepted'] == true,
  );
}

/// Reads current user's referral program state from `v_my_referral_program`
/// (returns empty while `verified_referral_program` flag is OFF).
class SupabaseReferralRepository implements ReferralRepository {
  const SupabaseReferralRepository(this._ref, [this._clientOverride]);

  final Ref _ref;
  final SupabaseClient? _clientOverride;

  SupabaseClient get _client =>
      _clientOverride ?? _ref.read(supabaseClientProvider);

  @override
  Future<ReferralProgramState> fetchProgramState() async {
    final rows = await _client
        .from('v_my_referral_program')
        .select('referral_code,used_count,max_rewards,terms_accepted')
        .limit(1);
    return mapReferralProgramRow(
      rows.isEmpty ? null : Map<String, dynamic>.from(rows.first),
    );
  }

  @override
  Future<Result<String, CommandError>> claimReferral({
    required String code,
    required String deviceFingerprint,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send('referral.claim', {
      'code': code.trim().toUpperCase(),
      'device_fingerprint': deviceFingerprint,
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}

final referralRepositoryProvider = Provider<ReferralRepository?>((ref) {
  try {
    ref.watch(supabaseClientProvider);
    return SupabaseReferralRepository(ref);
  } catch (_) {
    return null;
  }
});

final referralProgramAsyncProvider = FutureProvider<ReferralProgramState>((
  ref,
) async {
  final enabled = ref
      .watch(featureFlagsProvider)
      .value
      .isEnabled('verified_referral_program');
  final provided = ref.watch(referralProgramProvider);
  if (!enabled || provided.referralCode.isNotEmpty) return provided;
  final repo = ref.watch(referralRepositoryProvider);
  if (repo == null) return provided;
  return repo.fetchProgramState();
});

const _referralFingerprintKey = 'beauty_referral_device_fp_v1';

/// Lazily reads or generates a device fingerprint only when the user submits
/// a referral claim (never during widget `build()` or `initState()`).
final referralDeviceFingerprintProvider = Provider<Future<String> Function()>((
  ref,
) {
  return () async {
    const storage = FlutterSecureStorage();
    final existing = await storage.read(key: _referralFingerprintKey);
    if (existing != null && existing.trim().isNotEmpty) return existing;
    final generated = const Uuid().v4();
    await storage.write(key: _referralFingerprintKey, value: generated);
    return generated;
  };
});
