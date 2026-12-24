import 'package:beauty/app/app.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('loads on startup and refreshes stale settings on resume', (
    tester,
  ) async {
    var now = DateTime.utc(2026);
    var calls = 0;
    final cache = FeatureFlagsCache(
      now: () => now,
      load: () async {
        calls++;
        return const PublicSettings(flags: {}, config: {});
      },
    );
    const env = Env(
      supabaseUrl: 'https://example.invalid',
      supabasePublishableKey: 'key',
      functionsUrl: 'https://example.invalid',
      flavor: 'dev',
      linkDomain: 'example.invalid',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [featureFlagsProvider.overrideWith((ref) => cache)],
        child: const App(env: env),
      ),
    );
    await tester.pump();
    expect(calls, 1);
    now = now.add(const Duration(minutes: 10));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls, 2);
  });
}
