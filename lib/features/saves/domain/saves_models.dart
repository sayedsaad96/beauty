class SavedItemModel {
  const SavedItemModel({
    required this.targetType, // 'LOOK' or 'BRAND'
    required this.targetId,
    required this.available,
    this.brandId,
    this.brandSlug,
    this.brandType,
    this.brandName,
    this.lookTitle,
    this.bookableNow = false,
  });

  final String targetType;
  final String targetId;
  final bool available;
  final String? brandId;
  final String? brandSlug;
  final String? brandType;
  final String? brandName;
  final String? lookTitle;
  final bool bookableNow;

  bool get isLook => targetType == 'LOOK';
  bool get isBrand => targetType == 'BRAND';
  bool get isBeautyCenter => brandType == 'BEAUTY_CENTER';
}

class RecentlyViewedItem {
  const RecentlyViewedItem({
    required this.targetType,
    required this.targetId,
    required this.title,
  });

  final String targetType;
  final String targetId;
  final String title;
}
