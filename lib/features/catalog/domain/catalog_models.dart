class CatalogServiceItem {
  const CatalogServiceItem({
    required this.id,
    required this.brandId,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.isActive,
    this.description,
    this.branchConfigs = const [],
  });

  final String id;
  final String brandId;
  final String categoryId;
  final String categoryName;
  final String name;
  final bool isActive;
  final String? description;
  final List<BranchServiceConfig> branchConfigs;
}

class BranchServiceConfig {
  const BranchServiceConfig({
    required this.id,
    required this.branchId,
    required this.branchName,
    required this.serviceId,
    required this.priceAmount,
    required this.durationMin,
    required this.prepBufferMin,
    required this.cleanupBufferMin,
    required this.locationModes,
    required this.depositMode,
    required this.depositValue,
    required this.requiresApproval,
    required this.holdPolicy,
    required this.maxQuantity,
    required this.isActive,
    this.hasResourceRule = true,
    this.resourceType = 'CHAIR',
  });

  final String id;
  final String branchId;
  final String branchName;
  final String serviceId;
  final double priceAmount;
  final int durationMin;
  final int prepBufferMin;
  final int cleanupBufferMin;
  final List<String> locationModes;
  final String depositMode;
  final double depositValue;
  final bool requiresApproval;
  final String holdPolicy;
  final int maxQuantity;
  final bool isActive;
  final bool hasResourceRule;
  final String resourceType;
}

class CatalogOverview {
  const CatalogOverview({
    required this.brandId,
    required this.services,
    required this.categories,
    required this.branches,
    required this.canManageServices,
    required this.canManagePricing,
  });

  final String brandId;
  final List<CatalogServiceItem> services;
  final Map<String, String> categories;
  final Map<String, String> branches;
  final bool canManageServices;
  final bool canManagePricing;
}
