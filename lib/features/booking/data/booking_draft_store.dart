import 'dart:convert';

import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _draftKey = 'beauty_pending_booking_draft_v1';

/// Computes draft expiry as min(attribution_ttl_days, 2 hours).
DateTime computeBookingDraftExpiry({
  required DateTime now,
  int attributionTtlDays = 7,
}) {
  final twoHours = const Duration(hours: 2);
  final attributionTtl = Duration(days: attributionTtlDays.clamp(0, 365));
  final ttl = attributionTtl < twoHours ? attributionTtl : twoHours;
  return now.add(ttl);
}

abstract interface class BookingDraftStore {
  Future<void> save(BookingDraft draft);
  Future<BookingDraft?> read();
  Future<void> clear();
}

final bookingDraftStoreProvider = Provider<BookingDraftStore>(
  (ref) => const SharedPrefsBookingDraftStore(),
);

final class SharedPrefsBookingDraftStore implements BookingDraftStore {
  const SharedPrefsBookingDraftStore();

  @override
  Future<void> save(BookingDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_draftKey, jsonEncode(draft.toJson()));
  }

  @override
  Future<BookingDraft?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return BookingDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
  }
}
