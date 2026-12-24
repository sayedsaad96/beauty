class LookLinkedService {
  const LookLinkedService({
    required this.branchServiceId,
    required this.branchId,
    required this.branchName,
    required this.serviceName,
    required this.priceAmount,
    required this.durationMin,
    required this.isActive,
  });

  final String branchServiceId;
  final String branchId;
  final String branchName;
  final String serviceName;
  final num priceAmount;
  final int durationMin;
  final bool isActive;
}

class LookOtherWork {
  const LookOtherWork({
    required this.id,
    this.title,
    required this.publicPath,
    required this.bookableNow,
  });

  final String id;
  final String? title;
  final String publicPath;
  final bool bookableNow;
}

class LookDetailData {
  const LookDetailData({
    required this.id,
    required this.brandId,
    required this.brandName,
    required this.brandSlug,
    required this.publicPath,
    required this.bookableNow,
    required this.linkedServices,
    required this.otherWorks,
    this.title,
    this.caption,
    this.categoryName,
    this.sharePath,
    this.isSaved = false,
  });

  final String id;
  final String brandId;
  final String brandName;
  final String brandSlug;
  final String? title;
  final String? caption;
  final String? categoryName;
  final String publicPath;
  final String? sharePath;
  final bool bookableNow;
  final List<LookLinkedService> linkedServices;
  final List<LookOtherWork> otherWorks;
  final bool isSaved;

  bool get isLinked => linkedServices.isNotEmpty;
  List<LookLinkedService> get activeLinkedServices =>
      linkedServices.where((s) => s.isActive).toList(growable: false);
  bool get isActuallyBookable => bookableNow && activeLinkedServices.isNotEmpty;
}
