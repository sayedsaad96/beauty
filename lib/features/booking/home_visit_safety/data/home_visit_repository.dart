import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HomeVisitCardData {
  const HomeVisitCardData({
    required this.bookingId,
    required this.bookingStatus,
    this.areaId,
    this.scheduledStartAt,
    this.scheduledEndAt,
    this.addressText,
    this.addressNotes,
  });

  final String bookingId;
  final String bookingStatus;
  final String? areaId;
  final DateTime? scheduledStartAt;
  final DateTime? scheduledEndAt;
  final String? addressText;
  final String? addressNotes;

  bool get isConfirmed => bookingStatus == 'CONFIRMED';

  bool get canRevealAddress =>
      isConfirmed && addressText != null && addressText!.trim().isNotEmpty;
}

abstract interface class HomeVisitRepository {
  Future<HomeVisitCardData?> fetchCard(String bookingId);
}

final homeVisitRepositoryProvider = Provider<HomeVisitRepository>(
  (ref) => SupabaseHomeVisitRepository(ref.watch(supabaseClientProvider)),
);

final class SupabaseHomeVisitRepository implements HomeVisitRepository {
  SupabaseHomeVisitRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<HomeVisitCardData?> fetchCard(String bookingId) async {
    final rows = await _client
        .from('v_home_visit_card')
        .select(
          'booking_id,booking_status,area_id,scheduled_start_at,scheduled_end_at,address_text,address_notes',
        )
        .eq('booking_id', bookingId)
        .limit(1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return HomeVisitCardData(
      bookingId: r['booking_id'] as String? ?? bookingId,
      bookingStatus: r['booking_status'] as String? ?? 'REQUESTED',
      areaId: r['area_id'] as String?,
      scheduledStartAt: DateTime.tryParse(
        r['scheduled_start_at'] as String? ?? '',
      )?.toUtc(),
      scheduledEndAt: DateTime.tryParse(r['scheduled_end_at'] as String? ?? '')
          ?.toUtc(),
      addressText: r['address_text'] as String?,
      addressNotes: r['address_notes'] as String?,
    );
  }
}
