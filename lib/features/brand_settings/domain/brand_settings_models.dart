class BrandSettingsModel {
  const BrandSettingsModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.brandType,
    required this.brandStatus,
    required this.trustStatus,
    required this.version,
    required this.isOwner,
    required this.canManageSettings,
    required this.canManageMedia,
    required this.canManageServices,
    required this.canManageResources,
    required this.canManageTeam,
    this.description,
    this.whatsappE164,
    this.shareUrl,
    this.freeCancelHours = 24,
    this.freeRescheduleHours = 12,
    this.depositInstructions,
    this.policyVersion = 1,
  });

  final String id;
  final String name;
  final String slug;
  final String brandType;
  final String brandStatus;
  final String trustStatus;
  final int version;
  final bool isOwner;
  final bool canManageSettings;
  final bool canManageMedia;
  final bool canManageServices;
  final bool canManageResources;
  final bool canManageTeam;
  final String? description;
  final String? whatsappE164;
  final String? shareUrl;
  final int freeCancelHours;
  final int freeRescheduleHours;
  final String? depositInstructions;
  final int policyVersion;

  bool get isPublished => brandStatus == 'PUBLISHED';
  bool get isDraft => brandStatus == 'DRAFT';
  bool get slugEditable => isDraft;

  BrandSettingsModel copyWith({
    String? name,
    String? slug,
    String? brandStatus,
    int? version,
    String? description,
    String? whatsappE164,
    String? shareUrl,
    int? freeCancelHours,
    int? freeRescheduleHours,
    String? depositInstructions,
    int? policyVersion,
  }) => BrandSettingsModel(
    id: id,
    name: name ?? this.name,
    slug: slug ?? this.slug,
    brandType: brandType,
    brandStatus: brandStatus ?? this.brandStatus,
    trustStatus: trustStatus,
    version: version ?? this.version,
    isOwner: isOwner,
    canManageSettings: canManageSettings,
    canManageMedia: canManageMedia,
    canManageServices: canManageServices,
    canManageResources: canManageResources,
    canManageTeam: canManageTeam,
    description: description ?? this.description,
    whatsappE164: whatsappE164 ?? this.whatsappE164,
    shareUrl: shareUrl ?? this.shareUrl,
    freeCancelHours: freeCancelHours ?? this.freeCancelHours,
    freeRescheduleHours: freeRescheduleHours ?? this.freeRescheduleHours,
    depositInstructions: depositInstructions ?? this.depositInstructions,
    policyVersion: policyVersion ?? this.policyVersion,
  );
}
