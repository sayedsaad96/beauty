import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/account/preferences/data/preferences_repository.dart';
import 'package:beauty/features/follow/domain/follow_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

abstract interface class FollowDigestRepository {
  Future<Set<String>> fetchFollowedBrandIds();

  Future<Result<String, CommandError>> setBrandFollow({
    required String brandId,
    required bool follow,
    required bool digestOptIn,
    required String intentId,
  });

  Future<WeeklyDigestPreferences> fetchDigestPreferences();

  Future<Result<bool, CommandError>> saveDigestOptIn({
    required bool optIn,
    required Set<String> followedBrandIds,
    required String intentId,
  });
}

class SupabaseFollowDigestRepository implements FollowDigestRepository {
  const SupabaseFollowDigestRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;
  static const _uuid = Uuid();

  @override
  Future<Set<String>> fetchFollowedBrandIds() async {
    if (_client.auth.currentUser == null) return const {};
    final rows = await _client.from('v_my_brand_follows').select('brand_id');
    return rows
        .map((r) => r['brand_id'])
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  @override
  Future<Result<String, CommandError>> setBrandFollow({
    required String brandId,
    required bool follow,
    required bool digestOptIn,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'follow.toggleBrand',
          {'follow': follow, 'digest_opt_in': digestOptIn},
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<WeeklyDigestPreferences> fetchDigestPreferences() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const WeeklyDigestPreferences();

    var anyFollowDigest = false;
    try {
      final followRows = await _client
          .from('v_my_brand_follows')
          .select('digest_opt_in');
      anyFollowDigest = followRows.any((r) => r['digest_opt_in'] == true);
    } catch (_) {
      anyFollowDigest = false;
    }

    Map<String, dynamic>? prefRow;
    try {
      final row = await _client
          .from('engagement_preferences')
          .select(
            'marketing_opt_in,quiet_hours_start,quiet_hours_end,weekly_marketing_cap',
          )
          .eq('user_id', userId)
          .maybeSingle();
      prefRow = row == null ? null : Map<String, dynamic>.from(row);
    } catch (_) {
      prefRow = null;
    }

    final marketingOptIn = prefRow?['marketing_opt_in'] == true;
    final hasQuietHours =
        prefRow?['quiet_hours_start'] != null &&
        prefRow?['quiet_hours_end'] != null;
    final rawCap = (prefRow?['weekly_marketing_cap'] as num?)?.toInt();

    return WeeklyDigestPreferences(
      optIn: anyFollowDigest || marketingOptIn,
      respectQuietHours: prefRow == null ? true : hasQuietHours,
      maxPerWeek: rawCap != null && rawCap > 0 ? rawCap : 1,
    );
  }

  @override
  Future<Result<bool, CommandError>> saveDigestOptIn({
    required bool optIn,
    required Set<String> followedBrandIds,
    required String intentId,
  }) async {
    CommandError? firstError;
    for (final brandId in followedBrandIds) {
      final res = await setBrandFollow(
        brandId: brandId,
        follow: true,
        digestOptIn: optIn,
        intentId: _uuid.v4(),
      );
      if (!res.isSuccess) {
        firstError ??= res.error;
      }
    }

    try {
      final prefsRepo = _ref.read(preferencesRepositoryProvider);
      final current = await prefsRepo.fetchPreferences();
      if (current.marketingOptIn != optIn) {
        final updateRes = await prefsRepo.updatePreferences(
          data: EngagementPreferencesData(
            version: current.version,
            collaborationOperational: current.collaborationOperational,
            rebookRemindersOptIn: current.rebookRemindersOptIn,
            marketingOptIn: optIn,
            quietHoursStart: current.quietHoursStart,
            quietHoursEnd: current.quietHoursEnd,
            weeklyMarketingCap: current.weeklyMarketingCap,
            analyticsEnabled: current.analyticsEnabled,
            privacyDocId: current.privacyDocId,
          ),
          intentId: intentId,
        );
        if (!updateRes.isSuccess) {
          firstError ??= updateRes.error;
        }
      }
    } catch (_) {
      // Ignore missing engagement_preferences row if user has no row yet.
    }

    if (firstError != null) return Result.failure(firstError);
    return Result.success(optIn);
  }
}

final followDigestRepositoryProvider = Provider<FollowDigestRepository?>((ref) {
  try {
    ref.watch(supabaseAuthStateProvider);
    final client = ref.watch(supabaseClientProvider);
    return SupabaseFollowDigestRepository(ref, client);
  } catch (_) {
    return null;
  }
});
