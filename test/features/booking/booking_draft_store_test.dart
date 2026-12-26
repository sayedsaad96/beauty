import 'dart:convert';

import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemorySecureKv implements SecureDraftKeyValue {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

BookingDraft _sampleDraft({
  required DateTime expiresAt,
  String resumeToken = 'resume-1',
  String? addressText = 'شارع 9 المعادي شقة 12',
  String? addressNotes = 'بجوار المترو',
}) => BookingDraft(
  intentId: 'intent-1',
  resumeToken: resumeToken,
  expiresAt: expiresAt,
  brandId: 'brand-1',
  branchId: 'branch-1',
  items: const [
    BookingSelectedItem(
      branchServiceId: 'bs-1',
      quantity: 1,
      executionMode: 'SEQUENTIAL',
      scheduleGroup: 0,
    ),
  ],
  locationMode: 'CLIENT_HOME',
  clientAreaId: 'area-1',
  addressText: addressText,
  addressNotes: addressNotes,
  dateIso: '2026-12-30',
  selectedSlot: const BookingPreviewSlot(
    startAtUtc: '2026-12-30T10:00:00Z',
    endAtUtc: '2026-12-30T12:00:00Z',
    planKind: 'REQUESTED',
    items: [],
  ),
  quoteHash: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
  expectedTotal: 3500,
  rebookSourceType: 'BOOKING',
  rebookSourceId: 'old-bk-1',
  attributionToken: 'tok-abc',
);

void main() {
  test('SecureBookingDraftStore never persists address or notes and purges legacy storage', () async {
    final kv = _InMemorySecureKv();
    var legacyPurges = 0;
    final store = SecureBookingDraftStore(
      secureStorage: kv,
      purgeLegacyStorage: () async => legacyPurges++,
    );
    final now = DateTime.utc(2026, 12, 25, 12);
    await store.save(
      _sampleDraft(expiresAt: now.add(const Duration(hours: 2))),
    );

    expect(legacyPurges, 1);
    final raw = kv.values[bookingDraftSecureKey]!;
    expect(raw, isNot(contains('شارع 9 المعادي')));
    expect(raw, isNot(contains('بجوار المترو')));
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    expect(decoded.containsKey('address_text'), isFalse);
    expect(decoded.containsKey('address_notes'), isFalse);
    expect(decoded['resume_token'], 'resume-1');
    expect(decoded['attribution_token'], 'tok-abc');
    expect(decoded['rebook_source_type'], 'BOOKING');
  });

  test('draft binds to single resume token and user, consumes ephemeral address once, and blocks second user', () async {
    final kv = _InMemorySecureKv();
    final store = SecureBookingDraftStore(
      secureStorage: kv,
      purgeLegacyStorage: () async {},
    );
    final now = DateTime.utc(2026, 12, 25, 12);
    await store.save(
      _sampleDraft(expiresAt: now.add(const Duration(hours: 1))),
    );

    // Matching resume token restores address/notes once and binds to user-1.
    final first = await store.readForResume(
      resumeToken: 'resume-1',
      currentUserId: 'user-1',
      now: now,
    );
    expect(first, isNotNull);
    expect(first!.addressText, 'شارع 9 المعادي شقة 12');
    expect(first.addressNotes, 'بجوار المترو');
    expect(first.claimedByUserId, 'user-1');

    // Re-reading same token as same user does not replay ephemeral address/notes.
    final replay = await store.readForResume(
      resumeToken: 'resume-1',
      currentUserId: 'user-1',
      now: now,
    );
    expect(replay, isNotNull);
    expect(replay!.addressText, isNull);
    expect(replay.addressNotes, isNull);

    // Different user cannot restore draft and triggers wipe.
    final otherUser = await store.readForResume(
      resumeToken: 'resume-1',
      currentUserId: 'user-2',
      now: now,
    );
    expect(otherUser, isNull);
    expect(kv.values.containsKey(bookingDraftSecureKey), isFalse);
  });

  test('mismatched token, missing token, clear(), and expiry never expose address or notes', () async {
    final kv = _InMemorySecureKv();
    final store = SecureBookingDraftStore(
      secureStorage: kv,
      purgeLegacyStorage: () async {},
    );
    final now = DateTime.utc(2026, 12, 25, 12);
    await store.save(
      _sampleDraft(expiresAt: now.add(const Duration(hours: 1))),
    );

    // Mismatched token returns null and drops ephemeral PII.
    expect(
      await store.readForResume(
        resumeToken: 'wrong-token',
        currentUserId: 'user-2',
        now: now,
      ),
      isNull,
    );

    // Save again, then expire: never returns ephemeral address/notes.
    await store.save(
      _sampleDraft(
        resumeToken: 'resume-exp',
        expiresAt: now.subtract(const Duration(minutes: 1)),
      ),
    );
    final expired = await store.readForResume(
      resumeToken: 'resume-exp',
      currentUserId: 'user-1',
      now: now,
    );
    expect(expired, isNotNull);
    expect(expired!.isExpired(now), isTrue);
    expect(expired.addressText, isNull);
    expect(expired.addressNotes, isNull);

    // Missing resume token for authenticated user wipes persisted draft.
    await store.save(
      _sampleDraft(
        resumeToken: 'resume-2',
        expiresAt: now.add(const Duration(hours: 1)),
      ),
    );
    expect(
      await store.readForResume(
        resumeToken: null,
        currentUserId: 'user-2',
        now: now,
      ),
      isNull,
    );
    expect(kv.values.containsKey(bookingDraftSecureKey), isFalse);

    // clear() removes both persisted draft and ephemeral address/notes.
    await store.save(
      _sampleDraft(
        resumeToken: 'resume-3',
        expiresAt: now.add(const Duration(hours: 1)),
      ),
    );
    await store.clear();
    expect(kv.values.containsKey(bookingDraftSecureKey), isFalse);
    expect(
      await store.readForResume(
        resumeToken: 'resume-3',
        currentUserId: 'user-1',
        now: now,
      ),
      isNull,
    );
  });
}
