import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/auth/presentation/phone_auth_screen.dart';
import 'package:beauty/features/onboarding/presentation/welcome_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Hosted test-target integration check for M1-10 (ADR-29).
///
/// Provide isolated test credentials at runtime with `--dart-define`:
/// - `TEST_OTP_PHONE` (synthetic Egyptian test number registered in Supabase Auth)
/// - `TEST_OTP_CODE` (fixed 6-digit code configured for that synthetic number)
/// Never commit test phone numbers or secrets in source files.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const testPhone = String.fromEnvironment('TEST_OTP_PHONE');
  const testCode = String.fromEnvironment('TEST_OTP_CODE');

  testWidgets('AT-01 guest browse precondition works without sign-in', (
    tester,
  ) async {
    await initializeTimeFormatting();
    var reachedHome = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WelcomeScreen(
          onBrowseAsGuest: () => reachedHome = true,
          onSignIn: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('استكشفي الخدمات كضيفة بدون تسجيل'));
    expect(reachedHome, isTrue);
  });

  testWidgets(
    'AT-42 hosted test OTP sign-in establishes an authenticated session',
    (tester) async {
      await initializeTimeFormatting();
      final env = Env.fromEnvironment(expectedFlavor: 'dev');
      await Supabase.initialize(
        url: env.supabaseUrl,
        publishableKey: env.supabasePublishableKey,
      );

      var signedIn = false;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PhoneAuthScreen(
              onExistingUserSignedIn: (_) => signedIn = true,
              onNeedsOnboarding: (_, _) => signedIn = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), testPhone);
      await tester.tap(find.text('إرسال رمز التحقق'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), testCode);
      await tester.tap(find.text('تأكيد الرمز والمتابعة'));
      await tester.pumpAndSettle();

      expect(signedIn, isTrue);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      expect(
        container.read(supabaseClientProvider).auth.currentSession,
        isNotNull,
      );
      await container.read(supabaseClientProvider).auth.signOut();
    },
    skip: testPhone.isEmpty || testCode.isEmpty,
  );
}
