enum AppExperience {
  guest,
  client,
  makeupArtist,
  beautyCenter,
  model;

  String get storageKey => name;

  static AppExperience? fromStorageKey(String? key) {
    for (final value in values) {
      if (value.storageKey == key) return value;
    }
    return null;
  }
}

class BrandMembershipCapability {
  const BrandMembershipCapability({
    required this.brandId,
    required this.brandName,
    required this.brandType,
    required this.memberRole,
    this.branchIds = const [],
    this.isTrusted = false,
  });

  final String brandId;
  final String brandName;
  final String brandType;
  final String memberRole;
  final List<String> branchIds;
  final bool isTrusted;

  bool get isBeautyCenter => brandType == 'BEAUTY_CENTER';

  AppExperience get experience =>
      isBeautyCenter ? AppExperience.beautyCenter : AppExperience.makeupArtist;

  factory BrandMembershipCapability.fromJson(Map<String, dynamic> json) {
    final rawBranches = json['branch_ids'];
    final branches = rawBranches is List
        ? rawBranches.whereType<String>().toList()
        : const <String>[];
    final trustStatus = json['trust_status'] as String?;
    final isTrusted =
        json['is_trusted'] == true ||
        trustStatus == 'ACTIVE' ||
        trustStatus == 'TRUSTED';
    return BrandMembershipCapability(
      brandId: json['brand_id'] as String? ?? '',
      brandName: json['brand_name'] as String? ?? '',
      brandType: json['brand_type'] as String? ?? 'MAKEUP_ARTIST',
      memberRole: json['member_role'] as String? ?? 'OWNER',
      branchIds: branches,
      isTrusted: isTrusted,
    );
  }
}

class UserCapabilities {
  const UserCapabilities({
    required this.isAuthenticated,
    this.isClient = false,
    this.brandMemberships = const [],
    this.isModel = false,
    this.isAdmin = false,
  });

  static const guest = UserCapabilities(isAuthenticated: false);

  final bool isAuthenticated;
  final bool isClient;
  final List<BrandMembershipCapability> brandMemberships;
  final bool isModel;
  final bool isAdmin;

  bool get hasMakeupArtist =>
      brandMemberships.any((m) => m.experience == AppExperience.makeupArtist);

  bool get hasBeautyCenter =>
      brandMemberships.any((m) => m.experience == AppExperience.beautyCenter);

  bool get hasAnyBrand => brandMemberships.isNotEmpty;

  bool get hasTrustedBrand => brandMemberships.any((m) => m.isTrusted);

  bool get canAccessCollaborations => isModel || hasTrustedBrand;

  bool supports(ActiveExperienceSelection selection) {
    if (!isAuthenticated) {
      return selection.experience == AppExperience.guest;
    }
    return switch (selection.experience) {
      AppExperience.guest => false,
      AppExperience.client => isClient,
      AppExperience.makeupArtist => brandMemberships.any(
        (m) =>
            m.experience == AppExperience.makeupArtist &&
            (selection.brandId == null || m.brandId == selection.brandId),
      ),
      AppExperience.beautyCenter => brandMemberships.any(
        (m) =>
            m.experience == AppExperience.beautyCenter &&
            (selection.brandId == null || m.brandId == selection.brandId),
      ),
      AppExperience.model => isModel,
    };
  }

  /// Resolves the active experience against server-returned capabilities.
  /// Local storage can only select among capabilities granted by the server.
  ActiveExperienceSelection resolve(ActiveExperienceSelection? preferred) {
    if (!isAuthenticated) {
      return const ActiveExperienceSelection(AppExperience.guest);
    }
    if (preferred != null && supports(preferred)) {
      return preferred;
    }
    if (isClient) {
      return const ActiveExperienceSelection(AppExperience.client);
    }
    if (brandMemberships.isNotEmpty) {
      final first = brandMemberships.first;
      return ActiveExperienceSelection(
        first.experience,
        brandId: first.brandId,
      );
    }
    if (isModel) {
      return const ActiveExperienceSelection(AppExperience.model);
    }
    return const ActiveExperienceSelection(AppExperience.client);
  }

  factory UserCapabilities.fromRow(Map<String, dynamic> row) {
    final rawMemberships = row['brand_memberships'];
    final memberships = <BrandMembershipCapability>[];
    if (rawMemberships is List) {
      for (final item in rawMemberships) {
        if (item is Map) {
          memberships.add(
            BrandMembershipCapability.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return UserCapabilities(
      isAuthenticated: true,
      isClient: row['is_client'] == true,
      brandMemberships: memberships,
      isModel: row['is_model'] == true,
      isAdmin: row['is_admin'] == true,
    );
  }
}

class ActiveExperienceSelection {
  const ActiveExperienceSelection(this.experience, {this.brandId});

  final AppExperience experience;
  final String? brandId;

  @override
  bool operator ==(Object other) =>
      other is ActiveExperienceSelection &&
      other.experience == experience &&
      other.brandId == brandId;

  @override
  int get hashCode => Object.hash(experience, brandId);
}
