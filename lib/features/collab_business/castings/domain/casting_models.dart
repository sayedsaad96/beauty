const allowedCastingVenueTypes = <String>[
  'STUDIO',
  'SALON_PREMISES',
  'PROFESSIONAL_VENUE',
];

class CastingLookupOption {
  const CastingLookupOption({required this.id, required this.name});

  final String id;
  final String name;
}

class BrandCastingItem {
  const BrandCastingItem({
    required this.id,
    required this.brandId,
    required this.branchId,
    required this.title,
    required this.description,
    required this.workType,
    required this.venueType,
    required this.venueName,
    required this.venueAddressText,
    required this.areaId,
    required this.startsAt,
    required this.endsAt,
    required this.modelSlots,
    required this.compensationType,
    required this.compensationSummary,
    required this.visibility,
    required this.castingStatus,
    required this.reviewState,
    required this.revision,
    required this.version,
    this.occupiedSeats = 0,
    this.isFilled = false,
    this.sessionId,
    this.sessionStatus,
    this.reviewerNote,
  });

  final String id;
  final String brandId;
  final String branchId;
  final String title;
  final String description;
  final String workType;
  final String venueType;
  final String venueName;
  final String venueAddressText;
  final String areaId;
  final DateTime startsAt;
  final DateTime endsAt;
  final int modelSlots;
  final String compensationType;
  final String compensationSummary;
  final String visibility;
  final String castingStatus;
  final String reviewState;
  final int revision;
  final int version;
  final int occupiedSeats;
  final bool isFilled;
  final String? sessionId;
  final String? sessionStatus;
  final String? reviewerNote;

  bool get isPendingReview => reviewState == 'PENDING';
  bool get isChangesRequested => reviewState == 'CHANGES_REQUESTED';
  bool get isRejected => reviewState == 'REJECTED';
  bool get canEdit => castingStatus == 'DRAFT' || isChangesRequested;
  bool get canClose => castingStatus == 'PUBLISHED';
  bool get canCancel =>
      castingStatus == 'DRAFT' || castingStatus == 'PUBLISHED';

  factory BrandCastingItem.fromJson(Map<dynamic, dynamic> json) =>
      BrandCastingItem(
        id: json['id'] as String? ?? '',
        brandId: json['brand_id'] as String? ?? '',
        branchId: json['branch_id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        workType: json['work_type'] as String? ?? '',
        venueType: json['venue_type'] as String? ?? 'STUDIO',
        venueName: json['venue_name'] as String? ?? '',
        venueAddressText: json['venue_address_text'] as String? ?? '',
        areaId: json['area_id'] as String? ?? '',
        startsAt:
            DateTime.tryParse(json['starts_at'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        endsAt:
            DateTime.tryParse(json['ends_at'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc().add(const Duration(hours: 2)),
        modelSlots: (json['model_slots'] as num?)?.toInt() ?? 1,
        compensationType: json['compensation_type'] as String? ?? 'PAID',
        compensationSummary: json['compensation_summary'] as String? ?? '',
        visibility: json['visibility'] as String? ?? 'PUBLIC_PROFESSIONAL',
        castingStatus: json['casting_status'] as String? ?? 'DRAFT',
        reviewState: json['casting_review_state'] as String? ?? 'NOT_REQUIRED',
        revision: (json['revision'] as num?)?.toInt() ?? 1,
        version: (json['version'] as num?)?.toInt() ?? 1,
        occupiedSeats: (json['occupied_seats'] as num?)?.toInt() ?? 0,
        isFilled: json['is_filled'] == true,
        sessionId: json['session_id'] as String?,
        sessionStatus: json['session_status'] as String?,
        reviewerNote: json['reviewer_note'] as String?,
      );
}

class CastingDraftPayload {
  const CastingDraftPayload({
    required this.brandId,
    required this.branchId,
    required this.areaId,
    required this.title,
    required this.description,
    required this.workType,
    required this.venueType,
    required this.venueName,
    required this.venueAddressText,
    required this.startsAt,
    required this.endsAt,
    required this.modelSlots,
    required this.compensationType,
    required this.compensationSummary,
    required this.visibility,
    required this.draftOnly,
    this.resources = const [],
  });

  final String brandId;
  final String branchId;
  final String areaId;
  final String title;
  final String description;
  final String workType;
  final String venueType;
  final String venueName;
  final String venueAddressText;
  final DateTime startsAt;
  final DateTime endsAt;
  final int modelSlots;
  final String compensationType;
  final String compensationSummary;
  final String visibility;
  final bool draftOnly;
  final List<Map<String, dynamic>> resources;

  Map<String, dynamic> toJson() {
    assert(allowedCastingVenueTypes.contains(venueType));
    return {
      'brand_id': brandId,
      'branch_id': branchId,
      'area_id': areaId,
      'title': title.trim(),
      'description': description.trim(),
      'work_type': workType.trim(),
      'venue_type': venueType,
      'venue_name': venueName.trim(),
      'venue_address_text': venueAddressText.trim(),
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
      'model_slots': modelSlots,
      'compensation_type': compensationType,
      'compensation_summary': compensationSummary.trim(),
      'visibility': visibility,
      'draft_only': draftOnly,
      if (resources.isNotEmpty) 'resources': resources,
    };
  }
}

class CastingEditorLookups {
  const CastingEditorLookups({
    required this.branches,
    required this.areas,
    required this.resources,
  });

  final List<CastingLookupOption> branches;
  final List<CastingLookupOption> areas;
  final List<CastingLookupOption> resources;
}
