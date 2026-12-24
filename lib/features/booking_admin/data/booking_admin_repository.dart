import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/booking_admin/domain/booking_admin_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class BookingAdminRepository {
  Future<List<BusinessBookingSummary>> fetchBookings(
    String brandId, {
    String? status,
    String? origin,
    String? branchId,
  });

  Future<BusinessBookingDetail?> fetchDetail(String brandId, String bookingId);

  Future<Result<String, CommandError>> confirm({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> reject({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  });

  Future<Result<String, CommandError>> cancel({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  });

  Future<Result<String, CommandError>> complete({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> markNoShow({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> depositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    required String intentId,
  });

  Future<Result<String, CommandError>> refundEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    required String intentId,
  });
}

final bookingAdminRepositoryProvider = Provider<BookingAdminRepository>(
  (ref) =>
      SupabaseBookingAdminRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseBookingAdminRepository implements BookingAdminRepository {
  SupabaseBookingAdminRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  Future<Set<String>> _permissionsForBranch(
    String brandId,
    String branchId,
  ) async {
    final uid = _client.auth.currentUser?.id;
    final memRows = await _client
        .from('brand_memberships')
        .select('id,user_id,member_role')
        .eq('brand_id', brandId)
        .eq('status', 'ACTIVE');
    final myMem = memRows.where((r) => r['user_id'] == uid).firstOrNull;
    if (myMem == null) return const {};
    if (myMem['member_role'] == 'OWNER') {
      return const {'BOOKINGS_MANAGE', 'DEPOSITS_VERIFY', 'CRM_CONTACT_VIEW'};
    }
    final perms = await _client
        .from('branch_permissions')
        .select('branch_id,permission')
        .eq('membership_id', myMem['id'] as String);
    return perms
        .where((p) => p['branch_id'] == null || p['branch_id'] == branchId)
        .map((p) => p['permission'] as String)
        .toSet();
  }

  @override
  Future<List<BusinessBookingSummary>> fetchBookings(
    String brandId, {
    String? status,
    String? origin,
    String? branchId,
  }) async {
    var query = _client
        .from('v_brand_bookings')
        .select(
          'id,code,brand_id,branch_id,booking_status,booking_origin,customer_relationship,scheduled_start_at,total_snapshot',
        )
        .eq('brand_id', brandId);
    if (status != null && status.isNotEmpty) {
      query = query.eq('booking_status', status);
    }
    if (origin != null && origin.isNotEmpty) {
      query = query.eq('booking_origin', origin);
    }
    if (branchId != null && branchId.isNotEmpty) {
      query = query.eq('branch_id', branchId);
    }
    final rows = await query.order('scheduled_start_at', ascending: false);
    return rows
        .map(
          (r) => BusinessBookingSummary(
            id: r['id'] as String,
            code: r['code'] as String? ?? '',
            brandId: r['brand_id'] as String,
            branchId: r['branch_id'] as String,
            bookingStatus: r['booking_status'] as String? ?? 'REQUESTED',
            bookingOrigin: r['booking_origin'] as String? ?? 'UNKNOWN',
            customerRelationship:
                r['customer_relationship'] as String? ?? 'UNKNOWN',
            scheduledStartAt: DateTime.parse(r['scheduled_start_at'] as String),
            totalSnapshot: (r['total_snapshot'] as num?) ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<BusinessBookingDetail?> fetchDetail(
    String brandId,
    String bookingId,
  ) async {
    final rows = await _client
        .from('v_brand_bookings')
        .select(
          'id,code,brand_id,branch_id,booking_status,booking_origin,customer_relationship,location_mode,scheduled_start_at,scheduled_end_at,total_snapshot,version,customer_phone',
        )
        .eq('id', bookingId)
        .eq('brand_id', brandId)
        .limit(1);
    if (rows.isEmpty) return null;
    final b = rows.first;
    final branchId = b['branch_id'] as String;
    final perms = await _permissionsForBranch(brandId, branchId);
    return BusinessBookingDetail(
      id: b['id'] as String,
      code: b['code'] as String? ?? '',
      brandId: brandId,
      branchId: branchId,
      bookingStatus: b['booking_status'] as String? ?? 'REQUESTED',
      depositStatus: b['booking_status'] == 'AWAITING_DEPOSIT'
          ? 'REQUIRED'
          : 'NOT_REQUIRED',
      bookingOrigin: b['booking_origin'] as String? ?? 'UNKNOWN',
      customerRelationship: b['customer_relationship'] as String? ?? 'UNKNOWN',
      locationMode: b['location_mode'] as String? ?? 'IN_BRANCH',
      scheduledStartAt: DateTime.parse(b['scheduled_start_at'] as String),
      scheduledEndAt: DateTime.parse(b['scheduled_end_at'] as String),
      totalSnapshot: (b['total_snapshot'] as num?) ?? 0,
      version: (b['version'] as num?)?.toInt() ?? 1,
      customerPhone: b['customer_phone'] as String?,
      canManageBookings: perms.contains('BOOKINGS_MANAGE'),
      canVerifyDeposits: perms.contains('DEPOSITS_VERIFY'),
      canViewContact: perms.contains('CRM_CONTACT_VIEW'),
    );
  }

  @override
  Future<Result<String, CommandError>> confirm({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) =>
      _send('booking.confirm', bookingId, expectedVersion, const {}, intentId);

  @override
  Future<Result<String, CommandError>> reject({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  }) => _send('booking.reject', bookingId, expectedVersion, {
    'reason_code': reasonCode,
  }, intentId);

  @override
  Future<Result<String, CommandError>> cancel({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  }) => _send('booking.cancel', bookingId, expectedVersion, {
    'reason_code': reasonCode,
  }, intentId);

  @override
  Future<Result<String, CommandError>> complete({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) =>
      _send('booking.complete', bookingId, expectedVersion, const {}, intentId);

  @override
  Future<Result<String, CommandError>> markNoShow({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) => _send(
    'booking.markNoShow',
    bookingId,
    expectedVersion,
    const {},
    intentId,
  );

  @override
  Future<Result<String, CommandError>> depositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    required String intentId,
  }) => _send('booking.depositEvent', bookingId, expectedVersion, {
    'event': event,
  }, intentId);

  @override
  Future<Result<String, CommandError>> refundEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    required String intentId,
  }) => _send('booking.refundEvent', bookingId, expectedVersion, {
    'event': event,
  }, intentId);

  Future<Result<String, CommandError>> _send(
    String command,
    String bookingId,
    int expectedVersion,
    Map<String, dynamic> payload,
    String intentId,
  ) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          command,
          payload,
          aggregateId: bookingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
