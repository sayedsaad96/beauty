import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/preferences/data/preferences_repository.dart';
import 'package:beauty/features/account/preferences/presentation/preferences_screen.dart';
import 'package:beauty/features/account/presentation/account_hub_screen.dart';
import 'package:beauty/features/calendar/data/calendar_repository.dart';
import 'package:beauty/features/calendar/domain/calendar_models.dart';
import 'package:beauty/features/calendar/presentation/business_calendar_screen.dart';
import 'package:beauty/features/notifications/data/notifications_repository.dart';
import 'package:beauty/features/notifications/domain/notification_models.dart';
import 'package:beauty/features/notifications/presentation/notifications_inbox_screen.dart';
import 'package:beauty/features/onboarding/presentation/welcome_screen.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/features/role_switch/presentation/capabilities_provider.dart';
import 'package:beauty/features/safety/presentation/safety_center_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakePreferencesRepo implements PreferencesRepository {
  @override
  Future<EngagementPreferencesData> fetchPreferences({
    String locale = 'ar',
  }) async => const EngagementPreferencesData(version: 1);

  @override
  Future<Result<int, CommandError>> updatePreferences({
    required EngagementPreferencesData data,
    required String intentId,
  }) async => const Result.success(2);
}

class _FakeNotificationsRepo implements NotificationsRepository {
  @override
  Future<NotificationItem?> fetchNotificationById(
    String notificationId,
  ) async => null;

  @override
  Future<List<NotificationItem>> fetchNotifications({String? category}) async =>
      [
        NotificationItem(
          id: 'n-1',
          category: 'BOOKING_TRANSACTIONAL',
          templateKey: 'booking_confirmed',
          targetType: 'booking',
          targetId: 'b-1',
          createdAt: DateTime.utc(2026, 12, 24, 10),
        ),
      ];

  @override
  Stream<List<NotificationItem>> watchNotifications() => Stream.value(const []);

  @override
  Future<void> markRead(String notificationId) async {}

  @override
  Future<void> markAllRead() async {}

  @override
  Future<Result<String, CommandError>> registerPushDevice({
    required String token,
    required String platform,
    String? appVersion,
    required String intentId,
  }) async => const Result.success('dev-1');

  @override
  Future<Result<String, CommandError>> unregisterPushDevice({
    required String deviceId,
    required String intentId,
  }) async => const Result.success('dev-1');
}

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
        startAtUtc: DateTime.utc(2026, 12, 24, 10),
        endAtUtc: DateTime.utc(2026, 12, 24, 11),
      ),
    ],
  );
}

Widget _wrapScreen(Widget child, {double textScale = 1.0}) {
  return ProviderScope(
    overrides: [
      userCapabilitiesProvider.overrideWith(
        (ref) async => UserCapabilities.guest,
      ),
      preferencesRepositoryProvider.overrideWithValue(_FakePreferencesRepo()),
      notificationsRepositoryProvider.overrideWithValue(
        _FakeNotificationsRepo(),
      ),
      businessCalendarRepositoryProvider.overrideWithValue(_FakeCalendarRepo()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: widget!,
      ),
      home: child,
    ),
  );
}

Future<void> _auditGuidelines(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(_wrapScreen(screen));
  await tester.pumpAndSettle();

  final handle = tester.ensureSemantics();
  try {
    expect(
      Directionality.of(tester.element(find.byType(Scaffold).first)),
      TextDirection.rtl,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  } finally {
    handle.dispose();
  }

  // Re-render at 200% text scale and confirm zero layout exceptions / overflows.
  await tester.pumpWidget(_wrapScreen(screen, textScale: 2.0));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(initializeTimeFormatting);

  testWidgets(
    'M10-05 WelcomeScreen passes RTL, tap-target, label, and 200% scale',
    (tester) => _auditGuidelines(
      tester,
      WelcomeScreen(onBrowseAsGuest: () {}, onSignIn: () {}),
    ),
  );

  testWidgets(
    'M10-05 AccountHubScreen passes RTL, tap-target, label, and 200% scale',
    (tester) => _auditGuidelines(
      tester,
      AccountHubScreen(
        onSignIn: () {},
        onExperienceSelected: (_) {},
        onAddBrand: () {},
        onAddModel: () {},
      ),
    ),
  );

  testWidgets(
    'M10-05 SafetyCenterScreen passes RTL, tap-target, label, and 200% scale',
    (tester) => _auditGuidelines(
      tester,
      SafetyCenterScreen(
        onOpenBlocks: () {},
        onOpenReports: () {},
        onOpenAppeals: () {},
      ),
    ),
  );

  testWidgets(
    'M10-05 PreferencesScreen passes RTL, tap-target, label, and 200% scale',
    (tester) => _auditGuidelines(tester, const PreferencesScreen()),
  );

  testWidgets(
    'M10-05 NotificationsInboxScreen passes RTL, tap-target, label, and 200% scale',
    (tester) => _auditGuidelines(tester, const NotificationsInboxScreen()),
  );

  testWidgets(
    'M10-05 BusinessCalendarScreen passes RTL, tap-target, label, and 200% scale',
    (tester) => _auditGuidelines(
      tester,
      BusinessCalendarScreen(
        brandId: 'brand-1',
        initialDate: DateTime.utc(2026, 12, 24),
      ),
    ),
  );
}
