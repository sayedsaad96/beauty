import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/loyalty/domain/loyalty_offer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class LoyaltyRepository {
  Future<List<LoyaltyOffer>> fetchOffers();

  Future<Result<String, CommandError>> redeemOffer({
    required String offerId,
    required String bookingId,
    required String intentId,
  });
}

LoyaltyOffer? mapLoyaltyOfferRow(Map<String, dynamic> row) {
  final isReviewReward = row['is_review_reward'] == true;
  if (isReviewReward) return null;
  final budget = (row['budget_egp'] as num?)?.toDouble() ?? 0;
  final spent = (row['spent_egp'] as num?)?.toDouble() ?? 0;
  final remaining = budget - spent;
  final validUntil = DateTime.tryParse(row['valid_until'] as String? ?? '');
  if (validUntil == null) return null;
  final source = row['funding_source'] == 'PLATFORM'
      ? LoyaltyFundingSource.platform
      : LoyaltyFundingSource.brand;
  final discount = (row['discount_egp'] as num?)?.toDouble() ?? 0;
  final maxPerUser = (row['max_per_user'] as num?)?.toInt() ?? 1;
  return LoyaltyOffer(
    id: row['id'] as String? ?? '',
    title: row['title'] as String? ?? '',
    description: '',
    fundingSource: source,
    remainingBudgetEgp: remaining > 0 ? remaining : 0,
    validUntil: validUntil.toUtc(),
    eligibilityNote:
        'خصم ${discount.toStringAsFixed(0)} ج.م · حد $maxPerUser لكل عميلة',
    isReviewReward: false,
  );
}

/// Reads active non-review-reward offers from `v_p1_loyalty_offers` (returns
/// empty while `loyalty_offers` flag is OFF).
class SupabaseLoyaltyRepository implements LoyaltyRepository {
  const SupabaseLoyaltyRepository(this._ref, [this._clientOverride]);

  final Ref _ref;
  final SupabaseClient? _clientOverride;

  SupabaseClient get _client =>
      _clientOverride ?? _ref.read(supabaseClientProvider);

  @override
  Future<List<LoyaltyOffer>> fetchOffers() async {
    final rows = await _client
        .from('v_p1_loyalty_offers')
        .select(
          'id,brand_id,funding_source,title,discount_egp,budget_egp,spent_egp,max_per_user,is_review_reward,valid_from,valid_until,offer_status',
        )
        .order('valid_until', ascending: true);
    return rows
        .map((r) => mapLoyaltyOfferRow(Map<String, dynamic>.from(r)))
        .whereType<LoyaltyOffer>()
        .where((o) => o.isEligibleForDisplay)
        .toList(growable: false);
  }

  @override
  Future<Result<String, CommandError>> redeemOffer({
    required String offerId,
    required String bookingId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'loyalty.redeemOffer',
          {'booking_id': bookingId},
          aggregateId: offerId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}

final loyaltyRepositoryProvider = Provider<LoyaltyRepository?>((ref) {
  try {
    ref.watch(supabaseClientProvider);
    return SupabaseLoyaltyRepository(ref);
  } catch (_) {
    return null;
  }
});

final loyaltyOffersAsyncProvider = FutureProvider<List<LoyaltyOffer>>((
  ref,
) async {
  final enabled = ref
      .watch(featureFlagsProvider)
      .value
      .isEnabled('loyalty_offers');
  if (!enabled) return const [];
  final provided = ref.watch(loyaltyOffersProvider);
  if (provided.isNotEmpty) return provided;
  final repo = ref.watch(loyaltyRepositoryProvider);
  if (repo == null) return const [];
  final raw = await repo.fetchOffers();
  return raw.where((o) => o.isEligibleForDisplay).toList(growable: false);
});
