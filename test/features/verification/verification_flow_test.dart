import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/verification/data/verification_repository.dart';
import 'package:beauty/features/verification/domain/verification_sdk.dart';
import 'package:beauty/features/verification/presentation/verification_flow_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeVerificationRepo implements VerificationRepository {
  VerificationCheckState? serverState;

  @override
  Future<Result<String, CommandError>> startSession({
    required String intentId,
  }) async => const Result.success('tok-123');

  @override
  Future<VerificationCheckState?> fetchLatestStatus() async => serverState;
}

const _devEnv = Env(
  flavor: 'dev',
  supabaseUrl: 'https://example.supabase.co',
  supabasePublishableKey: 'sb_publishable_dev',
  functionsUrl: 'https://example.supabase.co/functions/v1',
  linkDomain: 'dev.beauty.test',
);

const _prodEnv = Env(
  flavor: 'prod',
  supabaseUrl: 'https://example.supabase.co',
  supabasePublishableKey: 'sb_publishable_prod',
  functionsUrl: 'https://example.supabase.co/functions/v1',
  linkDomain: 'beauty.test',
);

void main() {
  test('AT-36 FakeVerificationSdk is strictly forbidden in prod builds', () {
    expect(isFakeVerificationAllowed(_devEnv), isTrue);
    expect(isFakeVerificationAllowed(_prodEnv), isFalse);
    expect(() => FakeVerificationSdk(env: _prodEnv), throwsA(anything));
  });

  testWidgets('AT-36 prod env without real SDK shows provider-pending notice', (
    tester,
  ) async {
    final repo = _FakeVerificationRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [verificationRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [Locale('ar')],
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: VerificationFlowScreen(env: _prodEnv),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بدء جلسة التوثيق'));
    await tester.pumpAndSettle();

    expect(
      find.text('مزوّد التحقق الحي قيد الاعتماد النهائي لهذا الإصدار (OD-02).'),
      findsOneWidget,
    );
  });

  testWidgets(
    'AT-37 dev flow reads server PASSED with honest photo-only caveat',
    (tester) async {
      final repo = _FakeVerificationRepo()
        ..serverState = const VerificationCheckState(result: 'PASSED');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [verificationRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: VerificationFlowScreen(env: _devEnv),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تم توثيق الصورة بنجاح'), findsOneWidget);
      expect(
        find.text(
          'تم توثيق الصورة فقط — لا يمثل ذلك تحققاً من العمر أو الهوية القانونية.',
        ),
        findsOneWidget,
      );
    },
  );
}
