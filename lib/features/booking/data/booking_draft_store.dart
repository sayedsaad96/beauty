import 'dart:convert';

import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _legacyDraftKey = 'beauty_pending_booking_draft_v1';
const bookingDraftSecureKey = 'beauty_pending_booking_draft_v2';

/// Computes draft expiry as min(attribution_ttl_days, 2 hours).
DateTime computeBookingDraftExpiry({
  required DateTime now,
  int attributionTtlDays = 7,
}) {
  const twoHours = Duration(hours: 2);
  final attributionTtl = Duration(days: attributionTtlDays.clamp(0, 365));
  final ttl = attributionTtl < twoHours ? attributionTtl : twoHours;
  return now.add(ttl);
}

abstract interface class SecureDraftKeyValue {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

final class _FlutterSecureDraftKeyValue implements SecureDraftKeyValue {
  const _FlutterSecureDraftKeyValue(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

abstract interface class BookingDraftStore {
  Future<void> save(BookingDraft draft);

  Future<BookingDraft?> readForResume({
    required String? resumeToken,
    required String? currentUserId,
    DateTime? now,
  });

  Future<void> clear();
}

final bookingDraftStoreProvider = Provider<BookingDraftStore>(
  (ref) => SecureBookingDraftStore(),
);

final class _EphemeralHomeDetails {
  const _EphemeralHomeDetails({
    required this.resumeToken,
    required this.expiresAt,
    this.addressText,
    this.addressNotes,
  });

  final String resumeToken;
  final DateTime expiresAt;
  final String? addressText;
  final String? addressNotes;
}

/// Stores minimized booking selection in encrypted secure storage, bound to a
/// single login-resume token and claimed user. Home address and notes stay in
/// volatile RAM only and are never persisted to disk.
final class SecureBookingDraftStore implements BookingDraftStore {
  SecureBookingDraftStore({
    SecureDraftKeyValue? secureStorage,
    Future<void> Function()? purgeLegacyStorage,
  }) : _storage =
           secureStorage ??
           const _FlutterSecureDraftKeyValue(FlutterSecureStorage()),
       _purgeLegacy = purgeLegacyStorage ?? _defaultPurgeLegacyDraft;

  final SecureDraftKeyValue _storage;
  final Future<void> Function() _purgeLegacy;
  _EphemeralHomeDetails? _ephemeralHomeDetails;

  static Future<void> _defaultPurgeLegacyDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyDraftKey);
    } catch (_) {
      // Ignore missing legacy store or unavailable test plugin channels.
    }
  }

  Future<void> _purgeLegacyQuietly() async {
    try {
      await _purgeLegacy();
    } catch (_) {
      // Best-effort purge of legacy plaintext draft storage.
    }
  }

  Future<BookingDraft?> _readPersisted() async {
    final raw = await _storage.read(bookingDraftSecureKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return BookingDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await clear();
      return null;
    }
  }

  @override
  Future<void> save(BookingDraft draft) async {
    await _purgeLegacyQuietly();
    final hasPrivate =
        (draft.addressText != null && draft.addressText!.isNotEmpty) ||
        (draft.addressNotes != null && draft.addressNotes!.isNotEmpty);
    _ephemeralHomeDetails = hasPrivate
        ? _EphemeralHomeDetails(
            resumeToken: draft.resumeToken,
            expiresAt: draft.expiresAt,
            addressText: draft.addressText,
            addressNotes: draft.addressNotes,
          )
        : null;
    final minimized = draft.copyWith(clearPrivateDetails: true);
    await _storage.write(bookingDraftSecureKey, jsonEncode(minimized.toJson()));
  }

  @override
  Future<BookingDraft?> readForResume({
    required String? resumeToken,
    required String? currentUserId,
    DateTime? now,
  }) async {
    await _purgeLegacyQuietly();
    if (resumeToken == null || resumeToken.isEmpty) {
      _ephemeralHomeDetails = null;
      final existing = await _readPersisted();
      if (existing != null &&
          ((now != null && existing.isExpired(now)) || currentUserId != null)) {
        await clear();
      }
      return null;
    }

    final draft = await _readPersisted();
    if (draft == null) {
      _ephemeralHomeDetails = null;
      return null;
    }
    if (draft.resumeToken != resumeToken) {
      _ephemeralHomeDetails = null;
      return null;
    }
    if (draft.claimedByUserId != null &&
        draft.claimedByUserId != currentUserId) {
      await clear();
      return null;
    }
    if (now != null && draft.isExpired(now)) {
      _ephemeralHomeDetails = null;
      return draft.copyWith(clearPrivateDetails: true);
    }

    final ephemeral = _ephemeralHomeDetails;
    _ephemeralHomeDetails = null;
    final matchingEphemeral =
        ephemeral != null &&
            ephemeral.resumeToken == resumeToken &&
            (now == null || ephemeral.expiresAt.isAfter(now))
        ? ephemeral
        : null;

    if (currentUserId != null && draft.claimedByUserId == null) {
      final claimed = draft.copyWith(
        claimedByUserId: currentUserId,
        clearPrivateDetails: true,
      );
      await _storage.write(bookingDraftSecureKey, jsonEncode(claimed.toJson()));
      return claimed.copyWith(
        addressText: matchingEphemeral?.addressText,
        addressNotes: matchingEphemeral?.addressNotes,
      );
    }

    return draft.copyWith(
      addressText: matchingEphemeral?.addressText,
      addressNotes: matchingEphemeral?.addressNotes,
    );
  }

  @override
  Future<void> clear() async {
    _ephemeralHomeDetails = null;
    await _purgeLegacyQuietly();
    await _storage.delete(bookingDraftSecureKey);
  }
}
