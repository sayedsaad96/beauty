import 'dart:async';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/features/notifications/data/notifications_repository.dart';
import 'package:beauty/features/notifications/data/push_messaging_bridge.dart';
import 'package:beauty/features/notifications/data/push_token_manager.dart';
import 'package:beauty/features/notifications/domain/notification_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryPushDeviceStore implements PushDeviceStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _FakeNotificationsRepo implements NotificationsRepository {
  _FakeNotificationsRepo({
    this.notificationById = const {},
    this.failUnregister = false,
  });

  int _seq = 0;
  final Map<String, NotificationItem> notificationById;
  bool failUnregister;
  final List<String> registeredTokens = [];
  final List<String> unregisteredDeviceIds = [];

  @override
  Future<List<NotificationItem>> fetchNotifications({String? category}) async =>
      const [];

  @override
  Future<NotificationItem?> fetchNotificationById(
    String notificationId,
  ) async => notificationById[notificationId];

  @override
  Stream<List<NotificationItem>> watchNotifications() => const Stream.empty();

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
  }) async {
    registeredTokens.add(token);
    return Result.success('dev-${++_seq}');
  }

  @override
  Future<Result<String, CommandError>> unregisterPushDevice({
    required String deviceId,
    required String intentId,
  }) async {
    if (failUnregister) {
      throw StateError('offline');
    }
    unregisteredDeviceIds.add(deviceId);
    return const Result.success('UNREGISTERED');
  }
}

class _FakePushBridge implements PushMessagingBridge {
  _FakePushBridge({this.token = 'fcm-tok-1', this.initialMessage});

  final bool permissionGranted = true;
  final String? token;
  final PushNotificationPayload? initialMessage;
  final StreamController<String> tokenRefreshController =
      StreamController<String>.broadcast();
  final StreamController<PushNotificationPayload> openedController =
      StreamController<PushNotificationPayload>.broadcast();

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<String?> getToken() async => token;

  @override
  Stream<String> get onTokenRefresh => tokenRefreshController.stream;

  @override
  Future<PushNotificationPayload?> getInitialMessage() async => initialMessage;

  @override
  Stream<PushNotificationPayload> get onMessageOpenedApp =>
      openedController.stream;

  Future<void> dispose() async {
    await tokenRefreshController.close();
    await openedController.close();
  }
}

