import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/booking/data/booking_repository.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:beauty/features/client_bookings/domain/client_booking_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

abstract interface class ClientBookingsRepository {
  bool get isAuthenticated;

  Future<List<ClientBookingSummary>> fetchMyBookings();

  Future<ClientBookingDetail?> fetchBookingDetail(String bookingId);

  Future<List<BookingPreviewSlot>> fetchRescheduleSlots({
    required ClientBookingDetail detail,
    required String dateIso,
  }) async => const [];

  Future<Result<String, CommandError>> sendDepositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    String? reference,
    required String intentId,
  });

  Future<Result<String, CommandError>> acknowledgeRefund({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> reschedule({
    required String bookingId,
    required int expectedVersion,
    required String startAtUtc,
    required String intentId,
  });

  Future<Result<String, CommandError>> cancel({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> acknowledgeCompletion({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> reportDispute({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  });
}

final clientBookingsRepositoryProvider = Provider<ClientBookingsRepository>(
  (ref) =>
      SupabaseClientBookingsRepository(ref, ref.watch(supabaseClientProvider)),
);

List<ClientBookingSummary> buildClientBookingSummaries({
  required List<Map<String, dynamic>> bookingRows,
  required List<Map<String, dynamic>> depositRows,
}) {
  final depositsByBooking = <String, Map<String, dynamic>>{
    for (final row in depositRows)
      if (row['booking_id'] is String) row['booking_id'] as String: row,
  };
  return bookingRows.map((r) {
    final id = r['id'] as String;
    final dep = depositsByBooking[id];
    final depStatus = dep?['deposit_status'] as String?;
    if (dep == null || depStatus == null || depStatus.isEmpty) {
      throw StateError('Missing booking deposit snapshot for booking $id');
    }
    return ClientBookingSummary(
      id: id,
      code: r['code'] as String? ?? '',
      brandId: r['brand_id'] as String,
      branchId: r['branch_id'] as String,
      bookingStatus: r['booking_status'] as String? ?? 'REQUESTED',
      scheduledStartAt: DateTime.parse(r['scheduled_start_at'] as String),
      scheduledEndAt: DateTime.parse(r['scheduled_end_at'] as String),
      totalSnapshot: (r['total_snapshot'] as num?) ?? 0,
      currency: r['currency'] as String? ?? 'EGP',
      depositStatus: depStatus,
      depositAmountSnapshot: (dep['amount_snapshot'] as num?) ?? 0,
    );
  }).toList();
}

ClientBookingDetail buildClientBookingDetail({
  required Map<String, dynamic> bookingRow,
  required List<Map<String, dynamic>> itemRows,
  required Map<String, dynamic>? depositRow,
  String branchTimezone = 'Africa/Cairo',
}) {
  final bookingId = bookingRow['id'] as String;
  if (depositRow == null) {
    throw StateError('Missing booking deposit snapshot for booking $bookingId');
  }
  final depositStatus = depositRow['deposit_status'] as String?;
  if (depositStatus == null || depositStatus.isEmpty) {
    throw StateError('Missing booking deposit status for booking $bookingId');
  }

  final items = itemRows.map((i) {
    final snap = i['service_snapshot'] as Map<String, dynamic>? ?? const {};
    return ClientBookingLineItem(
      id: i['id'] as String,
      name: snap['service_name'] as String? ?? snap['name'] as String? ?? '',
      quantity: (i['quantity'] as num?)?.toInt() ?? 1,
      unitPriceSnapshot: (i['unit_price_snapshot'] as num?) ?? 0,
      durationSnapshot: (i['duration_snapshot'] as num?)?.toInt() ?? 0,
      branchServiceId:
          i['branch_service_id'] as String? ??
          snap['branch_service_id'] as String?,
      executionMode:
          i['execution_mode'] as String? ??
          snap['execution_mode'] as String? ??
          'SEQUENTIAL',
      scheduleGroup: (snap['schedule_group'] as num?)?.toInt() ?? 0,
    );
  }).toList();

  return ClientBookingDetail(
    id: bookingId,
    code: bookingRow['code'] as String? ?? '',
    brandId: bookingRow['brand_id'] as String,
    branchId: bookingRow['branch_id'] as String,
    bookingStatus: bookingRow['booking_status'] as String? ?? 'REQUESTED',
    depositStatus: depositStatus,
    depositAmountSnapshot: (depositRow['amount_snapshot'] as num?) ?? 0,
    depositInstructions: depositRow['instructions_snapshot'] as String?,
    depositHoldExpiresAt: bookingRow['deposit_hold_expires_at'] == null
        ? null
        : DateTime.tryParse(bookingRow['deposit_hold_expires_at'] as String)
              ?.toUtc(),
    paymentReference: depositRow['payment_reference'] as String?,
    locationMode: bookingRow['location_mode'] as String? ?? 'IN_BRANCH',
    scheduledStartAt: DateTime.parse(
      bookingRow['scheduled_start_at'] as String,
    ),
    scheduledEndAt: DateTime.parse(bookingRow['scheduled_end_at'] as String),
    subtotalSnapshot: (bookingRow['subtotal_snapshot'] as num?) ?? 0,
    travelFeeSnapshot: (bookingRow['travel_fee_snapshot'] as num?) ?? 0,
    totalSnapshot: (bookingRow['total_snapshot'] as num?) ?? 0,
    currency: bookingRow['currency'] as String? ?? 'EGP',
    version: (bookingRow['version'] as num?)?.toInt() ?? 1,
    items: items,
    reviewEligibleAt: bookingRow['review_eligible_at'] == null
        ? null
        : DateTime.tryParse(bookingRow['review_eligible_at'] as String),
    clientCompletionAckAt: bookingRow['client_completion_ack_at'] == null
        ? null
        : DateTime.tryParse(bookingRow['client_completion_ack_at'] as String),
    branchTimezone: branchTimezone,
    clientAreaId: bookingRow['client_area_id'] as String?,
  );
}

class SupabaseClientBookingsRepository implements ClientBookingsRepository {
  SupabaseClientBookingsRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  bool get isAuthenticated => _client.auth.currentSession != null;

  @override
  Future<List<ClientBookingSummary>> fetchMyBookings() async {
    final rows = await _client
        .from('v_my_bookings')
        .select(
          'id,code,brand_id,branch_id,booking_status,scheduled_start_at,scheduled_end_at,total_snapshot,currency',
        )
        .order('scheduled_start_at', ascending: false);
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r['id'] as String).toList(growable: false);
    final depositRows = await _client
        .from('booking_deposits')
        .select('booking_id,deposit_status,amount_snapshot')
        .inFilter('booking_id', ids);
    return buildClientBookingSummaries(
      bookingRows: rows.cast<Map<String, dynamic>>(),
      depositRows: depositRows.cast<Map<String, dynamic>>(),
    );
  }

  @override
  Future<ClientBookingDetail?> fetchBookingDetail(String bookingId) async {
    final rows = await _client
        .from('v_my_bookings')
        .select(
          'id,code,brand_id,branch_id,booking_status,location_mode,client_area_id,scheduled_start_at,scheduled_end_at,subtotal_snapshot,travel_fee_snapshot,total_snapshot,currency,policy_id,version,review_eligible_at,client_completion_ack_at,deposit_hold_expires_at',
        )
        .eq('id', bookingId)
        .limit(1);
    if (rows.isEmpty) return null;
    final b = rows.first;
    final branchId = b['branch_id'] as String;

    final itemRows = await _client
        .from('booking_items')
        .select(
          'id,branch_service_id,quantity,execution_mode,service_snapshot,unit_price_snapshot,duration_snapshot',
        )
        .eq('booking_id', bookingId);

    final depositRows = await _client
        .from('booking_deposits')
        .select(
          'deposit_status,amount_snapshot,instructions_snapshot,payment_reference',
        )
        .eq('booking_id', bookingId)
        .limit(1);

    var branchTimezone = 'Africa/Cairo';
    try {
      final branchRows = await _client
          .from('v_public_branches')
          .select('timezone')
          .eq('id', branchId)
          .limit(1);
      if (branchRows.isNotEmpty) {
        final tz = branchRows.first['timezone'] as String?;
        if (tz != null && tz.isNotEmpty) branchTimezone = tz;
      }
    } catch (_) {
      // Fall back to default Cairo timezone if branch lookup fails.
    }

    return buildClientBookingDetail(
      bookingRow: b,
      itemRows: itemRows.cast<Map<String, dynamic>>(),
      depositRow: depositRows.firstOrNull,
      branchTimezone: branchTimezone,
    );
  }

  @override
  Future<List<BookingPreviewSlot>> fetchRescheduleSlots({
    required ClientBookingDetail detail,
    required String dateIso,
  }) async {
    final items = detail.items
        .where(
          (item) =>
              item.branchServiceId != null && item.branchServiceId!.isNotEmpty,
        )
        .map(
          (item) => BookingSelectedItem(
            branchServiceId: item.branchServiceId!,
            quantity: item.quantity,
            executionMode: item.executionMode,
            scheduleGroup: item.scheduleGroup,
          ),
        )
        .toList(growable: false);
    if (items.isEmpty) return const [];
    final res = await _ref
        .read(bookingRepositoryProvider)
        .preview(
          branchId: detail.branchId,
          dateIso: dateIso,
          locationMode: detail.locationMode,
          clientAreaId: detail.clientAreaId,
          items: items,
          intentId: const Uuid().v4(),
        );
    if (!res.isSuccess) return const [];
    return res.value!.slots;
  }

  @override
  Future<Result<String, CommandError>> sendDepositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    String? reference,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'booking.depositEvent',
          {'event': event, 'reference': ?reference},
          aggregateId: bookingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> acknowledgeRefund({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'booking.refundEvent',
          const {'event': 'REFUNDED'},
          aggregateId: bookingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> reschedule({
    required String bookingId,
    required int expectedVersion,
    required String startAtUtc,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'booking.reschedule',
          {'start_at_utc': startAtUtc},
          aggregateId: bookingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> cancel({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'booking.cancel',
          const <String, dynamic>{},
          aggregateId: bookingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> acknowledgeCompletion({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'booking.clientAckCompletion',
          const <String, dynamic>{},
          aggregateId: bookingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> reportDispute({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'booking.reportDispute',
          {'reason_code': reasonCode},
          aggregateId: bookingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
