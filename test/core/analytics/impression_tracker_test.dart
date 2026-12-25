import 'package:beauty/core/analytics/impression_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AT-54 does not emit impressions when analytics consent is off', () {
    final emitted = <ImpressionRecord>[];
    final tracker = ImpressionTracker(
      sink: (record) async => emitted.add(record),
    );

    final recorded = tracker.record(
      ImpressionEventName.brandProfileViewed,
      '11111111-1111-4111-8111-111111111111',
    );

    expect(recorded, isFalse);
    expect(emitted, isEmpty);
  });

  test(
    'AT-54 emits unique PII-free impressions when analytics consent is granted',
    () async {
      final emitted = <ImpressionRecord>[];
      final fixedTime = DateTime.utc(2026, 12, 25, 10);
      final tracker = ImpressionTracker(
        analyticsConsentGranted: true,
        sink: (record) async => emitted.add(record),
        clock: () => fixedTime,
      );

      expect(
        tracker.record(ImpressionEventName.brandProfileViewed, '   '),
        isFalse,
      );
      expect(
        tracker.record(
          ImpressionEventName.brandProfileViewed,
          '11111111-1111-4111-8111-111111111111',
        ),
        isTrue,
      );
      // Duplicate target within same session is suppressed.
      expect(
        tracker.record(
          ImpressionEventName.brandProfileViewed,
          '11111111-1111-4111-8111-111111111111',
        ),
        isFalse,
      );
      expect(
        tracker.record(
          ImpressionEventName.lookViewed,
          '22222222-2222-4222-8222-222222222222',
        ),
        isTrue,
      );

      await Future<void>.delayed(Duration.zero);
      expect(emitted, hasLength(2));
      expect(emitted.first.toJson(), {
        'event_name': 'brand_profile_viewed',
        'target_id': '11111111-1111-4111-8111-111111111111',
        'occurred_at': '2026-12-25T10:00:00.000Z',
      });
      expect(emitted.last.toJson(), {
        'event_name': 'look_viewed',
        'target_id': '22222222-2222-4222-8222-222222222222',
        'occurred_at': '2026-12-25T10:00:00.000Z',
      });
    },
  );

  test('AT-54 swallows sink errors without crashing UI', () async {
    final tracker = ImpressionTracker(
      analyticsConsentGranted: true,
      sink: (_) async => throw StateError('offline'),
    );

    expect(
      tracker.record(
        ImpressionEventName.lookViewed,
        '33333333-3333-4333-8333-333333333333',
      ),
      isTrue,
    );
    await Future<void>.delayed(Duration.zero);
  });
}
