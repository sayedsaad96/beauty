import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps the Supabase session, including its refresh token, in the Android
/// Keystore-backed store instead of plain SharedPreferences.
final class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage({
    required this.persistSessionKey,
    this._storage = const FlutterSecureStorage(),
  });

  /// Matches the key supabase_flutter uses for its default storage.
  factory SecureSessionStorage.forUrl(String supabaseUrl) =>
      SecureSessionStorage(
        persistSessionKey:
            'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token',
      );

  final String persistSessionKey;
  final FlutterSecureStorage _storage;

  @override
  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final legacy = preferences.getString(persistSessionKey);
    if (legacy == null) return;
    if (!await _storage.containsKey(key: persistSessionKey)) {
      await _storage.write(key: persistSessionKey, value: legacy);
    }
    await preferences.remove(persistSessionKey);
  }

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: persistSessionKey);

  @override
  Future<String?> accessToken() => _storage.read(key: persistSessionKey);

  @override
  Future<void> removePersistedSession() =>
      _storage.delete(key: persistSessionKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: persistSessionKey, value: persistSessionString);
}
