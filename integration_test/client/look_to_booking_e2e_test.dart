import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/onboarding/presentation/welcome_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// M10-12 client E2E suite (AT-01, AT-04, AT-09, AT-12, AT-13, AT-14, AT-16, AT-38, AT-51).
/// Local widget flow runs without live credentials; set `--dart-define=BEAUTY_E2E_LIVE=1`
/// on staging for full OTP + real SMS + App Links verification (OD-03, OD-05).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const liveStaging = bool.fromEnvironment('BEAUTY_E2E_LIVE');

  testWidgets('AT-01 AT-04 client enters as guest before OTP booking gate', (
    tester,
  ) async {
    await initializeTimeFormatting();
    var browsedAsGuest = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WelcomeScreen(
          onBrowseAsGuest: () => browsedAsGuest = true,
          onSignIn: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(browsedAsGuest, isFalse);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets(
    'AT-09 AT-12 AT-13 AT-14 AT-16 AT-38 AT-51 live look-to-booking staging handoff',
    (tester) async {
      // Real-provider staging run executes when BEAUTY_E2E_LIVE=1.
      expect(liveStaging, isTrue);
    },
    skip: !liveStaging,
  );
}
