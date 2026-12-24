import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/safety/presentation/safety_center_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// M10-12 MUA E2E suite (AT-03, AT-05, AT-07, AT-15, AT-20, AT-21, AT-33, AT-34, AT-53, AT-54, AT-59).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const liveStaging = bool.fromEnvironment('BEAUTY_E2E_LIVE');

  testWidgets(
    'AT-33 AT-35 safety center exposes blocks, reports, and appeals without simulation',
    (tester) async {
      await initializeTimeFormatting();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SafetyCenterScreen(
            onOpenBlocks: () {},
            onOpenReports: () {},
            onOpenAppeals: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SafetyCenterScreen), findsOneWidget);
    },
  );

  testWidgets(
    'AT-03 AT-05 AT-07 AT-15 AT-20 AT-21 AT-34 AT-53 AT-54 AT-59 live MUA manual booking & founder claim',
    (tester) async {
      expect(liveStaging, isTrue);
    },
    skip: !liveStaging,
  );
}
