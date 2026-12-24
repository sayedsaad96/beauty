import 'dart:typed_data';

enum MediaUploadState { idle, compressing, uploading, finalizing, failed, done }

class PortfolioCategoryOption {
  const PortfolioCategoryOption({required this.id, required this.nameAr});

  final String id;
  final String nameAr;
}

class PortfolioBranchServiceOption {
  const PortfolioBranchServiceOption({
    required this.id,
    required this.branchId,
    required this.branchName,
    required this.serviceName,
    required this.priceAmount,
    required this.durationMin,
    required this.isActive,
  });

  final String id;
  final String branchId;
  final String branchName;
  final String serviceName;
  final num priceAmount;
  final int durationMin;
  final bool isActive;
}

class PortfolioItemModel {
  const PortfolioItemModel({
    required this.id,
    required this.brandId,
    required this.mediaAssetId,
    required this.publishStatus,
    required this.sort,
    required this.version,
    this.title,
    this.caption,
    this.categoryId,
    this.publicPath,
    this.linkedBranchServiceIds = const [],
  });

  final String id;
  final String brandId;
  final String mediaAssetId;
  final String? title;
  final String? caption;
  final String? categoryId;
  final String publishStatus;
  final String? publicPath;
  final int sort;
  final int version;
  final List<String> linkedBranchServiceIds;

  bool get isDraft => publishStatus == 'DRAFT';
  bool get isPublished => publishStatus == 'PUBLISHED';
  bool get isHidden => publishStatus == 'HIDDEN';
}

class PortfolioQuotaInfo {
  const PortfolioQuotaInfo({required this.used, required this.max});

  final int used;
  final int max;

  bool get isOverLimit => used >= max;
  double get ratio => max <= 0 ? 1 : (used / max).clamp(0, 1).toDouble();
}

class PortfolioManageOverview {
  const PortfolioManageOverview({
    required this.brandId,
    required this.canManageMedia,
    required this.items,
    required this.branchServices,
    required this.categories,
    required this.quota,
    this.rightsDocumentId,
    this.rightsDocumentTitle,
    this.rightsDocumentBody,
  });

  final String brandId;
  final bool canManageMedia;
  final List<PortfolioItemModel> items;
  final List<PortfolioBranchServiceOption> branchServices;
  final List<PortfolioCategoryOption> categories;
  final PortfolioQuotaInfo quota;
  final String? rightsDocumentId;
  final String? rightsDocumentTitle;
  final String? rightsDocumentBody;
}

class PendingPortfolioUpload {
  const PendingPortfolioUpload({
    required this.intentId,
    required this.sourceBytes,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.mimeType,
    this.title,
    this.caption,
    this.categoryId,
  });

  final String intentId;
  final Uint8List sourceBytes;
  final int sourceWidth;
  final int sourceHeight;
  final String mimeType;
  final String? title;
  final String? caption;
  final String? categoryId;
}

class MediaUploadUrls {
  const MediaUploadUrls({required this.fullUrl, required this.thumbUrl});

  final String fullUrl;
  final String thumbUrl;
}
