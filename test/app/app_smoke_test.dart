import 'package:beauty/app/app.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the Arabic app title in RTL', (tester) async {
    const env = Env(
      supabaseUrl: 'https://example.invalid',
      supabasePublishableKey: 'placeholder',
      functionsUrl: 'https://example.invalid/functions',
      flavor: 'dev',
      linkDomain: 'example.invalid',
    );
    await tester.pumpWidget(const App(env: env));
    await tester.pumpAndSettle();
    final title = find.bySemanticsLabel('بيوتي');
    expect(title, findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.rtl);
    expect(
      ProviderScope.containerOf(tester.element(title)).read(envProvider),
      same(env),
    );
  });
}
