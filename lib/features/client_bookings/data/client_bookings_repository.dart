import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/client_bookings/domain/client_booking_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class ClientBookingsRepository {
  bool get isAuthenticated;

  Future<List<ClientBookingSummary>> fetchMyBookings();

  Future<ClientBookingDetail?> fetchBookingDetail(String bookingId);

  Future<Result<String, CommandError>> sendDepositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    String? reference,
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
    return rows
        .map(
          (r) => ClientBookingSummary(
            id: r['id'] as String,
            code: r['code'] as String? ?? '',
            brandId: r['brand_id'] as String,
            branchId: r['branch_id'] as String,
            bookingStatus: r['booking_status'] as String? ?? 'REQUESTED',
            scheduledStartAt: DateTime.parse(r['scheduled_start_at'] as String),
            scheduledEndAt: DateTime.parse(r['scheduled_end_at'] as String),
            totalSnapshot: (r['total_snapshot'] as num?) ?? 0,
            currency: r['currency'] as String? ?? 'EGP',
          ),
        )
        .toList();
  }

  @override
  Future<ClientBookingDetail?> fetchBookingDetail(String bookingId) async {
    final rows = await _client
        .from('v_my_bookings')
        .select(
          'id,code,brand_id,branch_id,booking_status,location_mode,scheduled_start_at,scheduled_end_at,subtotal_snapshot,travel_fee_snapshot,total_snapshot,currency,policy_id,version,review_eligible_at,client_completion_ack_at',
        )
        .eq('id', bookingId)
        .limit(1);
    if (rows.isEmpty) return null;
    final b = rows.first;

    final itemRows = await _client
        .from('booking_items')
        .select(
          'id,quantity,service_snapshot,unit_price_snapshot,duration_snapshot',
        )
        .eq('booking_id', bookingId);
    final items = itemRows.map((i) {
      final snap = i['service_snapshot'] as Map<String, dynamic>? ?? const {};
      return ClientBookingLineItem(
        id: i['id'] as String,
        name: snap['name'] as String? ?? '',
        quantity: (i['quantity'] as num?)?.toInt() ?? 1,
        unitPriceSnapshot: (i['unit_price_snapshot'] as num?) ?? 0,
        durationSnapshot: (i['duration_snapshot'] as num?)?.toInt() ?? 0,
      );
    }).toList();

    var depositStatus = 'NOT_REQUIRED';
    try {
      final eventRows = await _client
          .from('v_my_booking_events')
          .select('to_status,event_type')
          .eq('booking_id', bookingId)
          .order('created_at', ascending: false)
          .limit(20);
      for (final ev in eventRows) {
        final type = ev['event_type'] as String? ?? '';
        if (type.startsWith('DEPOSIT_') || type.startsWith('REFUND_')) {
          depositStatus = ev['to_status'] as String? ?? depositStatus;
          break;
        }
      }
    } catch (_) {
      depositStatus = 'NOT_REQUIRED';
    }

    String? depositInstructions;
    final policyId = b['policy_id'] as String?;
    if (policyId != null) {
      final pRows = await _client
          .from('v_public_policies')
          .select('deposit_instructions_text')
          .eq('id', policyId)
          .limit(1);
      if (pRows.isNotEmpty) {
        depositInstructions =
            pRows.first['deposit_instructions_text'] as String?;
      }
    }

    return ClientBookingDetail(
      id: b['id'] as String,
      code: b['code'] as String? ?? '',
      brandId: b['brand_id'] as String,
      branchId: b['branch_id'] as String,
      bookingStatus: b['booking_status'] as String? ?? 'REQUESTED',
      depositStatus: depositStatus,
      locationMode: b['location_mode'] as String? ?? 'IN_BRANCH',
      scheduledStartAt: DateTime.parse(b['scheduled_start_at'] as String),
      scheduledEndAt: DateTime.parse(b['scheduled_end_at'] as String),
      subtotalSnapshot: (b['subtotal_snapshot'] as num?) ?? 0,
      travelFeeSnapshot: (b['travel_fee_snapshot'] as num?) ?? 0,
      totalSnapshot: (b['total_snapshot'] as num?) ?? 0,
      currency: b['currency'] as String? ?? 'EGP',
      version: (b['version'] as num?)?.toInt() ?? 1,
      items: items,
      depositInstructions: depositInstructions,
      reviewEligibleAt: b['review_eligible_at'] == null
          ? null
          : DateTime.tryParse(b['review_eligible_at'] as String),
      clientCompletionAckAt: b['client_completion_ack_at'] == null
          ? null
          : DateTime.tryParse(b['client_completion_ack_at'] as String),
    );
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
