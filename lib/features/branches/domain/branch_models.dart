class WorkingInterval {
  const WorkingInterval({
    required this.weekday,
    required this.opensAt,
    required this.closesAt,
  });

  final int weekday;
  final String opensAt;
  final String closesAt;

  Map<String, dynamic> toJson() => {
    'weekday': weekday,
    'opens_at': opensAt,
    'closes_at': closesAt,
  };
}

class CoverageZone {
  const CoverageZone({
    required this.areaId,
    required this.travelFee,
    required this.travelBufferMin,
  });

  final String areaId;
  final double travelFee;
  final int travelBufferMin;

  Map<String, dynamic> toJson() => {
    'area_id': areaId,
    'travel_fee': travelFee,
    'travel_buffer_min': travelBufferMin,
  };
}

class BranchModel {
  const BranchModel({
    required this.id,
    required this.brandId,
    required this.name,
    required this.status,
    required this.isPrimary,
    required this.acceptsHomeService,
    this.areaId,
    this.addressText,
    this.intervals = const [],
    this.zones = const [],
  });

  final String id;
  final String brandId;
  final String name;
  final String status;
  final bool isPrimary;
  final bool acceptsHomeService;
  final String? areaId;
  final String? addressText;
  final List<WorkingInterval> intervals;
  final List<CoverageZone> zones;
}

class BranchesOverview {
  const BranchesOverview({
    required this.brandId,
    required this.isBeautyCenter,
    required this.branches,
    required this.areas,
  });

  final String brandId;
  final bool isBeautyCenter;
  final List<BranchModel> branches;
  final Map<String, String> areas;
}

int _toMinutes(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return -1;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return -1;
  return h * 60 + m;
}

/// Returns true if any interval is invalid (closes <= opens) or overlaps
/// another interval on the same [weekday].
bool hasOverlappingIntervals(List<WorkingInterval> intervals) {
  final byDay = <int, List<(int, int)>>{};
  for (final item in intervals) {
    final start = _toMinutes(item.opensAt);
    final end = _toMinutes(item.closesAt);
    if (start < 0 || end < 0 || end <= start) return true;
    byDay.putIfAbsent(item.weekday, () => []).add((start, end));
  }
  for (final ranges in byDay.values) {
    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    for (var i = 1; i < ranges.length; i++) {
      if (ranges[i].$1 < ranges[i - 1].$2) return true;
    }
  }
  return false;
}
