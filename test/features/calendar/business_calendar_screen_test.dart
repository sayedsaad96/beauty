import 'package:beauty/app/app.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/calendar/data/calendar_repository.dart';
import 'package:beauty/features/calendar/domain/calendar_models.dart';
import 'package:beauty/features/calendar/presentation/business_calendar_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCalendarRepo implements BusinessCalendarRepository {
  @override
  Future<BusinessCalendarData> fetchCalendar({
    required String brandId,
    required DateTime rangeStartUtc,
    required DateTime rangeEndUtc,
    String? branchId,
  }) async => BusinessCalendarData(
    brandId: brandId,
    branches: const [CalendarBranchOption(id: 'br-1', name: 'الزمالك')],
    resources: const [],
    events: [
      CalendarEventItem(
        id: 'ev-1',
        branchId: 'br-1',
        title: 'B-100',
        source: CalendarEventSource.marketplace,
        startAtUtc: DateTime.utc(2026, 4, 24, 10),
        endAtUtc: DateTime.utc(2026, 4, 24, 12),
      ),
      CalendarEventItem(
        id: 'ev-2',
        branchId: 'br-1',
        title: 'M-200',
        source: CalendarEventSource.manual,
        startAtUtc: DateTime.utc(2026, 4, 24, 13),
        endAtUtc: DateTime.utc(2026, 4, 24, 14),
      ),
      CalendarEventItem(
        id: 'tb-1',
        branchId: 'br-1',
        title: 'صيانة',
        source: CalendarEventSource.blocked,
        startAtUtc: DateTime.utc(2026, 4, 24, 15),
        endAtUtc: DateTime.utc(2026, 4, 24, 16),
      ),
    ],
  );
}

void main() {
  setUpAll(() async {
    await initializeTimeFormatting();
  });

  testWidgets(
    'AT-15 AT-21 renders marketplace, manual, and blocked items with text labels on Cairo DST day',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            businessCalendarRepositoryProvider.overrideWithValue(
              _FakeCalendarRepo(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BusinessCalendarScreen(
              brandId: 'brand-1',
              initialDate: DateTime.utc(2026, 4, 24),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('B-100'), findsOneWidget);
      expect(find.text('M-200'), findsOneWidget);
      expect(find.text('صيانة'), findsOneWidget);
      expect(find.text('السوق'), findsWidgets);
      expect(find.text('خارجي'), findsWidgets);
      expect(find.text('وقت محظور'), findsWidgets);
      // Cairo DST (+03:00 on 2026-04-24 after 00:00 transition): 10:00 UTC => 13:00 local
      expect(find.text('13:00'), findsOneWidget);
    },
  );
}
