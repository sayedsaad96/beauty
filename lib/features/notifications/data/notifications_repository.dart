import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/notifications/domain/notification_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class NotificationsRepository {
  Future<List<NotificationItem>> fetchNotifications({String? category});

  Future<NotificationItem?> fetchNotificationById(
    String notificationId,
  ) async => null;

  Stream<List<NotificationItem>> watchNotifications();

  Future<void> markRead(String notificationId);

  Future<void> markAllRead();

  Future<Result<String, CommandError>> registerPushDevice({
    required String token,
    required String platform,
    String? appVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> unregisterPushDevice({
    required String deviceId,
    required String intentId,
  });
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) =>
      SupabaseNotificationsRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseNotificationsRepository implements NotificationsRepository {
  SupabaseNotificationsRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<List<NotificationItem>> fetchNotifications({String? category}) async {
    var query = _client.from('notifications').select('*');
    if (category != null && category.isNotEmpty) {
      query = query.eq('category', category);
    }
    final rows = await query.order('created_at', ascending: false).limit(100);
    return rows
        .map((r) => NotificationItem.fromJson(r))
        .toList(growable: false);
  }

  @override
  Future<NotificationItem?> fetchNotificationById(String notificationId) async {
    final row = await _client
        .from('notifications')
        .select('*')
        .eq('id', notificationId)
        .maybeSingle();
    if (row == null) return null;
    return NotificationItem.fromJson(row);
  }

  @override
  Stream<List<NotificationItem>> watchNotifications() => _client
      .from('notifications')
      .stream(primaryKey: const ['id'])
      .order('created_at', ascending: false)
      .map(
        (rows) => rows
            .map((r) => NotificationItem.fromJson(r))
            .toList(growable: false),
      );

  @override
  Future<void> markRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', notificationId);
  }

  @override
  Future<void> markAllRead() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', userId)
        .isFilter('read_at', null);
  }

  @override
  Future<Result<String, CommandError>> registerPushDevice({
    required String token,
    required String platform,
    String? appVersion,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'account.registerPushDevice',
      {'token': token, 'platform': platform, 'app_version': ?appVersion},
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> unregisterPushDevice({
    required String deviceId,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'account.unregisterPushDevice',
      {'device_id': deviceId},
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
