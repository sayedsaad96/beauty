class BrandInsightsData {
  const BrandInsightsData({
    required this.brandId,
    required this.days,
    required this.hasExtendedAccess,
    required this.marketplaceCount,
    required this.brandLinkCount,
    required this.manualExternalCount,
    required this.confirmed,
    required this.completed,
    required this.cancelled,
    required this.noShow,
    required this.pendingRequests,
    this.returningPct,
    this.occupancyPct,
  });

  final String brandId;
  final int days;
  final bool hasExtendedAccess;
  final int marketplaceCount;
  final int brandLinkCount;
  final int manualExternalCount;
  final int confirmed;
  final int completed;
  final int cancelled;
  final int noShow;
  final int pendingRequests;
  final num? returningPct;
  final num? occupancyPct;
}
