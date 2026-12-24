import 'package:beauty/features/notifications/data/notifications_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

final pushTokenManagerProvider = Provider<PushTokenManager>(
  (ref) => PushTokenManager(ref.watch(notificationsRepositoryProvider)),
);

class PushTokenManager {
  PushTokenManager(this._repo);

  final NotificationsRepository _repo;
  final _uuid = const Uuid();
  String? _registeredDeviceId;

  String? get registeredDeviceId => _registeredDeviceId;

  Future<String?> registerToken({
    required String token,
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
      _registeredDeviceId = res.value;
      return res.value;
    }
    return null;
  }

  Future<void> unregisterCurrentDevice() async {
    final id = _registeredDeviceId;
    if (id == null) return;
    await _repo.unregisterPushDevice(deviceId: id, intentId: _uuid.v4());
    _registeredDeviceId = null;
  }
}
