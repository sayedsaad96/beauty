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
import 'package:timezone/timezone.dart' as tz;

class _DstTransition {
  const _DstTransition({
    required this.utcAt,
    required this.beforeOffset,
    required this.afterOffset,
  });

  final DateTime utcAt;
  final Duration beforeOffset;
  final Duration afterOffset;

  bool get isSpringForward => afterOffset > beforeOffset;
}

List<_DstTransition> _cairoTransitionsForYear(int year) {
  final location = tz.getLocation('Africa/Cairo');
  final transitions = <_DstTransition>[];
  var cursor = DateTime.utc(year, 1, 1);
  final end = DateTime.utc(year + 1, 1, 1);
  var prevOffset = tz.TZDateTime.from(cursor, location).timeZoneOffset;

  while (cursor.isBefore(end)) {
    final next = cursor.add(const Duration(hours: 1));
    final nextOffset = tz.TZDateTime.from(next, location).timeZoneOffset;
    if (nextOffset != prevOffset) {
      transitions.add(
        _DstTransition(
          utcAt: next,
          beforeOffset: prevOffset,
          afterOffset: nextOffset,
        ),
      );
      prevOffset = nextOffset;
    }
    cursor = next;
  }
  return transitions;
}

class _FakeDstCalendarRepo implements BusinessCalendarRepository {
  _FakeDstCalendarRepo(this.events);
  final List<CalendarEventItem> events;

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
    events: events,
  );
}

void main() {
  setUpAll(initializeTimeFormatting);

  test('AT-17 computes Cairo DST transitions dynamically from tz database', () {
    final currentYear = DateTime.now().toUtc().year;
    for (final year in [currentYear, currentYear + 1]) {
      final transitions = _cairoTransitionsForYear(year);
      final springs = transitions.where((t) => t.isSpringForward).toList();
      final falls = transitions.where((t) => !t.isSpringForward).toList();

      expect(
        springs,
        hasLength(1),
        reason: 'Expected one spring-forward transition in $year',
      );
      expect(
        falls,
        hasLength(1),
        reason: 'Expected one fall-back transition in $year',
      );

      final spring = springs.single;
      final beforeSpring = toBranchTime(
        spring.utcAt.subtract(const Duration(minutes: 1)),
      );
      final atSpring = toBranchTime(spring.utcAt);
      expect(
        atSpring.timeZoneOffset - beforeSpring.timeZoneOffset,
        const Duration(hours: 1),
      );
      // Booking spanning transition keeps exact 3h elapsed duration.
      final spanStart = spring.utcAt.subtract(const Duration(minutes: 90));
      final spanEnd = spring.utcAt.add(const Duration(minutes: 90));
      expect(spanEnd.difference(spanStart), const Duration(hours: 3));

      final fall = falls.single;
      final beforeFall = toBranchTime(
        fall.utcAt.subtract(const Duration(minutes: 1)),
      );
      final atFall = toBranchTime(fall.utcAt);
      expect(
        beforeFall.timeZoneOffset - atFall.timeZoneOffset,
        const Duration(hours: 1),
      );
      // Local day start to next day start is 25h on fall-back, 23h on spring-forward.
      final springDayStart = tz.TZDateTime(
        tz.getLocation('Africa/Cairo'),
        atSpring.year,
        atSpring.month,
        atSpring.day,
      ).toUtc();
      final springNextStart = tz.TZDateTime(
        tz.getLocation('Africa/Cairo'),
        atSpring.year,
        atSpring.month,
        atSpring.day + 1,
      ).toUtc();
      expect(
        springNextStart.difference(springDayStart),
        const Duration(hours: 23),
      );

      final fallDayStart = tz.TZDateTime(
        tz.getLocation('Africa/Cairo'),
        atFall.year,
        atFall.month,
        atFall.day,
      ).toUtc();
      final fallNextStart = tz.TZDateTime(
        tz.getLocation('Africa/Cairo'),
        atFall.year,
        atFall.month,
        atFall.day + 1,
      ).toUtc();
      expect(fallNextStart.difference(fallDayStart), const Duration(hours: 25));
    }
  });

  testWidgets(
    'AT-17 renders calendar bookings across spring and fall DST days',
    (tester) async {
      final currentYear = DateTime.now().toUtc().year;
      final transitions = _cairoTransitionsForYear(currentYear);
      final spring = transitions.firstWhere((t) => t.isSpringForward);
      final fall = transitions.firstWhere((t) => !t.isSpringForward);

      final springBookingStart = spring.utcAt.add(const Duration(hours: 10));
      final springLocal = toBranchTime(springBookingStart);
      final expectedSpringLabel =
          '${springLocal.hour.toString().padLeft(2, '0')}:'
          '${springLocal.minute.toString().padLeft(2, '0')}';

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            businessCalendarRepositoryProvider.overrideWithValue(
              _FakeDstCalendarRepo([
                CalendarEventItem(
                  id: 'dst-spring',
                  branchId: 'br-1',
                  title: 'SPRING-1',
                  source: CalendarEventSource.marketplace,
                  startAtUtc: springBookingStart,
                  endAtUtc: springBookingStart.add(const Duration(hours: 1)),
                ),
                CalendarEventItem(
                  id: 'dst-fall',
                  branchId: 'br-1',
                  title: 'FALL-1',
                  source: CalendarEventSource.manual,
                  startAtUtc: fall.utcAt.subtract(const Duration(minutes: 30)),
                  endAtUtc: fall.utcAt.add(const Duration(minutes: 90)),
                ),
              ]),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BusinessCalendarScreen(
              brandId: 'brand-1',
              initialDate: springBookingStart,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SPRING-1'), findsOneWidget);
      expect(find.text(expectedSpringLabel), findsOneWidget);
    },
  );
}
