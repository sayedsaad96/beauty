class BrandProfileBranch {
  const BrandProfileBranch({
    required this.id,
    required this.name,
    this.addressText,
    required this.timezone,
    required this.isPrimary,
    required this.acceptsHomeService,
    this.hours = const [],
    this.coverageAreas = const [],
  });

  final String id;
  final String name;
  final String? addressText;
  final String timezone;
  final bool isPrimary;
  final bool acceptsHomeService;
  final List<BrandProfileHour> hours;
  final List<BrandProfileCoverage> coverageAreas;
}

class BrandProfileHour {
  const BrandProfileHour({
    required this.weekday,
    required this.opensAt,
    required this.closesAt,
  });

  final int weekday;
  final String opensAt;
  final String closesAt;
}

class BrandProfileCoverage {
  const BrandProfileCoverage({
    required this.areaId,
    required this.areaName,
    required this.travelFeeAmount,
    required this.travelBufferMin,
  });

  final String areaId;
  final String areaName;
  final num travelFeeAmount;
  final int travelBufferMin;
}

class BrandProfileService {
  const BrandProfileService({
    required this.branchServiceId,
    required this.branchId,
    required this.serviceId,
    required this.name,
    this.description,
    required this.priceAmount,
    required this.durationMin,
    required this.locationModes,
    required this.requiresApproval,
    required this.depositMode,
    required this.depositValue,
  });

  final String branchServiceId;
  final String branchId;
  final String serviceId;
  final String name;
  final String? description;
  final num priceAmount;
  final int durationMin;
  final List<String> locationModes;
  final bool requiresApproval;
  final String depositMode;
  final num depositValue;

  bool get acceptsHome => locationModes.contains('CLIENT_HOME');
  bool get hasDeposit => depositMode != 'NONE' && depositValue > 0;
}

class BrandProfileWork {
  const BrandProfileWork({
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

class BrandProfileReview {
  const BrandProfileReview({
    required this.id,
    required this.rating,
    this.body,
    required this.authorName,
    this.replyBody,
  });

  final String id;
  final int rating;
  final String? body;
  final String authorName;
  final String? replyBody;
}

class BrandProfileData {
  const BrandProfileData({
    required this.id,
    required this.slug,
    required this.brandType,
    required this.name,
    this.description,
    this.whatsappE164,
    this.sharePath,
    required this.branches,
    required this.services,
    required this.works,
    required this.reviews,
    this.verifiedRatingAverage,
    this.verifiedRatingCount = 0,
    this.ratingMinThreshold = 3,
    this.isSaved = false,
  });

  final String id;
  final String slug;
  final String brandType;
  final String name;
  final String? description;
  final String? whatsappE164;
  final String? sharePath;
  final List<BrandProfileBranch> branches;
  final List<BrandProfileService> services;
  final List<BrandProfileWork> works;
  final List<BrandProfileReview> reviews;
  final num? verifiedRatingAverage;
  final int verifiedRatingCount;
  final int ratingMinThreshold;
  final bool isSaved;

  bool get hasSufficientRatings =>
      verifiedRatingCount >= ratingMinThreshold &&
      verifiedRatingAverage != null;

  /// True when the same service is offered at different prices across branches.
  bool get pricesDifferAcrossBranches {
    final byService = <String, Set<num>>{};
    for (final s in services) {
      byService.putIfAbsent(s.serviceId, () => <num>{}).add(s.priceAmount);
    }
    return byService.values.any((prices) => prices.length > 1);
  }
}
