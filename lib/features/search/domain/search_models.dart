class SearchFilterState {
  const SearchFilterState({
    this.query = '',
    this.kind = 'LOOK',
    this.areaId,
    this.categoryId,
    this.locationMode,
    this.priceMin,
    this.priceMax,
  });

  final String query;
  final String kind; // 'LOOK' or 'BRAND'
  final String? areaId;
  final String? categoryId;
  final String? locationMode; // 'IN_BRANCH' or 'CLIENT_HOME'
  final num? priceMin;
  final num? priceMax;

  bool get hasActiveFilters =>
      areaId != null ||
      categoryId != null ||
      locationMode != null ||
      priceMin != null ||
      priceMax != null;

  SearchFilterState copyWith({
    String? query,
    String? kind,
    String? areaId,
    bool clearArea = false,
    String? categoryId,
    bool clearCategory = false,
    String? locationMode,
    bool clearLocationMode = false,
    num? priceMin,
    bool clearPriceMin = false,
    num? priceMax,
    bool clearPriceMax = false,
  }) => SearchFilterState(
    query: query ?? this.query,
    kind: kind ?? this.kind,
    areaId: clearArea ? null : (areaId ?? this.areaId),
    categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
    locationMode: clearLocationMode
        ? null
        : (locationMode ?? this.locationMode),
    priceMin: clearPriceMin ? null : (priceMin ?? this.priceMin),
    priceMax: clearPriceMax ? null : (priceMax ?? this.priceMax),
  );

  SearchFilterState resetFilters() => SearchFilterState(query: '', kind: kind);
}

class SearchCatalogOption {
  const SearchCatalogOption({required this.id, required this.nameAr});

  final String id;
  final String nameAr;
}

class SearchCatalogItem {
  const SearchCatalogItem({
    required this.resultKind,
    required this.refId,
    required this.brandId,
    required this.name,
    this.coverPublicPath,
    this.lookPublicPath,
    this.primaryAreaId,
    this.minPrice,
    this.maxPrice,
    this.requiresDeposit = false,
    this.requiresApproval = false,
    this.verifiedRatingAverage,
    this.verifiedRatingCount = 0,
    this.nextCursor,
  });

  final String resultKind;
  final String refId;
  final String brandId;
  final String name;
  final String? coverPublicPath;
  final String? lookPublicPath;
  final String? primaryAreaId;
  final num? minPrice;
  final num? maxPrice;
  final bool requiresDeposit;
  final bool requiresApproval;
  final num? verifiedRatingAverage;
  final int verifiedRatingCount;
  final Map<String, dynamic>? nextCursor;

  bool get isLook => resultKind == 'LOOK';
}

class SearchPageResult {
  const SearchPageResult({
    required this.items,
    required this.nextCursor,
    required this.ratingMinThreshold,
  });

  final List<SearchCatalogItem> items;
  final Map<String, dynamic>? nextCursor;
  final int ratingMinThreshold;

  bool get hasMore => nextCursor != null;
}

class SearchReferenceData {
  const SearchReferenceData({
    required this.areas,
    required this.categories,
    this.ratingMinThreshold = 3,
  });

  final List<SearchCatalogOption> areas;
  final List<SearchCatalogOption> categories;
  final int ratingMinThreshold;
}
