import 'dart:async';
import 'dart:convert';

import 'package:beauty/features/notifications/data/notifications_repository.dart';
import 'package:beauty/features/notifications/data/push_messaging_bridge.dart';
import 'package:beauty/features/notifications/domain/notification_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

const pushDeviceStorageKey = 'beauty_push_device_registration_v1';

abstract interface class PushDeviceStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

final class _FlutterSecurePushDeviceStore implements PushDeviceStore {
  const _FlutterSecurePushDeviceStore(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

final pushTokenManagerProvider = Provider<PushTokenManager>((ref) {
  final manager = PushTokenManager(
    ref.watch(notificationsRepositoryProvider),
    bridge: ref.watch(pushMessagingBridgeProvider),
  );
  ref.onDispose(() {
    unawaited(manager.dispose());
  });
  return manager;
});

class PushTokenManager {
  PushTokenManager(this._repo, {PushDeviceStore? store, this._bridge})
    : _store =
          store ?? const _FlutterSecurePushDeviceStore(FlutterSecureStorage());

  final NotificationsRepository _repo;
  final PushDeviceStore _store;
  final PushMessagingBridge? _bridge;
  final _uuid = const Uuid();

  String? _registeredDeviceId;
  String? _registeredUserId;
  String? _registeredToken;
  String? _pendingUnregisterDeviceId;
  bool _hydrated = false;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<PushNotificationPayload>? _openedSub;

  String? get registeredDeviceId => _registeredDeviceId;
  String? get registeredUserId => _registeredUserId;
  String? get pendingUnregisterDeviceId => _pendingUnregisterDeviceId;

  Future<void> hydrate() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final raw = await _store.read(pushDeviceStorageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _registeredDeviceId = decoded['device_id'] as String?;
      _registeredUserId = decoded['user_id'] as String?;
      _registeredToken = decoded['token'] as String?;
      _pendingUnregisterDeviceId =
          decoded['pending_unregister_device_id'] as String?;
    } catch (_) {
      // Ignore unavailable keystore or malformed entries.
    }
  }

  Future<void> _persistRegistration() async {
    try {
      final id = _registeredDeviceId;
      final pendingId = _pendingUnregisterDeviceId;
      if ((id == null || id.isEmpty) &&
          (pendingId == null || pendingId.isEmpty)) {
        await _store.delete(pushDeviceStorageKey);
        return;
      }
      await _store.write(
        pushDeviceStorageKey,
        jsonEncode({
          'device_id': id,
          'user_id': _registeredUserId,
          'token': _registeredToken,
          'pending_unregister_device_id': pendingId,
        }),
      );
    } catch (_) {
      // Best-effort persistence when platform keystore is unavailable.
    }
  }

  Future<String?> registerToken({
    required String token,
    String? userId,
    String platform = 'android',
    String? appVersion,
  }) async {
    final res = await _repo.registerPushDevice(
      token: token,
      platform: platform,
      appVersion: appVersion,
      intentId: _uuid.v4(),
    );
    if (res.isSuccess) {
      _hydrated = true;
      _registeredDeviceId = res.value;
      _registeredUserId = userId;
      _registeredToken = token;
      await _persistRegistration();
      return res.value;
    }
    return null;
  }

  Future<bool> _tryUnregisterDevice(String deviceId) async {
    try {
      final res = await _repo.unregisterPushDevice(
        deviceId: deviceId,
        intentId: _uuid.v4(),
      );
      if (res.isSuccess || res.error?.code == 'NOT_FOUND') {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _flushPendingUnregister() async {
    final pendingId = _pendingUnregisterDeviceId;
    if (pendingId == null || pendingId.isEmpty) return;
    if (await _tryUnregisterDevice(pendingId)) {
      _pendingUnregisterDeviceId = null;
      await _persistRegistration();
    }
  }

  Future<void> unregisterCurrentDevice() async {
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    await hydrate();
    final id = _registeredDeviceId ?? _pendingUnregisterDeviceId;
    _registeredDeviceId = null;
    _registeredUserId = null;
    _registeredToken = null;
    if (id == null || id.isEmpty) {
      _pendingUnregisterDeviceId = null;
      await _persistRegistration();
      return;
    }
    final ok = await _tryUnregisterDevice(id);
    _pendingUnregisterDeviceId = ok ? null : id;
    await _persistRegistration();
  }

  Future<void> syncForSignedInUser({
    required String userId,
    bool requestPermission = false,
    String? appVersion,
  }) async {
    final bridge = _bridge;
    if (bridge == null) return;
    await hydrate();
    await _flushPendingUnregister();
    if (_registeredUserId != null && _registeredUserId != userId) {
      await unregisterCurrentDevice();
    }
    if (requestPermission) {
      final granted = await bridge.requestPermission();
      if (!granted) return;
    }
    final token = await bridge.getToken();
    if (token != null &&
        token.isNotEmpty &&
        (token != _registeredToken ||
            _registeredUserId != userId ||
            _registeredDeviceId == null)) {
      await registerToken(token: token, userId: userId, appVersion: appVersion);
    }
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = bridge.onTokenRefresh.listen((newToken) {
      if (newToken.isEmpty) return;
      unawaited(
        registerToken(
          token: newToken,
          userId: userId,
          appVersion: appVersion,
        ).catchError((Object _) => null),
      );
    });
  }

  Future<void> attachNotificationOpenHandler({
    required String? Function() currentUserId,
    required void Function(String location) onNavigate,
  }) async {
    final bridge = _bridge;
    if (bridge == null) return;

    Future<void> handlePayload(PushNotificationPayload payload) async {
      final activeUser = currentUserId();
      if (activeUser == null || activeUser.isEmpty) return;
      if (payload.recipientUserId != null &&
          payload.recipientUserId != activeUser) {
        return;
      }
      final hasDirectTarget =
          (payload.route != null &&
              payload.route!.startsWith('/') &&
              !payload.route!.startsWith('//')) ||
          (payload.targetType != null &&
              payload.targetType!.isNotEmpty &&
              payload.targetId != null &&
              payload.targetId!.isNotEmpty);
      if (!hasDirectTarget &&
          payload.notificationId != null &&
          payload.notificationId!.isNotEmpty) {
        String resolved = '/notifications';
        try {
          final item = await _repo.fetchNotificationById(
            payload.notificationId!,
          );
          if (currentUserId() != activeUser) return;
          if (item != null) {
            resolved = resolveNotificationRoute(item) ?? '/notifications';
          }
        } catch (_) {
          if (currentUserId() != activeUser) return;
        }
        onNavigate(resolved);
        return;
      }
      final route = payload.resolveRoute();
      if (route != null) onNavigate(route);
    }

    try {
      final initial = await bridge.getInitialMessage();
      if (initial != null) await handlePayload(initial);
    } catch (_) {
      // Ignore unavailable initial notification channel.
    }
    await _openedSub?.cancel();
    _openedSub = bridge.onMessageOpenedApp.listen((payload) {
      unawaited(handlePayload(payload));
    });
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    await _openedSub?.cancel();
    _openedSub = null;
  }
}
