class ModelCastingItem {
  const ModelCastingItem({
    required this.id,
    required this.brandId,
    required this.title,
    required this.description,
    required this.workType,
    required this.venueType,
    required this.venueName,
    required this.areaId,
    required this.startsAt,
    required this.endsAt,
    required this.modelSlots,
    required this.compensationType,
    required this.compensationSummary,
    this.occupiedSeats = 0,
    this.isFilled = false,
    this.alreadyApplied = false,
  });

  final String id;
  final String brandId;
  final String title;
  final String description;
  final String workType;
  final String venueType;
  final String venueName;
  final String areaId;
  final DateTime startsAt;
  final DateTime endsAt;
  final int modelSlots;
  final String compensationType;
  final String compensationSummary;
  final int occupiedSeats;
  final bool isFilled;
  final bool alreadyApplied;

  int get slotsLeft => (modelSlots - occupiedSeats).clamp(0, modelSlots);

  factory ModelCastingItem.fromJson(
    Map<dynamic, dynamic> json, {
    bool alreadyApplied = false,
  }) => ModelCastingItem(
    id: json['id'] as String? ?? '',
    brandId: json['brand_id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
    workType: json['work_type'] as String? ?? '',
    venueType: json['venue_type'] as String? ?? 'STUDIO',
    venueName: json['venue_name'] as String? ?? '',
    areaId: json['area_id'] as String? ?? '',
    startsAt:
        DateTime.tryParse(json['starts_at'] as String? ?? '')?.toUtc() ??
        DateTime.now().toUtc(),
    endsAt:
        DateTime.tryParse(json['ends_at'] as String? ?? '')?.toUtc() ??
        DateTime.now().toUtc(),
    modelSlots: (json['model_slots'] as num?)?.toInt() ?? 1,
    compensationType: json['compensation_type'] as String? ?? 'TFP',
    compensationSummary: json['compensation_summary'] as String? ?? '',
    occupiedSeats: (json['occupied_seats'] as num?)?.toInt() ?? 0,
    isFilled: json['is_filled'] == true,
    alreadyApplied: alreadyApplied,
  );
}
