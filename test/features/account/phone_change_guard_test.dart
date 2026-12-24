import 'package:beauty/features/account/data/phone_change_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'requires matching reauthentication and binds pending change to session',
    () async {
      var session = 'user-a:session-1';
      var now = DateTime.utc(2026);
      var sent = 0;
      final guard = PhoneChangeGuard(
        currentSession: () => session,
        now: () => now,
      );
      expect(guard.beginChange('new'), isFalse);
      final flow = guard.startReauthentication();
      expect(flow, isNotNull);
      expect(guard.finishReauthentication(flow!, matchesUser: false), isFalse);
      expect(guard.beginChange('new'), isFalse);
      final retry = guard.startReauthentication()!;
      expect(guard.finishReauthentication(retry, matchesUser: true), isTrue);
      expect(guard.beginChange('new'), isTrue);
      sent++;
      expect(guard.canVerify('other'), isFalse);
      session = 'user-b:session-2';
      expect(guard.canVerify('new'), isFalse);
      session = 'user-a:session-1';
      expect(guard.canVerify('new'), isFalse);
      expect(sent, 1);
      final stale = guard.startReauthentication()!;
      now = now.add(const Duration(minutes: 11));
      expect(guard.finishReauthentication(stale, matchesUser: true), isFalse);
    },
  );
}
