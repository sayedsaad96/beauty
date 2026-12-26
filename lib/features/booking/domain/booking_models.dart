class BookingBranchOption {
  const BookingBranchOption({
    required this.id,
    required this.name,
    required this.timezone,
    required this.acceptsHomeService,
    this.coverageAreas = const [],
  });

  final String id;
  final String name;
  final String timezone;
  final bool acceptsHomeService;
  final List<BookingCoverageOption> coverageAreas;
}

class BookingCoverageOption {
  const BookingCoverageOption({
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

class BookingServiceOption {
  const BookingServiceOption({
    required this.branchServiceId,
    required this.branchId,
    required this.name,
    required this.priceAmount,
    required this.durationMin,
    required this.locationModes,
    required this.requiresApproval,
    required this.depositMode,
    required this.depositValue,
    required this.maxQuantity,
    this.policyId,
  });

  final String branchServiceId;
  final String branchId;
  final String name;
  final num priceAmount;
  final int durationMin;
  final List<String> locationModes;
  final bool requiresApproval;
  final String depositMode;
  final num depositValue;
  final int maxQuantity;
  final String? policyId;

  bool get acceptsHome => locationModes.contains('CLIENT_HOME');
}

class BookingCatalogData {
  const BookingCatalogData({
    required this.brandId,
    required this.brandName,
    required this.branches,
    required this.services,
    this.policyText,
    this.policyInstructionsById = const {},
    this.attributionTtlDays = 7,
  });

  final String brandId;
  final String brandName;
  final List<BookingBranchOption> branches;
  final List<BookingServiceOption> services;
  final String? policyText;
  final Map<String, String> policyInstructionsById;
  final int attributionTtlDays;

  /// Resolves deposit instructions bound to the server quote's `policy_id`.
  /// Falls back to legacy `policyText` only when no policy map and no policy ID exist.
  String? depositInstructionsForPolicy(String? policyId) {
    if (policyId != null && policyId.isNotEmpty) {
      final matched = policyInstructionsById[policyId]?.trim();
      if (matched != null && matched.isNotEmpty) return matched;
      return null;
    }
    if (policyInstructionsById.isEmpty) {
      final fallback = policyText?.trim();
      if (fallback != null && fallback.isNotEmpty) return fallback;
    }
    return null;
  }
}

class BookingSelectedItem {
  const BookingSelectedItem({
    required this.branchServiceId,
    required this.quantity,
    this.executionMode = 'PARALLEL',
    this.scheduleGroup = 0,
  });

  final String branchServiceId;
  final int quantity;
  final String executionMode;
  final int scheduleGroup;

  Map<String, dynamic> toPayloadJson() => {
    'branch_service_id': branchServiceId,
    'quantity': quantity,
    'execution_mode': executionMode,
    'schedule_group': scheduleGroup,
  };

  factory BookingSelectedItem.fromJson(Map<String, dynamic> json) =>
      BookingSelectedItem(
        branchServiceId: json['branch_service_id'] as String,
        quantity: (json['quantity'] as num).toInt(),
        executionMode: json['execution_mode'] as String? ?? 'PARALLEL',
        scheduleGroup: (json['schedule_group'] as num?)?.toInt() ?? 0,
      );
}

/// Builds selected booking items sharing one schedule group so parallel
/// services overlap when resources permit and sequential services chain cleanly.
List<BookingSelectedItem> buildSelectedBookingItems({
  required Map<String, int> quantities,
  required String executionMode,
}) {
  final out = <BookingSelectedItem>[];
  for (final entry in quantities.entries) {
    if (entry.value > 0) {
      out.add(
        BookingSelectedItem(
          branchServiceId: entry.key,
          quantity: entry.value,
          executionMode: executionMode,
          scheduleGroup: 0,
        ),
      );
    }
  }
  return out;
}

class BookingSlotItem {
  const BookingSlotItem({
    required this.itemIndex,
    required this.quantityIndex,
    required this.branchServiceId,
    required this.startAt,
    required this.endAt,
  });

  final int itemIndex;
  final int quantityIndex;
  final String branchServiceId;
  final String startAt;
  final String endAt;

  Map<String, dynamic> toJson() => {
    'item_index': itemIndex,
    'quantity_index': quantityIndex,
    'branch_service_id': branchServiceId,
    'start_at': startAt,
    'end_at': endAt,
  };

  factory BookingSlotItem.fromJson(Map<String, dynamic> json) =>
      BookingSlotItem(
        itemIndex: (json['item_index'] as num).toInt(),
        quantityIndex: (json['quantity_index'] as num).toInt(),
        branchServiceId: json['branch_service_id'] as String,
        startAt: json['start_at'] as String,
        endAt: json['end_at'] as String,
      );
}

class BookingPreviewSlot {
  const BookingPreviewSlot({
    required this.startAtUtc,
    required this.endAtUtc,
    required this.planKind,
    required this.items,
  });

  final String startAtUtc;
  final String endAtUtc;
  final String planKind; // 'REQUESTED' or 'SEQUENTIAL_ALTERNATIVE'
  final List<BookingSlotItem> items;

  bool get isSequentialAlternative => planKind == 'SEQUENTIAL_ALTERNATIVE';

  Map<String, dynamic> toJson() => {
    'start_at_utc': startAtUtc,
    'end_at_utc': endAtUtc,
    'plan_kind': planKind,
    'items': items.map((e) => e.toJson()).toList(),
  };

  factory BookingPreviewSlot.fromJson(Map<String, dynamic> json) =>
      BookingPreviewSlot(
        startAtUtc: json['start_at_utc'] as String,
        endAtUtc: json['end_at_utc'] as String,
        planKind: json['plan_kind'] as String? ?? 'REQUESTED',
        items: (json['items'] as List? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(BookingSlotItem.fromJson)
            .toList(),
      );
}

class BookingPreviewQuote {
  const BookingPreviewQuote({
    required this.quoteHash,
    required this.currency,
    required this.subtotal,
    required this.travelFee,
    required this.total,
    required this.depositTotal,
    required this.requiresApproval,
    this.policyId,
    this.policyVersion,
  });

  final String quoteHash;
  final String currency;
  final num subtotal;
  final num travelFee;
  final num total;
  final num depositTotal;
  final bool requiresApproval;
  final String? policyId;
  final int? policyVersion;
}

class BookingPreviewResult {
  const BookingPreviewResult({
    required this.branchTimezone,
    required this.slots,
    required this.quote,
  });

  final String branchTimezone;
  final List<BookingPreviewSlot> slots;
  final BookingPreviewQuote quote;
}

class BookingDraft {
  const BookingDraft({
    required this.intentId,
    required this.resumeToken,
    required this.expiresAt,
    required this.brandId,
    required this.branchId,
    required this.items,
    required this.locationMode,
    this.clientAreaId,
    this.addressText,
    this.addressNotes,
    required this.dateIso,
    required this.selectedSlot,
    required this.quoteHash,
    required this.expectedTotal,
    this.sourcePortfolioId,
    this.rebookSourceType,
    this.rebookSourceId,
    this.attributionToken,
    this.claimedByUserId,
  });

  final String intentId;
  final String resumeToken;
  final DateTime expiresAt;
  final String brandId;
  final String branchId;
  final List<BookingSelectedItem> items;
  final String locationMode;
  final String? clientAreaId;

  /// Kept only in volatile in-memory state during an active resume attempt.
  /// Never serialized to persistent storage.
  final String? addressText;

  /// Kept only in volatile in-memory state during an active resume attempt.
  /// Never serialized to persistent storage.
  final String? addressNotes;
  final String dateIso;
  final BookingPreviewSlot selectedSlot;
  final String quoteHash;
  final num expectedTotal;
  final String? sourcePortfolioId;
  final String? rebookSourceType;
  final String? rebookSourceId;
  final String? attributionToken;
  final String? claimedByUserId;

  bool isExpired(DateTime now) => !expiresAt.isAfter(now);

  BookingDraft copyWith({
    String? addressText,
    String? addressNotes,
    bool clearPrivateDetails = false,
    String? claimedByUserId,
  }) => BookingDraft(
    intentId: intentId,
    resumeToken: resumeToken,
    expiresAt: expiresAt,
    brandId: brandId,
    branchId: branchId,
    items: items,
    locationMode: locationMode,
    clientAreaId: clientAreaId,
    addressText: clearPrivateDetails ? null : (addressText ?? this.addressText),
    addressNotes: clearPrivateDetails
        ? null
        : (addressNotes ?? this.addressNotes),
    dateIso: dateIso,
    selectedSlot: selectedSlot,
    quoteHash: quoteHash,
    expectedTotal: expectedTotal,
    sourcePortfolioId: sourcePortfolioId,
    rebookSourceType: rebookSourceType,
    rebookSourceId: rebookSourceId,
    attributionToken: attributionToken,
    claimedByUserId: claimedByUserId ?? this.claimedByUserId,
  );

  /// Serializes only minimized, non-address booking selection data.
  Map<String, dynamic> toJson() => {
    'intent_id': intentId,
    'resume_token': resumeToken,
    'expires_at': expiresAt.toUtc().toIso8601String(),
    'brand_id': brandId,
    'branch_id': branchId,
    'items': items.map((e) => e.toPayloadJson()).toList(),
    'location_mode': locationMode,
    'client_area_id': clientAreaId,
    'date_iso': dateIso,
    'selected_slot': selectedSlot.toJson(),
    'quote_hash': quoteHash,
    'expected_total': expectedTotal,
    'source_portfolio_id': sourcePortfolioId,
    'rebook_source_type': rebookSourceType,
    'rebook_source_id': rebookSourceId,
    'attribution_token': attributionToken,
    'claimed_by_user_id': claimedByUserId,
  };

  factory BookingDraft.fromJson(Map<String, dynamic> json) => BookingDraft(
    intentId: json['intent_id'] as String,
    resumeToken: json['resume_token'] as String,
    expiresAt: DateTime.parse(json['expires_at'] as String),
    brandId: json['brand_id'] as String,
    branchId: json['branch_id'] as String,
    items: (json['items'] as List)
        .cast<Map<String, dynamic>>()
        .map(BookingSelectedItem.fromJson)
        .toList(),
    locationMode: json['location_mode'] as String,
    clientAreaId: json['client_area_id'] as String?,
    dateIso: json['date_iso'] as String,
    selectedSlot: BookingPreviewSlot.fromJson(
      json['selected_slot'] as Map<String, dynamic>,
    ),
    quoteHash: json['quote_hash'] as String,
    expectedTotal: json['expected_total'] as num,
    sourcePortfolioId: json['source_portfolio_id'] as String?,
    rebookSourceType: json['rebook_source_type'] as String?,
    rebookSourceId: json['rebook_source_id'] as String?,
    attributionToken: json['attribution_token'] as String?,
    claimedByUserId: json['claimed_by_user_id'] as String?,
  );
}

class BookingSubmitResult {
  const BookingSubmitResult({
    required this.bookingId,
    required this.bookingStatus,
    this.depositStatus,
  });

  final String bookingId;
  final String bookingStatus;
  final String? depositStatus;
}
