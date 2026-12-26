import 'dart:async';

import 'package:beauty/features/notifications/domain/notification_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PushNotificationPayload {
  const PushNotificationPayload({
    this.notificationId,
    this.targetType,
    this.targetId,
    this.recipientUserId,
    this.route,
  });

  final String? notificationId;
  final String? targetType;
  final String? targetId;
  final String? recipientUserId;
  final String? route;

  factory PushNotificationPayload.fromMap(Map<dynamic, dynamic> map) =>
      PushNotificationPayload(
        notificationId: map['notification_id'] as String?,
        targetType: map['target_type'] as String?,
        targetId: map['target_id'] as String?,
        recipientUserId: map['recipient_user_id'] as String?,
        route: map['route'] as String?,
      );

  String? resolveRoute() {
    final direct = route;
    if (direct != null && direct.startsWith('/') && !direct.startsWith('//')) {
      return direct;
    }
    final type = targetType;
    final id = targetId;
    if (type != null && type.isNotEmpty && id != null && id.isNotEmpty) {
      return resolveNotificationTargetRoute(targetType: type, targetId: id);
    }
    if (notificationId != null && notificationId!.isNotEmpty) {
      return '/notifications';
    }
    return null;
  }
}

abstract interface class PushMessagingBridge {
  Future<bool> requestPermission();
  Future<String?> getToken();
  Stream<String> get onTokenRefresh;
  Future<PushNotificationPayload?> getInitialMessage();
  Stream<PushNotificationPayload> get onMessageOpenedApp;
}

/// Platform-channel bridge prepared for FCM integration once Firebase project
/// config and production applicationId (OD-06) are finalized. Gracefully no-ops
/// when the native push plugin is not yet registered.
final class MethodChannelPushMessagingBridge implements PushMessagingBridge {
  MethodChannelPushMessagingBridge({
    MethodChannel? methodChannel,
    EventChannel? tokenRefreshChannel,
    EventChannel? messageOpenedChannel,
  }) : _methodChannel = methodChannel ?? const MethodChannel('beauty/push'),
       _tokenRefreshChannel =
           tokenRefreshChannel ?? const EventChannel('beauty/push/token'),
       _messageOpenedChannel =
           messageOpenedChannel ?? const EventChannel('beauty/push/opened');

  final MethodChannel _methodChannel;
  final EventChannel _tokenRefreshChannel;
  final EventChannel _messageOpenedChannel;

  @override
  Future<bool> requestPermission() async {
    try {
      return await _methodChannel.invokeMethod<bool>('requestPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String?> getToken() async {
    try {
      return await _methodChannel.invokeMethod<String>('getToken');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Stream<String> get onTokenRefresh => _safeStream(
    () => _tokenRefreshChannel
        .receiveBroadcastStream()
        .where((event) => event is String && event.isNotEmpty)
        .cast<String>(),
  );

  @override
  Future<PushNotificationPayload?> getInitialMessage() async {
    try {
      final raw = await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getInitialMessage',
      );
      if (raw == null) return null;
      return PushNotificationPayload.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Stream<PushNotificationPayload> get onMessageOpenedApp => _safeStream(
    () => _messageOpenedChannel
        .receiveBroadcastStream()
        .where((event) => event is Map<dynamic, dynamic>)
        .map(
          (event) =>
              PushNotificationPayload.fromMap(event as Map<dynamic, dynamic>),
        ),
  );

  Stream<T> _safeStream<T>(Stream<T> Function() create) {
    try {
      return create().handleError((Object _) {});
    } on MissingPluginException {
      return const Stream.empty();
    } on PlatformException {
      return const Stream.empty();
    }
  }
}

final pushMessagingBridgeProvider = Provider<PushMessagingBridge>(
  (ref) => MethodChannelPushMessagingBridge(),
);
