class ResourceItem {
  const ResourceItem({
    required this.id,
    required this.branchId,
    required this.name,
    required this.resourceType,
    required this.capacityUnits,
    required this.isActive,
  });

  final String id;
  final String branchId;
  final String name;
  final String resourceType;
  final int capacityUnits;
  final bool isActive;
}

class TimeBlockItem {
  const TimeBlockItem({
    required this.id,
    required this.branchId,
    this.resourceId,
    required this.startAt,
    required this.endAt,
    required this.reasonCode,
    this.note,
  });

  final String id;
  final String branchId;
  final String? resourceId;
  final DateTime startAt;
  final DateTime endAt;
  final String reasonCode;
  final String? note;
}

class ConflictNotice {
  const ConflictNotice({required this.conflicts});
  final List<String> conflicts;
}

class ResourcesOverview {
  const ResourcesOverview({
    required this.brandId,
    required this.branches,
    required this.resources,
    required this.timeBlocks,
  });

  final String brandId;
  final Map<String, String> branches;
  final List<ResourceItem> resources;
  final List<TimeBlockItem> timeBlocks;
}
