import 'package:beauty/core/flags/feature_flags.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'refreshes only after ten minutes and retains last good data on failure',
    () async {
      var now = DateTime.utc(2026);
      var calls = 0;
      var fail = false;
      final cache = FeatureFlagsCache(
        now: () => now,
        load: () async {
          calls++;
          if (fail) throw StateError('offline');
          return const PublicSettings(
            flags: {'feature': true},
            config: {'limit': 3},
          );
        },
      );
      await cache.refresh();
      expect(cache.value.isEnabled('feature'), isTrue);
      expect(cache.value.config['limit'], 3);
      now = now.add(const Duration(minutes: 9));
      await cache.refresh();
      expect(calls, 1);
      now = now.add(const Duration(minutes: 1));
      fail = true;
      await cache.refresh();
      expect(calls, 2);
      expect(cache.value.isEnabled('feature'), isTrue);
      expect(cache.value.isEnabled('unknown'), isFalse);
      fail = false;
      await cache.refresh();
      expect(calls, 3);
    },
  );
}
