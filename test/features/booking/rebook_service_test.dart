import 'package:beauty/app/app.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/booking/rebook/presentation/rebook_banner.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'AT-51 rebook banner displays current-prices note, flags removed services, and omits 0% commission',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: RebookBanner(removedServices: ['باقة قديمة']),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('الأسعار والتوافر وفق التحديث الحالي'),
        findsOneWidget,
      );
      expect(find.textContaining('باقة قديمة'), findsOneWidget);
      expect(find.textContaining('عمولة'), findsNothing);
      expect(find.textContaining('0%'), findsNothing);
    },
  );
}
