import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/presentation/phone_change_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Hosted test-target phone-change integration check for M8-08 (ADR-29).
///
/// Provide isolated test credentials at runtime with `--dart-define`:
/// - `TEST_OTP_PHONE`, `TEST_OTP_CODE` (initial test account)
/// - `TEST_NEW_OTP_PHONE`, `TEST_NEW_OTP_CODE` (destination test number)
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const initialPhone = String.fromEnvironment('TEST_OTP_PHONE');
  const initialCode = String.fromEnvironment('TEST_OTP_CODE');
  const newPhone = String.fromEnvironment('TEST_NEW_OTP_PHONE');
  const newCode = String.fromEnvironment('TEST_NEW_OTP_CODE');

  testWidgets(
    'AT-42 phone change verifies current and destination phone ownership',
    (tester) async {
      await initializeTimeFormatting();
      final env = Env.fromEnvironment(expectedFlavor: 'dev');
      await Supabase.initialize(
        url: env.supabaseUrl,
        publishableKey: env.supabasePublishableKey,
      );
      await Supabase.instance.client.auth.signInWithOtp(phone: initialPhone);
      await Supabase.instance.client.auth.verifyOTP(
        phone: initialPhone,
        token: initialCode,
        type: OtpType.sms,
      );

      var changed = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [envProvider.overrideWithValue(env)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PhoneChangeScreen(onChanged: () => changed = true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('إرسال رمز التحقق للرقم الجديد'), findsNothing);
      await tester.tap(find.text('إرسال رمز التحقق للرقم الحالي'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), initialCode);
      await tester.tap(find.text('تأكيد الرقم الحالي'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), newPhone);
      await tester.tap(find.text('إرسال رمز التحقق للرقم الجديد'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), newCode);
      await tester.tap(find.text('تأكيد تغيير الرقم'));
      await tester.pumpAndSettle();

      expect(changed, isTrue);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      await container.read(supabaseClientProvider).auth.signOut();
    },
    skip:
        initialPhone.isEmpty ||
        initialCode.isEmpty ||
        newPhone.isEmpty ||
        newCode.isEmpty,
  );
}
