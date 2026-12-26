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
    String? disputeId,
    required String intentId,
  });
}

final bookingAdminRepositoryProvider = Provider<BookingAdminRepository>(
  (ref) =>
      SupabaseBookingAdminRepository(ref, ref.watch(supabaseClientProvider)),
);

BusinessBookingDetail buildBusinessBookingDetail({
  required String brandId,
  required Map<String, dynamic> bookingRow,
  required Set<String> permissions,
  Map<String, dynamic>? depositRow,
  String? resolvedRefundDisputeId,
}) {
  final canVerifyDeposits = permissions.contains('DEPOSITS_VERIFY');
  final bookingId = bookingRow['id'] as String;
  var depositStatus = 'NOT_REQUIRED';
  num depositAmountSnapshot = 0;
  String? depositInstructions;
  String? paymentReference;
  if (canVerifyDeposits) {
    if (depositRow == null) {
      throw StateError(
        'Missing booking deposit snapshot for booking $bookingId',
      );
    }
    final status = depositRow['deposit_status'] as String?;
    if (status == null || status.isEmpty) {
      throw StateError('Missing booking deposit status for booking $bookingId');
    }
    depositStatus = status;
    depositAmountSnapshot = (depositRow['amount_snapshot'] as num?) ?? 0;
    depositInstructions = depositRow['instructions_snapshot'] as String?;
    paymentReference = depositRow['payment_reference'] as String?;
  }

  return BusinessBookingDetail(
    id: bookingId,
    code: bookingRow['code'] as String? ?? '',
    brandId: brandId,
    branchId: bookingRow['branch_id'] as String,
    bookingStatus: bookingRow['booking_status'] as String? ?? 'REQUESTED',
    depositStatus: depositStatus,
    depositAmountSnapshot: depositAmountSnapshot,
    depositInstructions: depositInstructions,
    depositHoldExpiresAt: bookingRow['deposit_hold_expires_at'] == null
        ? null
        : DateTime.tryParse(bookingRow['deposit_hold_expires_at'] as String)
              ?.toUtc(),
    paymentReference: paymentReference,
    refundEligibleOnCancel: bookingRow['refund_eligible_on_cancel'] == true,
    resolvedRefundDisputeId: resolvedRefundDisputeId,
    bookingOrigin: bookingRow['booking_origin'] as String? ?? 'UNKNOWN',
    customerRelationship:
        bookingRow['customer_relationship'] as String? ?? 'UNKNOWN',
    locationMode: bookingRow['location_mode'] as String? ?? 'IN_BRANCH',
    scheduledStartAt: DateTime.parse(
      bookingRow['scheduled_start_at'] as String,
    ),
    scheduledEndAt: DateTime.parse(bookingRow['scheduled_end_at'] as String),
    totalSnapshot: (bookingRow['total_snapshot'] as num?) ?? 0,
    version: (bookingRow['version'] as num?)?.toInt() ?? 1,
    customerPhone: bookingRow['customer_phone'] as String?,
    canManageBookings: permissions.contains('BOOKINGS_MANAGE'),
    canVerifyDeposits: canVerifyDeposits,
    canViewContact: permissions.contains('CRM_CONTACT_VIEW'),
  );
}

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
          'id,code,brand_id,branch_id,booking_status,booking_origin,customer_relationship,location_mode,scheduled_start_at,scheduled_end_at,total_snapshot,version,customer_phone,deposit_hold_expires_at,refund_eligible_on_cancel',
        )
        .eq('id', bookingId)
        .eq('brand_id', brandId)
        .limit(1);
    if (rows.isEmpty) return null;
    final b = rows.first;
    final branchId = b['branch_id'] as String;
    final perms = await _permissionsForBranch(brandId, branchId);
    Map<String, dynamic>? depositRow;
    String? resolvedRefundDisputeId;
    if (perms.contains('DEPOSITS_VERIFY')) {
      final depositRows = await _client
          .from('booking_deposits')
          .select(
            'deposit_status,amount_snapshot,instructions_snapshot,payment_reference',
          )
          .eq('booking_id', bookingId)
          .limit(1);
      depositRow = depositRows.firstOrNull;
      final disputeRows = await _client
          .from('booking_disputes')
          .select('id')
          .eq('booking_id', bookingId)
          .eq('dispute_status', 'RESOLVED')
          .eq('resolution_code', 'REFUND_DUE')
          .limit(1);
      if (disputeRows.isNotEmpty) {
        resolvedRefundDisputeId = disputeRows.first['id'] as String?;
      }
    }
    return buildBusinessBookingDetail(
      brandId: brandId,
      bookingRow: b,
      permissions: perms,
      depositRow: depositRow,
      resolvedRefundDisputeId: resolvedRefundDisputeId,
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
    String? disputeId,
    required String intentId,
  }) => _send('booking.refundEvent', bookingId, expectedVersion, {
    'event': event,
    'dispute_id': ?disputeId,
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
