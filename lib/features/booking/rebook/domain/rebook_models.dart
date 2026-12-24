class RebookServiceDraft {
  const RebookServiceDraft({
    required this.sourceType,
    required this.sourceId,
    required this.brandId,
    this.branchId,
    this.branchServiceId,
    this.removedServices = const [],
  });

  final String sourceType;
  final String sourceId;
  final String brandId;
  final String? branchId;
  final String? branchServiceId;
  final List<String> removedServices;

  bool get hasRemovedServices => removedServices.isNotEmpty;
}
