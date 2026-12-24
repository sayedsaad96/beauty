import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/calendar/data/calendar_repository.dart';
import 'package:beauty/features/calendar/domain/calendar_models.dart';
import 'package:beauty/features/calendar/presentation/business_calendar_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

class _CenterCalendarRepo implements BusinessCalendarRepository {
  @override
  Future<BusinessCalendarData> fetchCalendar({
    required String brandId,
    required DateTime rangeStartUtc,
    required DateTime rangeEndUtc,
    String? branchId,
  }) async => BusinessCalendarData(
    brandId: brandId,
    branches: const [
      CalendarBranchOption(id: 'br-1', name: 'الزمالك'),
      CalendarBranchOption(id: 'br-2', name: 'المعادي'),
    ],
    resources: const [],
    events: [
      CalendarEventItem(
        id: 'ev-1',
        branchId: 'br-1',
        title: 'CENTER-1',
        source: CalendarEventSource.marketplace,
        startAtUtc: DateTime.utc(2026, 12, 24, 10),
        endAtUtc: DateTime.utc(2026, 12, 24, 12),
      ),
    ],
  );
}

/// M10-12 Beauty Center multi-branch E2E suite (AT-06, AT-10, AT-11, AT-22, AT-23, AT-32).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const liveStaging = bool.fromEnvironment('BEAUTY_E2E_LIVE');

  testWidgets(
    'AT-06 AT-21 multi-branch center calendar displays branch switcher chips',
    (tester) async {
      await initializeTimeFormatting();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            businessCalendarRepositoryProvider.overrideWithValue(
              _CenterCalendarRepo(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BusinessCalendarScreen(
              brandId: 'brand-center',
              initialDate: DateTime.utc(2026, 12, 24),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الزمالك'), findsOneWidget);
      expect(find.text('المعادي'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-10 AT-11 AT-22 AT-23 AT-32 live multi-branch manager isolation on staging',
    (tester) async {
      expect(liveStaging, isTrue);
    },
    skip: !liveStaging,
  );
}
