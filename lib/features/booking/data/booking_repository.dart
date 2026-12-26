import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class BookingRepository {
  bool get isAuthenticated;
  String? get currentUserId;

  Future<BookingCatalogData> fetchCatalog(String brandId);

  Future<Result<BookingPreviewResult, CommandError>> preview({
    required String branchId,
    required String dateIso,
    required String locationMode,
    String? clientAreaId,
    required List<BookingSelectedItem> items,
    String? attributionToken,
    required String intentId,
  });

  Future<Result<BookingSubmitResult, CommandError>> submitBooking({
    required String branchId,
    required List<BookingSelectedItem> items,
    required String locationMode,
    String? clientAreaId,
    required String startAtUtc,
    required String planKind,
    required String quoteHash,
    String? addressText,
    String? addressNotes,
    String? attributionToken,
    String? rebookSourceType,
    String? rebookSourceId,
    required String intentId,
  });
}

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => SupabaseBookingRepository(ref, ref.watch(supabaseClientProvider)),
);

BookingPreviewResult parseBookingPreview(String? nextAction) {
  if (nextAction == null || nextAction.isEmpty) {
    throw const FormatException('Missing booking preview payload.');
  }
  final decoded = jsonDecode(nextAction) as Map<String, dynamic>;
  final tz = decoded['branch_timezone'] as String? ?? 'Africa/Cairo';
  final rawSlots = decoded['slots'] as List? ?? const [];
  final slots = rawSlots
      .cast<Map<String, dynamic>>()
      .map(BookingPreviewSlot.fromJson)
      .toList();
  final q = decoded['quote'] as Map<String, dynamic>? ?? const {};
  return BookingPreviewResult(
    branchTimezone: tz,
    slots: slots,
    quote: BookingPreviewQuote(
      quoteHash: q['quote_hash'] as String? ?? '',
      currency: q['currency'] as String? ?? 'EGP',
      subtotal: (q['subtotal'] as num?) ?? 0,
      travelFee: (q['travel_fee'] as num?) ?? 0,
      total: (q['total'] as num?) ?? 0,
      depositTotal: (q['deposit_total'] as num?) ?? 0,
      requiresApproval: q['requires_approval'] == true,
      policyId: q['policy_id'] as String?,
      policyVersion: (q['policy_version'] as num?)?.toInt(),
    ),
  );
}

class SupabaseBookingRepository implements BookingRepository {
  SupabaseBookingRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  bool get isAuthenticated => _client.auth.currentSession != null;

  @override
  String? get currentUserId => _client.auth.currentSession?.user.id;

