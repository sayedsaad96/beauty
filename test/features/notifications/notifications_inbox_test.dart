import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/notifications/data/notifications_repository.dart';
import 'package:beauty/features/notifications/data/push_token_manager.dart';
import 'package:beauty/features/notifications/domain/notification_models.dart';
import 'package:beauty/features/notifications/presentation/notifications_inbox_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeNotificationsRepo implements NotificationsRepository {
  String? unregisteredDeviceId;
  String? markedReadId;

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
  Stream<List<NotificationItem>> watchNotifications() => const Stream.empty();

  @override
  Future<void> markRead(String notificationId) async {
    markedReadId = notificationId;
  }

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
  }) async {
    unregisteredDeviceId = deviceId;
    return const Result.success('UNREGISTERED');
  }
}

void main() {
  test(
    'AT-40 PushTokenManager registers and unregisters device on sign-out',
    () async {
      final repo = _FakeNotificationsRepo();
      final mgr = PushTokenManager(repo);
      final id = await mgr.registerToken(token: 'fcm-tok');
      expect(id, 'dev-1');
      await mgr.unregisterCurrentDevice();
      expect(repo.unregisteredDeviceId, 'dev-1');
      expect(mgr.registeredDeviceId, isNull);
    },
  );

  testWidgets('AT-40 notifications inbox marks read and routes target tap', (
    tester,
  ) async {
    final repo = _FakeNotificationsRepo();
    String? openedRoute;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [notificationsRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [Locale('ar')],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: NotificationsInboxScreen(
              onOpenRoute: (r) => openedRoute = r,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تم تأكيد الحجز'), findsOneWidget);
    await tester.tap(find.text('تم تأكيد الحجز'));
    await tester.pumpAndSettle();
    expect(repo.markedReadId, 'n-1');
    expect(openedRoute, '/bookings/b-1');
  });
}
