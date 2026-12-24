import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LoyaltyFundingSource { brand, platform }

class LoyaltyOffer {
  const LoyaltyOffer({
    required this.id,
    required this.title,
    required this.description,
    required this.fundingSource,
    required this.remainingBudgetEgp,
    required this.validUntil,
    required this.eligibilityNote,
    this.isReviewReward = false,
  });

  final String id;
  final String title;
  final String description;
  final LoyaltyFundingSource fundingSource;
  final double remainingBudgetEgp;
  final DateTime validUntil;
  final String eligibilityNote;

  /// Offers may never incentivize or reward reviews (FR-RT08, AT-56).
  final bool isReviewReward;

  bool get isEligibleForDisplay => !isReviewReward && remainingBudgetEgp > 0;
}

/// Defaults to empty until backend loyalty endpoints are enabled.
final loyaltyOffersProvider = Provider<List<LoyaltyOffer>>((ref) => const []);
