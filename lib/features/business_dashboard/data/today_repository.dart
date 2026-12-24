import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/business_dashboard/domain/today_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class TodayDashboardRepository {
  Future<TodayDashboardData> fetchToday(
    String brandId, {
    String? branchId,
    DateTime? now,
  });
}

final todayDashboardRepositoryProvider = Provider<TodayDashboardRepository>(
  (ref) => SupabaseTodayDashboardRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseTodayDashboardRepository implements TodayDashboardRepository {
  SupabaseTodayDashboardRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<TodayDashboardData> fetchToday(
    String brandId, {
    String? branchId,
    DateTime? now,
  }) async {
    final current = (now ?? DateTime.now()).toUtc();
    final dayStart = DateTime.utc(current.year, current.month, current.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final branchRows = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId)
        .order('name');
    final branches = branchRows
        .map(
          (r) => TodayBranchOption(
            id: r['id'] as String,
            name: r['name'] as String? ?? '',
          ),
        )
        .toList();

    var query = _client
        .from('v_brand_bookings')
        .select(
          'id,branch_id,code,booking_status,booking_origin,scheduled_start_at,request_expires_at',
        )
        .eq('brand_id', brandId);
    if (branchId != null && branchId.isNotEmpty) {
      query = query.eq('branch_id', branchId);
    }
    final bookingRows = await query.order('scheduled_start_at');

    var todayCount = 0;
    var marketplace = 0;
    var shareLink = 0;
    var manual = 0;
    final actions = <TodayActionItem>[];

    for (final row in bookingRows) {
      final start = DateTime.parse(row['scheduled_start_at'] as String).toUtc();
      final status = row['booking_status'] as String? ?? 'REQUESTED';
      final origin = row['booking_origin'] as String? ?? 'UNKNOWN';
      final expiresRaw = row['request_expires_at'] as String?;
      final expiresAt = expiresRaw == null
          ? null
          : DateTime.tryParse(expiresRaw)?.toUtc();

      if (!start.isBefore(dayStart) && start.isBefore(dayEnd)) {
        todayCount++;
      }
      switch (origin) {
        case 'MARKETPLACE_DISCOVERY':
          marketplace++;
        case 'BRAND_SHARE_LINK':
          shareLink++;
        case 'MANUAL_EXTERNAL':
          manual++;
      }
      if (status == 'REQUESTED') {
        actions.add(
          TodayActionItem(
            bookingId: row['id'] as String,
            branchId: row['branch_id'] as String,
            code: row['code'] as String? ?? '',
            bookingStatus: status,
            kind: 'APPROVAL',
            scheduledStartAt: start,
          ),
        );
      } else if (status == 'AWAITING_DEPOSIT') {
        final expiringSoon =
            expiresAt != null &&
            expiresAt.isAfter(current) &&
            expiresAt.difference(current) <= const Duration(hours: 6);
        actions.add(
          TodayActionItem(
            bookingId: row['id'] as String,
            branchId: row['branch_id'] as String,
            code: row['code'] as String? ?? '',
            bookingStatus: status,
            kind: expiringSoon ? 'HOLD_EXPIRING' : 'DEPOSIT',
            scheduledStartAt: start,
          ),
        );
      }
    }

    DateTime? grantExpiresAt;
    var hasExpiringGrant = false;
    try {
      final entRows = await _client
          .from('v_my_brand_entitlement')
          .select('source,expires_at')
          .eq('brand_id', brandId)
          .limit(1);
      if (entRows.isNotEmpty) {
        final src = entRows.first['source'] as String?;
        final expRaw = entRows.first['expires_at'] as String?;
        if (src == 'PROMOTIONAL_GRANT' && expRaw != null) {
          grantExpiresAt = DateTime.tryParse(expRaw)?.toUtc();
          if (grantExpiresAt != null) {
            final diff = grantExpiresAt.difference(current);
            hasExpiringGrant =
                !diff.isNegative && diff <= const Duration(days: 14);
          }
        }
      }
    } catch (_) {
      hasExpiringGrant = false;
    }

    var collabCounts = const TodayCollabCounts();
    try {
      final castingRows = await _client
          .from('v_brand_castings')
          .select('id,session_id,starts_at,session_status')
          .eq('brand_id', brandId);
      final castingIds = castingRows
          .map((r) => r['id'] as String?)
          .whereType<String>()
          .toList(growable: false);
      final upcomingSessions = castingRows.where((r) {
        if (r['session_id'] == null || r['session_status'] != 'SCHEDULED') {
          return false;
        }
        final start = DateTime.tryParse(r['starts_at'] as String? ?? '')
            ?.toUtc();
        return start != null && !start.isBefore(current);
      }).length;
      final appRows = castingIds.isEmpty
          ? const <dynamic>[]
          : await _client
                .from('v_brand_casting_applications')
                .select('id,application_status')
                .inFilter('casting_id', castingIds)
                .inFilter('application_status', const [
                  'SUBMITTED',
                  'SHORTLISTED',
                  'COUNTER_PROPOSED',
                ]);
      final agreementRows = await _client
          .from('v_brand_session_agreements')
          .select('id,agreement_status')
          .eq('brand_id', brandId)
          .inFilter('agreement_status', const [
            'AWAITING_APPROVALS',
            'READY_TO_CONFIRM',
          ]);
      final delivRows = await _client
          .from('v_collaboration_deliverables')
          .select('id,deliverable_status')
          .inFilter('deliverable_status', const [
            'AWAITING_DELIVERY',
            'LINK_SUBMITTED',
          ]);
      collabCounts = TodayCollabCounts(
        pendingApplications: appRows.length,
        awaitingBrandSignature: agreementRows.length,
        deliverablesDue: delivRows.length,
        upcomingSessions: upcomingSessions,
      );
    } catch (_) {
      collabCounts = const TodayCollabCounts();
    }

    return TodayDashboardData(
      brandId: brandId,
      branches: branches,
      todayBookingCount: todayCount,
      pendingActions: actions,
      originCounts: TodayOriginCounts(
        marketplace: marketplace,
        brandShareLink: shareLink,
        manualExternal: manual,
      ),
      grantExpiresAt: grantExpiresAt,
      hasExpiringGrant: hasExpiringGrant,
      collabCounts: collabCounts,
    );
  }
}