  @override
  Future<BookingCatalogData> fetchCatalog(String brandId) async {
    final brandRows = await _client
        .from('v_public_brands')
        .select('id,name')
        .eq('id', brandId)
        .limit(1);
    final brandName = brandRows.isNotEmpty
        ? brandRows.first['name'] as String? ?? ''
        : '';

    final branchRows = await _client
        .from('v_public_branches')
        .select('id,name,timezone,accepts_home_service')
        .eq('brand_id', brandId);
    final branchIds = branchRows
        .map((r) => r['id'] as String)
        .toList(growable: false);
    final covRows = branchIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('v_public_coverage')
              .select('branch_id,area_id,travel_fee_amount,travel_buffer_min')
              .inFilter('branch_id', branchIds);
    final areaIds = covRows
        .map((r) => (r as Map<String, dynamic>)['area_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList(growable: false);
    final areaNames = <String, String>{};
    if (areaIds.isNotEmpty) {
      final aRows = await _client
          .from('v_public_areas')
          .select('id,name_ar')
          .inFilter('id', areaIds);
      for (final a in aRows) {
        areaNames[a['id'] as String] = a['name_ar'] as String? ?? '';
      }
    }

    final branches = branchRows.map((b) {
      final bid = b['id'] as String;
      final cov = covRows
          .cast<Map<String, dynamic>>()
          .where((c) => c['branch_id'] == bid)
          .map(
            (c) => BookingCoverageOption(
              areaId: c['area_id'] as String,
              areaName: areaNames[c['area_id']] ?? '',
              travelFeeAmount: (c['travel_fee_amount'] as num?) ?? 0,
              travelBufferMin: (c['travel_buffer_min'] as num?)?.toInt() ?? 0,
            ),
          )
          .toList();
      return BookingBranchOption(
        id: bid,
        name: b['name'] as String? ?? '',
        timezone: b['timezone'] as String? ?? 'Africa/Cairo',
        acceptsHomeService: b['accepts_home_service'] == true,
        coverageAreas: cov,
      );
    }).toList();

    final svcRows = await _client
        .from('v_public_services')
        .select(
          'id,branch_id,name,price_amount,duration_min,location_modes,requires_approval,deposit_mode,deposit_value,max_quantity,policy_id',
        )
        .eq('brand_id', brandId);
    final services = svcRows
        .map(
          (s) => BookingServiceOption(
            branchServiceId: s['id'] as String,
            branchId: s['branch_id'] as String,
            name: s['name'] as String? ?? '',
            priceAmount: (s['price_amount'] as num?) ?? 0,
            durationMin: (s['duration_min'] as num?)?.toInt() ?? 0,
            locationModes:
                (s['location_modes'] as List?)?.whereType<String>().toList() ??
                const ['IN_BRANCH'],
            requiresApproval: s['requires_approval'] == true,
            depositMode: s['deposit_mode'] as String? ?? 'NONE',
            depositValue: (s['deposit_value'] as num?) ?? 0,
            maxQuantity: (s['max_quantity'] as num?)?.toInt() ?? 1,
            policyId: s['policy_id'] as String?,
          ),
        )
        .toList();

    final policyRows = await _client
        .from('v_public_policies')
        .select('id,version,deposit_instructions_text')
        .eq('brand_id', brandId)
        .order('version', ascending: false);
    final policyInstructionsById = <String, String>{};
    for (final raw in policyRows) {
      final id = raw['id'] as String?;
      final text = (raw['deposit_instructions_text'] as String?)?.trim();
      if (id != null &&
          id.isNotEmpty &&
          text != null &&
          text.isNotEmpty &&
          !policyInstructionsById.containsKey(id)) {
        policyInstructionsById[id] = text;
      }
    }

    return BookingCatalogData(
      brandId: brandId,
      brandName: brandName,
      branches: branches,
      services: services,
      policyInstructionsById: policyInstructionsById,
    );
  }

  @override
  Future<Result<BookingPreviewResult, CommandError>> preview({
    required String branchId,
    required String dateIso,
    required String locationMode,
    String? clientAreaId,
    required List<BookingSelectedItem> items,
    String? attributionToken,
    required String intentId,
  }) async {
    final payload = <String, dynamic>{
      'branch_id': branchId,
      'date': dateIso,
      'location_mode': locationMode,
      'client_area_id': ?clientAreaId,
      'attribution_token': ?attributionToken,
      'items': items.map((e) => e.toPayloadJson()).toList(),
    };
    final res = await _ref
        .read(commandClientProvider)
        .send('booking.preview', payload, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    try {
      return Result.success(parseBookingPreview(res.value!.nextAction));
    } catch (_) {
      return const Result.failure(
        CommandError(
          code: 'VALIDATION_ERROR',
          messageKey: 'INVALID_PREVIEW_RESPONSE',
          retryable: true,
        ),
      );
    }
  }

  @override
  Future<Result<BookingSubmitResult, CommandError>> submitBooking({
    required String branchId,
    required List<BookingSelectedItem> items,
    required String locationMode,
    String? clientAreaId,
    required String startAtUtc,
    required String planKind,
    required String quoteHash,
    String? addressText,
    String? addressNotes,
    String? attributionToken,
    String? rebookSourceType,
    String? rebookSourceId,
    required String intentId,
  }) async {
    // Never send an origin field: the server derives booking_origin from attribution.
    final payload = <String, dynamic>{
      'branch_id': branchId,
      'items': items.map((e) => e.toPayloadJson()).toList(),
      'location_mode': locationMode,
      'client_area_id': ?clientAreaId,
      'start_at_utc': startAtUtc,
      'plan_kind': planKind,
      'quote_hash': quoteHash,
      'address_text': ?(addressText?.trim().isEmpty == true
          ? null
          : addressText?.trim()),
      'address_notes': ?(addressNotes?.trim().isEmpty == true
          ? null
          : addressNotes?.trim()),
      'attribution_token': ?attributionToken,
      if (rebookSourceType != null && rebookSourceId != null)
        'rebook_source': {'type': rebookSourceType, 'id': rebookSourceId},
    };
    final res = await _ref
        .read(commandClientProvider)
        .send('booking.request', payload, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    final r = res.value!;
    return Result.success(
      BookingSubmitResult(bookingId: r.entityId, bookingStatus: r.state),
    );
  }
}
