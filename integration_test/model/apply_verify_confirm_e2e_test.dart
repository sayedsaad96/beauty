import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/verification/data/verification_repository.dart';
import 'package:beauty/features/verification/presentation/verification_flow_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live_e2e_harness.dart';

/// M10-12 Model role E2E suite (AT-24, AT-25, AT-26, AT-27, AT-28, AT-31, AT-36, AT-37).
/// Run live staging flow with `--dart-define=BEAUTY_E2E_LIVE=true` after OD-02 approval.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'AT-36 prod verification screen fails closed without an approved SDK',
    (tester) async {
      await initializeTimeFormatting();
      const prodEnv = Env(
        supabaseUrl: 'https://example.invalid',
        supabasePublishableKey: 'placeholder',
        functionsUrl: 'https://example.invalid/functions',
        flavor: 'prod',
        linkDomain: 'example.invalid',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [verificationSdkProvider(prodEnv).overrideWithValue(null)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const VerificationFlowScreen(env: prodEnv),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VerificationFlowScreen), findsOneWidget);
      expect(find.textContaining('OD-02'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-24 AT-25 AT-26 AT-27 AT-28 AT-31 AT-36 AT-37 model apply -> verify check on staging',
    (tester) async {
      final env = loadLiveE2eEnv();
      final modelPhone = requireE2eDefine('E2E_MODEL_PHONE', kE2eModelPhone);
      final modelOtp = requireE2eDefine('E2E_MODEL_OTP', kE2eModelOtp);
      final muaPhone = requireE2eDefine('E2E_MUA_PHONE', kE2eMuaPhone);
      final muaOtp = requireE2eDefine('E2E_MUA_OTP', kE2eMuaOtp);
      final castingId = requireE2eDefine('E2E_CASTING_ID', kE2eCastingId);

      final model = LiveRoleSession(env);
      final brand = LiveRoleSession(env);
      try {
        await model.signInWithOtp(phone: modelPhone, otp: modelOtp);
        await brand.signInWithOtp(phone: muaPhone, otp: muaOtp);

        final applyRes = await model.sendCommand(
          'collab-command',
          'casting.apply',
          {'casting_id': castingId, 'note': 'E2E synthetic application'},
        );
        expect(applyRes['error'], isNull);
        final applicationId = applyRes['entity_id'] as String;

        final appRows = await brand.client
            .from('v_brand_casting_applications')
            .select('id,casting_id,application_status')
            .eq('casting_id', castingId)
            .eq('id', applicationId)
            .limit(1);
        expect(appRows, hasLength(1));

        // Start verification through the authorized view (never direct table reads).
        final verifyRes = await model.sendCommand(
          'verification-command',
          'verification.start',
          const {},
        );
        if (kE2eVerificationEnabled) {
          expect(verifyRes['error'], isNull);
          final statusRows = await model.client
              .from('v_my_verification_status')
              .select('result,expires_at')
              .order('created_at', ascending: false)
              .limit(1);
          expect(statusRows, isNotEmpty);
        } else {
          final err = verifyRes['error'] as Map<String, dynamic>?;
          expect(err, isNotNull);
          expect([
            'PROVIDER_NOT_CONFIGURED',
            'CONFIRMATION_BLOCKED',
          ], contains(err!['message_key'] ?? err['code']));
        }
      } finally {
        await model.dispose();
        await brand.dispose();
      }
    },
    skip: !kLiveStagingE2e,
  );
}