void main() {
  test('AT-40 device registration persists across restart and unregisters persisted device on sign-out', () async {
    final repo = _FakeNotificationsRepo();
    final store = _InMemoryPushDeviceStore();
    final first = PushTokenManager(repo, store: store);
    expect(
      await first.registerToken(token: 'fcm-tok-1', userId: 'u-1'),
      'dev-1',
    );
    await first.dispose();

    // Simulate cold app restart with a fresh PushTokenManager sharing the same store.
    final restarted = PushTokenManager(repo, store: store);
    await restarted.unregisterCurrentDevice();
    expect(repo.unregisteredDeviceIds, ['dev-1']);
    expect(restarted.registeredDeviceId, isNull);
    expect(store.values.containsKey(pushDeviceStorageKey), isFalse);
    await restarted.dispose();
  });

  test('AT-40 syncForSignedInUser handles token refresh and unregisters prior user on account switch', () async {
    final repo = _FakeNotificationsRepo();
    final store = _InMemoryPushDeviceStore();
    final bridgeA = _FakePushBridge(token: 'tok-user-a');
    final mgr = PushTokenManager(repo, store: store, bridge: bridgeA);

    await mgr.syncForSignedInUser(userId: 'u-a', requestPermission: true);
    expect(repo.registeredTokens, ['tok-user-a']);
    expect(mgr.registeredDeviceId, 'dev-1');
    expect(mgr.registeredUserId, 'u-a');

    // Token refresh re-registers automatically.
    bridgeA.tokenRefreshController.add('tok-user-a-refreshed');
    await Future<void>.delayed(Duration.zero);
    expect(repo.registeredTokens, ['tok-user-a', 'tok-user-a-refreshed']);
    expect(mgr.registeredDeviceId, 'dev-2');

    // Account switch to u-b unregisters u-a's persisted device first.
    await mgr.syncForSignedInUser(userId: 'u-b');
    expect(repo.unregisteredDeviceIds, ['dev-2']);
    expect(mgr.registeredUserId, 'u-b');

    await mgr.dispose();
    await bridgeA.dispose();
  });

  test('AT-40 notification opens route booking target only for matching signed-in account', () async {
    final repo = _FakeNotificationsRepo();
    final store = _InMemoryPushDeviceStore();
    final bridge = _FakePushBridge(
      initialMessage: const PushNotificationPayload(
        notificationId: 'n-init',
        targetType: 'booking',
        targetId: 'bk-9',
        recipientUserId: 'u-1',
      ),
    );
    final mgr = PushTokenManager(repo, store: store, bridge: bridge);
    final navigated = <String>[];
    String? activeUser = 'u-1';

    await mgr.attachNotificationOpenHandler(
      currentUserId: () => activeUser,
      onNavigate: navigated.add,
    );
    expect(navigated, ['/bookings/bk-9']);

    // Cross-account payload is ignored.
    bridge.openedController.add(
      const PushNotificationPayload(
        notificationId: 'n-other',
        targetType: 'booking',
        targetId: 'bk-secret',
        recipientUserId: 'u-2',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(navigated, ['/bookings/bk-9']);

    // Signed-out state ignores opens.
    activeUser = null;
    bridge.openedController.add(
      const PushNotificationPayload(
        notificationId: 'n-signed-out',
        targetType: 'booking',
        targetId: 'bk-10',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(navigated, ['/bookings/bk-9']);

    // Matching background open navigates cleanly.
    activeUser = 'u-1';
    bridge.openedController.add(
      const PushNotificationPayload(
        notificationId: 'n-bg',
        targetType: 'booking',
        targetId: 'bk-11',
        recipientUserId: 'u-1',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(navigated, ['/bookings/bk-9', '/bookings/bk-11']);

    await mgr.dispose();
    await bridge.dispose();
  });

  test('notification tap with only notification_id resolves authorized target route and falls back to inbox', () async {
    final repo = _FakeNotificationsRepo(
      notificationById: {
        'n-booking': NotificationItem(
          id: 'n-booking',
          category: 'BOOKING_TRANSACTIONAL',
          templateKey: 'booking_confirmed',
          targetType: 'booking',
          targetId: 'bk-55',
          createdAt: DateTime.utc(2026, 12, 26, 10),
        ),
      },
    );
    final store = _InMemoryPushDeviceStore();
    final bridge = _FakePushBridge(
      initialMessage: const PushNotificationPayload(
        notificationId: 'n-booking',
      ),
    );
    final mgr = PushTokenManager(repo, store: store, bridge: bridge);
    final navigated = <String>[];

    await mgr.attachNotificationOpenHandler(
      currentUserId: () => 'u-1',
      onNavigate: navigated.add,
    );
    expect(navigated, ['/bookings/bk-55']);

    // Unknown or unauthorized notification_id falls back to /notifications.
    bridge.openedController.add(
      const PushNotificationPayload(notificationId: 'n-unauthorized'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(navigated, ['/bookings/bk-55', '/notifications']);

    await mgr.dispose();
    await bridge.dispose();
  });

  test('offline sign-out stops token refresh listener, keeps pending unregister ID, and retries on next sign-in', () async {
    final repo = _FakeNotificationsRepo(failUnregister: true);
    final store = _InMemoryPushDeviceStore();
    final bridge = _FakePushBridge(token: 'tok-u1');
    final mgr = PushTokenManager(repo, store: store, bridge: bridge);

    await mgr.syncForSignedInUser(userId: 'u-1');
    expect(mgr.registeredDeviceId, 'dev-1');

    // Sign out while offline.
    await mgr.unregisterCurrentDevice();
    expect(mgr.registeredDeviceId, isNull);
    expect(mgr.pendingUnregisterDeviceId, 'dev-1');
    expect(repo.unregisteredDeviceIds, isEmpty);

    // Refresh event after sign-out must NOT register.
    bridge.tokenRefreshController.add('tok-after-logout');
    await Future<void>.delayed(Duration.zero);
    expect(repo.registeredTokens, ['tok-u1']);

    // Next sign-in once back online flushes pending unregister first.
    repo.failUnregister = false;
    await mgr.syncForSignedInUser(userId: 'u-2');
    expect(repo.unregisteredDeviceIds, ['dev-1']);
    expect(mgr.pendingUnregisterDeviceId, isNull);
    expect(mgr.registeredUserId, 'u-2');

    await mgr.dispose();
    await bridge.dispose();
  });
}
