class HomeAreaChip {
  const HomeAreaChip({required this.id, required this.nameAr});

  final String id;
  final String nameAr;
}

class HomeCategoryItem {
  const HomeCategoryItem({
    required this.id,
    required this.slug,
    required this.nameAr,
  });

  final String id;
  final String slug;
  final String nameAr;
}

class HomeEditorialBanner {
  const HomeEditorialBanner({
    required this.id,
    required this.title,
    this.subtitle,
    required this.placement,
    this.coverPublicPath,
  });

  final String id;
  final String title;
  final String? subtitle;
  final String placement;
  final String? coverPublicPath;
}

class HomeLookCardItem {
  const HomeLookCardItem({
    required this.id,
    required this.brandId,
    this.title,
    required this.publicPath,
    required this.bookableNow,
    this.minPriceAmount,
  });

  final String id;
  final String brandId;
  final String? title;
  final String publicPath;
  final bool bookableNow;
  final num? minPriceAmount;
}

class HomeBrandSummary {
  const HomeBrandSummary({
    required this.id,
    required this.name,
    required this.brandType,
    this.coverPublicPath,
    this.minPrice,
    this.verifiedRatingAverage,
    this.verifiedRatingCount = 0,
  });

  final String id;
  final String name;
  final String brandType;
  final String? coverPublicPath;
  final num? minPrice;
  final num? verifiedRatingAverage;
  final int verifiedRatingCount;

  bool get isBeautyCenter => brandType == 'BEAUTY_CENTER';
}

class HomeRebookSuggestion {
  const HomeRebookSuggestion({
    required this.bookingId,
    required this.brandId,
    required this.branchId,
    required this.code,
  });

  final String bookingId;
  final String brandId;
  final String branchId;
  final String code;
}

class HomeFeedData {
  const HomeFeedData({
    required this.areas,
    required this.categories,
    required this.editorial,
    required this.trendingLooks,
    required this.artists,
    required this.centers,
    this.rebookSuggestion,
    this.isAuthenticated = false,
  });

  final List<HomeAreaChip> areas;
  final List<HomeCategoryItem> categories;
  final List<HomeEditorialBanner> editorial;
  final List<HomeLookCardItem> trendingLooks;
  final List<HomeBrandSummary> artists;
  final List<HomeBrandSummary> centers;
  final HomeRebookSuggestion? rebookSuggestion;
  final bool isAuthenticated;

  HomeEditorialBanner? get heroBanner =>
      editorial.where((b) => b.placement.toUpperCase() == 'HERO').firstOrNull;

  List<HomeEditorialBanner> get secondaryBanners => editorial
      .where((b) => b.placement.toUpperCase() == 'BANNER')
      .toList(growable: false);

  List<HomeEditorialBanner> get collections => editorial
      .where((b) => b.placement.toUpperCase() == 'COLLECTION')
      .toList(growable: false);
}
