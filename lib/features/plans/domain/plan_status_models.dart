class BrandEntitlementStatus {
  const BrandEntitlementStatus({
    required this.brandId,
    required this.source,
    required this.portfolioUsed,
    required this.portfolioMax,
    required this.branchesUsed,
    required this.branchesMax,
    required this.managersUsed,
    required this.managersMax,
    required this.castingsUsed,
    required this.castingsMax,
    required this.insightsLevel,
    this.expiresAt,
    this.hasExpiredGrant = false,
  });

  final String brandId;
  final String source;
  final int portfolioUsed;
  final int portfolioMax;
  final int branchesUsed;
  final int branchesMax;
  final int managersUsed;
  final int managersMax;
  final int castingsUsed;
  final int castingsMax;
  final String insightsLevel;
  final DateTime? expiresAt;
  final bool hasExpiredGrant;

  bool get isFree => source == 'FREE_BASE';
  bool get isGrant => source == 'PROMOTIONAL_GRANT';
  bool get isTrial => source == 'TRIAL';
  bool get isExtendedInsights => insightsLevel == 'EXTENDED_90D';

  int? daysRemaining(DateTime now) {
    final end = expiresAt;
    if (end == null) return null;
    final diff = end.difference(now);
    if (diff.isNegative) return 0;
    return (diff.inHours / 24).ceil();
  }
}
