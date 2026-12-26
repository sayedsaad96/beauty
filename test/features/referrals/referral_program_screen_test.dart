import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/referrals/data/referral_repository.dart';
import 'package:beauty/features/referrals/domain/referral_models.dart';
import 'package:beauty/features/referrals/presentation/referral_program_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required ReferralProgramState state}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'verified_referral_program': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'verified_referral_program': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [
      featureFlagsProvider.overrideWith((ref) => cache),
      referralProgramProvider.overrideWithValue(state),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const ReferralProgramScreen(),
    ),
  );
}

void main() {
  testWidgets(
    'AT-56 AT-61 shows disabled state when verified_referral_program is OFF',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: false,
          state: const ReferralProgramState(
            referralCode: 'BEAUTY-123',
            usedCount: 0,
            maxRewards: 5,
            termsAccepted: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('برنامج الإحالات غير مفعّل حاليًا.'), findsOneWidget);
      expect(find.text('BEAUTY-123'), findsNothing);
    },
  );

  testWidgets(
    'AT-56 AT-61 requires explicit terms acceptance and shows anti-fraud limits',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: true,
          state: const ReferralProgramState(
            referralCode: 'BEAUTY-123',
            usedCount: 2,
            maxRewards: 5,
            termsAccepted: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('2/5'), findsOneWidget);
      expect(find.textContaining('الإحالة الذاتية'), findsOneWidget);

      final buttonBefore = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'نسخ كود الإحالة'),
      );
      expect(buttonBefore.onPressed, isNull);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();

      final buttonAfter = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'نسخ كود الإحالة'),
      );
      expect(buttonAfter.onPressed, isNotNull);
    },
  );

  testWidgets(
    'AT-56 claims referral via repository and shows anti-fraud error messages',
    (tester) async {
      final repo = _FakeReferralRepo(const Result.success('PENDING'));
      final cache =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'verified_referral_program': true},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'verified_referral_program': true},
              config: {},
            );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cache),
            referralRepositoryProvider.overrideWithValue(repo),
            referralDeviceFingerprintProvider.overrideWithValue(
              () async => 'fp-device-1',
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ReferralProgramScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'BEAUTY99');
      await tester.pumpAndSettle();
      await tester.tap(find.text('تطبيق كود الإحالة'));
      await tester.pumpAndSettle();

      expect(repo.lastCode, 'BEAUTY99');
      expect(repo.lastFingerprint, 'fp-device-1');
      expect(
        find.text('تم تسجيل كود الإحالة بنجاح (PENDING).'),
        findsOneWidget,
      );

      await tester.pumpAndSettle(const Duration(seconds: 4));

      repo.nextResult = const Result.failure(
        CommandError(
          code: 'SELF_REFERRAL_REJECTED',
          messageKey: 'SELF_REFERRAL_REJECTED',
          retryable: false,
        ),
      );
      await tester.enterText(find.byType(TextField), 'SELF001');
      await tester.pumpAndSettle();
      await tester.tap(find.text('تطبيق كود الإحالة'));
      await tester.pumpAndSettle();
      expect(
        find.text('لا يمكن استخدام كود الإحالة الخاص بكِ.'),
        findsOneWidget,
      );
    },
  );
}

class _FakeReferralRepo implements ReferralRepository {
  _FakeReferralRepo(this.nextResult);
  Result<String, CommandError> nextResult;
  String? lastCode;
  String? lastFingerprint;

  @override
  Future<ReferralProgramState> fetchProgramState() async =>
      const ReferralProgramState(
        referralCode: '',
        usedCount: 0,
        maxRewards: 5,
        termsAccepted: false,
      );

  @override
  Future<Result<String, CommandError>> claimReferral({
    required String code,
    required String deviceFingerprint,
    required String intentId,
  }) async {
    lastCode = code;
    lastFingerprint = deviceFingerprint;
    return nextResult;
  }
}
