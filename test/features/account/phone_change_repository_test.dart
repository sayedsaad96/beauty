import 'dart:convert';

import 'package:beauty/features/account/data/account_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Mock implements GoTrueClient {}

class _Supabase extends Mock implements SupabaseClient {}

void main() {
  setUpAll(() => registerFallbackValue(UserAttributes()));

  test(
    'AT-42 only a same-account current-number OTP unlocks phone change',
    () async {
      final mainAuth = _Auth();
      final isolatedAuth = _Auth();
      final mainClient = _Supabase();
      final isolatedClient = _Supabase();
      const current = '+201001234567';
      const destination = '+201101234567';
      const oldCode = '111111';
      const newCode = '222222';
      final userJson = <String, dynamic>{
        'id': 'actor',
        'phone': current,
        'created_at': '',
      };
      final user = User.fromJson(userJson)!;
      final claims = base64Url.encode(utf8.encode('{"session_id":"primary"}'));
      final accessToken = 'test.$claims.test';
      final currentSession = Session(
        accessToken: accessToken,
        tokenType: 'bearer',
        user: user,
      );
      when(() => mainClient.auth).thenReturn(mainAuth);
      when(() => isolatedClient.auth).thenReturn(isolatedAuth);
      when(() => isolatedClient.dispose()).thenAnswer((_) async {});
      when(() => mainAuth.onAuthStateChange)
          .thenAnswer((_) => const Stream.empty());
      when(() => mainAuth.currentSession).thenReturn(currentSession);
      when(() => mainAuth.getUser(accessToken))
          .thenAnswer((_) async => UserResponse.fromJson(userJson));
      when(
        () =>
            isolatedAuth.signInWithOtp(phone: current, shouldCreateUser: false),
      ).thenAnswer((_) async {});
      when(() => isolatedAuth.currentUser).thenReturn(user);
      when(
        () => isolatedAuth.verifyOTP(
          phone: current,
          token: oldCode,
          type: OtpType.sms,
        ),
      ).thenAnswer((_) async => AuthResponse(session: currentSession));
      when(() => isolatedAuth.updateUser(any()))
          .thenAnswer((_) async => UserResponse.fromJson(userJson));
      when(
        () => isolatedAuth.verifyOTP(
          phone: destination,
          token: newCode,
          type: OtpType.phoneChange,
        ),
      ).thenAnswer(
        (_) async => AuthResponse(
          user: User.fromJson({...userJson, 'phone': destination.substring(1)}),
        ),
      );
      final repository = SupabaseAccountRepository(
        mainClient,
        () => throw StateError('unexpected command'),
        isolatedClient,
      );
      addTearDown(repository.dispose);

      expect(
        (await repository.initiatePhoneChange(destination)).isSuccess,
        isFalse,
      );
      expect((await repository.sendPhoneChangeReauth()).isSuccess, isTrue);
      expect(
        (await repository.initiatePhoneChange(destination)).isSuccess,
        isFalse,
      );
      expect(
        (await repository.verifyPhoneChangeReauth(oldCode)).isSuccess,
        isTrue,
      );
      expect(
        (await repository.initiatePhoneChange(destination)).isSuccess,
        isTrue,
      );
      expect(
        (await repository.verifyPhoneChange(
          newPhoneE164: destination,
          code: newCode,
        )).isSuccess,
        isTrue,
      );
      expect(
        (await repository.initiatePhoneChange(destination)).isSuccess,
        isFalse,
      );
      final call = verify(() => isolatedAuth.updateUser(captureAny()));
      call.called(1);
      expect((call.captured.single as UserAttributes).phone, destination);
    },
  );
}
