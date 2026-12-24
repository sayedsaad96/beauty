class DirectoryAreaOption {
  const DirectoryAreaOption({required this.id, required this.name});

  final String id;
  final String name;
}

class DirectoryFilter {
  const DirectoryFilter({
    this.areaId,
    this.workType,
    this.compensationType,
    this.hasOpenCall = false,
  });

  final String? areaId;
  final String? workType;
  final String? compensationType;
  final bool hasOpenCall;

  DirectoryFilter copyWith({
    String? areaId,
    bool clearArea = false,
    String? workType,
    bool clearWorkType = false,
    String? compensationType,
    bool clearComp = false,
    bool? hasOpenCall,
  }) => DirectoryFilter(
    areaId: clearArea ? null : (areaId ?? this.areaId),
    workType: clearWorkType ? null : (workType ?? this.workType),
    compensationType: clearComp
        ? null
        : (compensationType ?? this.compensationType),
    hasOpenCall: hasOpenCall ?? this.hasOpenCall,
  );
}

class DirectoryModelSummary {
  const DirectoryModelSummary({
    required this.modelUserId,
    required this.displayName,
    this.areaId,
    this.workTypes = const [],
    this.hasOpenCall = false,
    this.compensationType,
  });

  final String modelUserId;
  final String displayName;
  final String? areaId;
  final List<String> workTypes;
  final bool hasOpenCall;
  final String? compensationType;

  factory DirectoryModelSummary.fromJson(Map<String, dynamic> json) =>
      DirectoryModelSummary(
        modelUserId: json['model_user_id'] as String? ?? '',
        displayName: json['display_name'] as String? ?? '',
        areaId: json['area_id'] as String?,
        workTypes: (json['work_types'] as List? ?? const [])
            .whereType<String>()
            .toList(growable: false),
        hasOpenCall: json['has_open_call'] == true,
        compensationType: json['compensation_type'] as String?,
      );
}

class DirectorySearchResult {
  const DirectorySearchResult({
    required this.items,
    this.nextOffset,
    this.quotaResetAt,
    this.isQuotaReached = false,
    this.isForbidden = false,
  });

  final List<DirectoryModelSummary> items;
  final int? nextOffset;
  final String? quotaResetAt;
  final bool isQuotaReached;
  final bool isForbidden;

  bool get canLoadMore => nextOffset != null && nextOffset! <= 200;
}

class DirectoryPortfolioItem {
  const DirectoryPortfolioItem({
    required this.id,
    this.caption,
    this.workType,
    this.thumbnailUrl,
  });

  final String id;
  final String? caption;
  final String? workType;
  final String? thumbnailUrl;

  factory DirectoryPortfolioItem.fromJson(Map<String, dynamic> json) =>
      DirectoryPortfolioItem(
        id: json['id'] as String? ?? '',
        caption: json['caption'] as String?,
        workType: json['work_type'] as String?,
        thumbnailUrl: json['thumbnail_url'] as String?,
      );
}

class DirectoryOpenCall {
  const DirectoryOpenCall({
    this.projectTypes = const [],
    this.availabilityNote,
    this.compensationType,
    this.bio,
  });

  final List<String> projectTypes;
  final String? availabilityNote;
  final String? compensationType;
  final String? bio;

  factory DirectoryOpenCall.fromJson(Map<String, dynamic> json) =>
      DirectoryOpenCall(
        projectTypes: (json['project_types'] as List? ?? const [])
            .whereType<String>()
            .toList(growable: false),
        availabilityNote: json['availability_note'] as String?,
        compensationType: json['compensation_type'] as String?,
        bio: json['bio'] as String?,
      );
}

class DirectoryModelProfile {
  const DirectoryModelProfile({
    required this.modelUserId,
    required this.displayName,
    this.areaId,
    this.bio,
    this.workTypes = const [],
    this.compensationPreference,
    this.profilePhotoUrl,
    this.eligibleToConfirm = 'PENDING',
    this.ratingAverage,
    this.ratingSampleSize = 0,
    this.openCall,
    this.portfolio = const [],
    this.portfolioNextOffset,
  });

  final String modelUserId;
  final String displayName;
  final String? areaId;
  final String? bio;
  final List<String> workTypes;
  final String? compensationPreference;
  final String? profilePhotoUrl;
  final String eligibleToConfirm;
  final double? ratingAverage;
  final int ratingSampleSize;
  final DirectoryOpenCall? openCall;
  final List<DirectoryPortfolioItem> portfolio;
  final int? portfolioNextOffset;

  bool get isReadyToConfirm => eligibleToConfirm == 'YES';
  bool get hasVerifiedAverage => ratingAverage != null && ratingSampleSize > 0;

  factory DirectoryModelProfile.fromJson(Map<String, dynamic> json) {
    final rating = json['rating'];
    double? avg;
    var sample = 0;
    if (rating is Map) {
      final rawAvg = rating['average'];
      if (rawAvg is num) avg = rawAvg.toDouble();
      sample = (rating['sample_size'] as num?)?.toInt() ?? 0;
    }
    final openCallRaw = json['open_call'];
    return DirectoryModelProfile(
      modelUserId: json['model_user_id'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      areaId: json['area_id'] as String?,
      bio: json['bio'] as String?,
      workTypes: (json['work_types'] as List? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      compensationPreference: json['compensation_preference'] as String?,
      profilePhotoUrl: json['profile_photo_url'] as String?,
      eligibleToConfirm: json['eligible_to_confirm'] as String? ?? 'PENDING',
      ratingAverage: avg,
      ratingSampleSize: sample,
      openCall: openCallRaw is Map
          ? DirectoryOpenCall.fromJson(Map<String, dynamic>.from(openCallRaw))
          : null,
      portfolio: (json['portfolio'] as List? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (e) =>
                DirectoryPortfolioItem.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
      portfolioNextOffset: (json['portfolio_next_offset'] as num?)?.toInt(),
    );
  }
}

class DirectoryProfileResult {
  const DirectoryProfileResult({
    this.profile,
    this.quotaResetAt,
    this.isQuotaReached = false,
    this.isForbidden = false,
    this.isNotFound = false,
  });

  final DirectoryModelProfile? profile;
  final String? quotaResetAt;
  final bool isQuotaReached;
  final bool isForbidden;
  final bool isNotFound;
}

class InviteCastingOption {
  const InviteCastingOption({
    required this.id,
    required this.title,
    required this.status,
  });

  final String id;
  final String title;
  final String status;
}
