class TodayBranchOption {
  const TodayBranchOption({required this.id, required this.name});

  final String id;
  final String name;
}

class TodayActionItem {
  const TodayActionItem({
    required this.bookingId,
    required this.branchId,
    required this.code,
    required this.bookingStatus,
    required this.kind, // 'APPROVAL', 'DEPOSIT', 'HOLD_EXPIRING'
    required this.scheduledStartAt,
  });

  final String bookingId;
  final String branchId;
  final String code;
  final String bookingStatus;
  final String kind;
  final DateTime scheduledStartAt;
}

class TodayOriginCounts {
  const TodayOriginCounts({
    this.marketplace = 0,
    this.brandShareLink = 0,
    this.manualExternal = 0,
  });

  final int marketplace;
  final int brandShareLink;
  final int manualExternal;

  int get total => marketplace + brandShareLink + manualExternal;
}

class TodayDashboardData {
  const TodayDashboardData({
    required this.brandId,
    required this.branches,
    required this.todayBookingCount,
    required this.pendingActions,
    required this.originCounts,
    this.grantExpiresAt,
    this.hasExpiringGrant = false,
  });

  final String brandId;
  final List<TodayBranchOption> branches;
  final int todayBookingCount;
  final List<TodayActionItem> pendingActions;
  final TodayOriginCounts originCounts;
  final DateTime? grantExpiresAt;
  final bool hasExpiringGrant;
}
