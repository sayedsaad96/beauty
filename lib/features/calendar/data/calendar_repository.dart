import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/calendar/domain/calendar_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class BusinessCalendarRepository {
  Future<BusinessCalendarData> fetchCalendar({
    required String brandId,
    required DateTime rangeStartUtc,
    required DateTime rangeEndUtc,
    String? branchId,
  });
}

final businessCalendarRepositoryProvider = Provider<BusinessCalendarRepository>(
  (ref) =>
      SupabaseBusinessCalendarRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseBusinessCalendarRepository implements BusinessCalendarRepository {
  SupabaseBusinessCalendarRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<BusinessCalendarData> fetchCalendar({
    required String brandId,
    required DateTime rangeStartUtc,
    required DateTime rangeEndUtc,
    String? branchId,
  }) async {
    final branchRows = await _client
        .from('branches')
        .select('id,name,timezone')
        .eq('brand_id', brandId)
        .order('name');
    final branches = branchRows
        .map(
          (r) => CalendarBranchOption(
            id: r['id'] as String,
            name: r['name'] as String? ?? '',
            timezone: r['timezone'] as String? ?? 'Africa/Cairo',
          ),
        )
        .toList();
    final branchIds = branchId != null && branchId.isNotEmpty
        ? [branchId]
        : branches.map((b) => b.id).toList(growable: false);
    final tzByBranch = {for (final b in branches) b.id: b.timezone};

    final resourceRows = branchIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('resources')
              .select('id,branch_id,name')
              .inFilter('branch_id', branchIds);
    final resources = resourceRows
        .cast<Map<String, dynamic>>()
        .map(
          (r) => CalendarResourceOption(
            id: r['id'] as String,
            branchId: r['branch_id'] as String,
            name: r['name'] as String? ?? '',
          ),
        )
        .toList();

    final events = <CalendarEventItem>[];
    if (branchIds.isNotEmpty) {
      final bookingRows = await _client
          .from('v_brand_bookings')
          .select(
            'id,branch_id,code,booking_status,booking_origin,scheduled_start_at,scheduled_end_at',
          )
          .eq('brand_id', brandId)
          .inFilter('branch_id', branchIds)
          .gte('scheduled_start_at', rangeStartUtc.toUtc().toIso8601String())
          .lt('scheduled_start_at', rangeEndUtc.toUtc().toIso8601String());
      for (final b in bookingRows) {
        final bid = b['branch_id'] as String;
        events.add(
          CalendarEventItem(
            id: b['id'] as String,
            branchId: bid,
            title: b['code'] as String? ?? '',
            status: b['booking_status'] as String?,
            source: originToCalendarSource(b['booking_origin'] as String?),
            startAtUtc: DateTime.parse(b['scheduled_start_at'] as String)
                .toUtc(),
            endAtUtc: DateTime.parse(b['scheduled_end_at'] as String).toUtc(),
            timezone: tzByBranch[bid] ?? 'Africa/Cairo',
          ),
        );
      }

      final blockRows = await _client
          .from('time_blocks')
          .select('id,branch_id,resource_id,start_at,end_at,reason_code,note')
          .inFilter('branch_id', branchIds)
          .gte('start_at', rangeStartUtc.toUtc().toIso8601String())
          .lt('start_at', rangeEndUtc.toUtc().toIso8601String());
      for (final t in blockRows) {
        final bid = t['branch_id'] as String;
        final note = t['note'] as String?;
        events.add(
          CalendarEventItem(
            id: t['id'] as String,
            branchId: bid,
            resourceId: t['resource_id'] as String?,
            title: (note != null && note.trim().isNotEmpty)
                ? note
                : (t['reason_code'] as String? ?? 'CLOSED'),
            source: CalendarEventSource.blocked,
            startAtUtc: DateTime.parse(t['start_at'] as String).toUtc(),
            endAtUtc: DateTime.parse(t['end_at'] as String).toUtc(),
            timezone: tzByBranch[bid] ?? 'Africa/Cairo',
          ),
        );
      }

      try {
        final sessionRows = await _client
            .from('v_brand_castings')
            .select(
              'session_id,branch_id,title,starts_at,ends_at,session_status',
            )
            .eq('brand_id', brandId)
            .inFilter('branch_id', branchIds)
            .not('session_id', 'is', null)
            .eq('session_status', 'SCHEDULED')
            .gte('starts_at', rangeStartUtc.toUtc().toIso8601String())
            .lt('starts_at', rangeEndUtc.toUtc().toIso8601String());
        for (final s in sessionRows) {
          final sid = s['session_id'] as String?;
          final bid = s['branch_id'] as String?;
          if (sid == null || bid == null) continue;
          events.add(
            CalendarEventItem(
              id: sid,
              branchId: bid,
              title: s['title'] as String? ?? '',
              status: s['session_status'] as String?,
              source: CalendarEventSource.collaboration,
              startAtUtc: DateTime.parse(s['starts_at'] as String).toUtc(),
              endAtUtc: DateTime.parse(s['ends_at'] as String).toUtc(),
              timezone: tzByBranch[bid] ?? 'Africa/Cairo',
            ),
          );
        }
      } catch (_) {
        // Optional collaboration overlay; bookings and blocks remain intact.
      }
    }

    events.sort((a, b) => a.startAtUtc.compareTo(b.startAtUtc));
    return BusinessCalendarData(
      brandId: brandId,
      branches: branches,
      resources: resources,
      events: events,
    );
  }
}
