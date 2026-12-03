// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:beauty/main.dart';

void main() {
  testWidgets('Beauty app smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://esawieeauuoscbiamhwf.supabase.co',
      publishableKey: 'sb_publishable_efe3N9ctmFbS1ISAwSFJpQ_hrbEikq2',
      // Auth auto-refresh timers keep the widget-test fake-async zone from
      // ending cleanly, so disable them (there is no session to refresh).
      authOptions: const FlutterAuthClientOptions(autoRefreshToken: false),
    );

    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // The todos query is pending (no network in the test environment),
    // so the loading indicator should be shown.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
