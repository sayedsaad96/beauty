import 'package:beauty/core/supabase/secure_session_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'sb-abcdefghijklmnop-auth-token';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('derives the supabase_flutter session key from the project URL', () {
    final storage = SecureSessionStorage.forUrl(
      'https://abcdefghijklmnop.supabase.co',
    );
    expect(storage.persistSessionKey, _key);
  });

  test(
    'moves a legacy SharedPreferences session into secure storage',
    () async {
      SharedPreferences.setMockInitialValues({_key: 'legacy-session'});
      FlutterSecureStorage.setMockInitialValues({});
      final storage = SecureSessionStorage(persistSessionKey: _key);

      await storage.initialize();

      expect(await storage.accessToken(), 'legacy-session');
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.containsKey(_key), isFalse);
    },
  );

  test('keeps a newer secure session over a legacy one', () async {
    SharedPreferences.setMockInitialValues({_key: 'legacy-session'});
    FlutterSecureStorage.setMockInitialValues({_key: 'secure-session'});
    final storage = SecureSessionStorage(persistSessionKey: _key);

    await storage.initialize();

    expect(await storage.accessToken(), 'secure-session');
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey(_key), isFalse);
  });

  test('persists and removes the session only in secure storage', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final storage = SecureSessionStorage(persistSessionKey: _key);
    await storage.initialize();

    await storage.persistSession('session');
    expect(await storage.hasAccessToken(), isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getKeys(), isEmpty);

    await storage.removePersistedSession();
    expect(await storage.hasAccessToken(), isFalse);
  });
}
