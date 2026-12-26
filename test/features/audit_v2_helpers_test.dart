import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/features/loyalty/data/loyalty_repository.dart';
import 'package:beauty/features/referrals/data/referral_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(initializeTimeFormatting);

  test('branchLocalToUtc and formatBranchIsoDate handle midnight and Cairo DST transitions', () {
    // Winter (UTC+2): 00:30 local Dec 31 = 22:30 UTC Dec 30.
    final winterUtc = branchLocalToUtc(
      year: 2026,
      month: 12,
      day: 31,
      hour: 0,
      minute: 30,
      timeZone: 'Africa/Cairo',
    );
    expect(winterUtc, DateTime.utc(2026, 12, 30, 22, 30));
    expect(
      formatBranchIsoDate(winterUtc, timeZone: 'Africa/Cairo'),
      '2026-12-31',
    );

    // Summer DST (UTC+3): 15:00 local Jul 15 = 12:00 UTC Jul 15.
    final summerUtc = branchLocalToUtc(
      year: 2026,
      month: 7,
      day: 15,
      hour: 15,
      minute: 0,
      timeZone: 'Africa/Cairo',
    );
    expect(summerUtc, DateTime.utc(2026, 7, 15, 12));
    expect(
      formatBranchIsoDate(summerUtc, timeZone: 'Africa/Cairo'),
      '2026-07-15',
    );
  });

  test(
    'mapLoyaltyOfferRow excludes review rewards and computes remaining budget',
    () {
      final valid = mapLoyaltyOfferRow({
        'id': 'lo-1',
        'funding_source': 'BRAND',
        'title': 'خصم العودة',
        'discount_egp': 100,
        'budget_egp': 1000,
        'spent_egp': 250,
        'max_per_user': 2,
        'is_review_reward': false,
        'valid_until': '2027-01-01T00:00:00Z',
      });
      expect(valid, isNotNull);
      expect(valid!.remainingBudgetEgp, 750);
      expect(valid.isReviewReward, isFalse);

      final reviewReward = mapLoyaltyOfferRow({
        'id': 'lo-2',
        'funding_source': 'BRAND',
        'title': 'مكافأة تقييم',
        'discount_egp': 50,
        'budget_egp': 500,
        'spent_egp': 0,
        'is_review_reward': true,
        'valid_until': '2027-01-01T00:00:00Z',
      });
      expect(reviewReward, isNull);
    },
  );

  test('mapReferralProgramRow maps empty and active rows safely', () {
    final empty = mapReferralProgramRow(null);
    expect(empty.referralCode, isEmpty);
    expect(empty.canShare, isFalse);

    final active = mapReferralProgramRow({
      'referral_code': 'BEAUTY26',
      'used_count': 2,
      'max_rewards': 5,
      'terms_accepted': true,
    });
    expect(active.referralCode, 'BEAUTY26');
    expect(active.usedCount, 2);
    expect(active.maxRewards, 5);
    expect(active.canShare, isTrue);
  });
}
