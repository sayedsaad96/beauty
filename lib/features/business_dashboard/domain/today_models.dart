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

class TodayCollabCounts {
  const TodayCollabCounts({
    this.pendingApplications = 0,
    this.awaitingBrandSignature = 0,
    this.deliverablesDue = 0,
    this.upcomingSessions = 0,
  });

  final int pendingApplications;
  final int awaitingBrandSignature;
  final int deliverablesDue;
  final int upcomingSessions;

  bool get hasAny =>
      pendingApplications > 0 ||
      awaitingBrandSignature > 0 ||
      deliverablesDue > 0 ||
      upcomingSessions > 0;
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
    this.collabCounts = const TodayCollabCounts(),
  });

  final String brandId;
  final List<TodayBranchOption> branches;
  final int todayBookingCount;
  final List<TodayActionItem> pendingActions;
  final TodayOriginCounts originCounts;
  final DateTime? grantExpiresAt;
  final bool hasExpiringGrant;
  final TodayCollabCounts collabCounts;
}
