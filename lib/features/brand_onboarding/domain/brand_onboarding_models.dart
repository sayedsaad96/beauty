class LookupOption {
  const LookupOption({required this.id, required this.label});

  final String id;
  final String label;
}

class BrandDraft {
  const BrandDraft({
    required this.id,
    required this.brandType,
    required this.name,
    required this.slug,
    required this.status,
    required this.version,
    this.description,
    this.whatsappE164,
    this.primaryAreaId,
    this.logoMediaId,
    this.coverMediaId,
  });

  final String id;
  final String brandType;
  final String name;
  final String slug;
  final String status;
  final int version;
  final String? description;
  final String? whatsappE164;
  final String? primaryAreaId;
  final String? logoMediaId;
  final String? coverMediaId;

  bool get isBeautyCenter => brandType == 'BEAUTY_CENTER';
}

class BrandOnboardingBootstrap {
  const BrandOnboardingBootstrap({
    required this.areas,
    required this.categories,
    this.existingDraft,
  });

  final List<LookupOption> areas;
  final List<LookupOption> categories;
  final BrandDraft? existingDraft;
}
