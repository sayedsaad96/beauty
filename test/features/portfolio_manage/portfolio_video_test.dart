import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/portfolio_manage/video/data/portfolio_video_repository.dart';
import 'package:beauty/features/portfolio_manage/video/domain/portfolio_video_rules.dart';
import 'package:beauty/features/portfolio_manage/video/presentation/portfolio_video_card.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, VoidCallback? onPlay}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'PORTFOLIO_VIDEO': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'PORTFOLIO_VIDEO': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [featureFlagsProvider.overrideWith((ref) => cache)],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: PortfolioVideoCard(
          title: 'عرض إطلالة عروس',
          durationSeconds: 18,
          onPlay: onPlay,
        ),
      ),
    ),
  );
}

void main() {
  test(
    'AT-07 validates flag OFF rejection, duration, size, and poster rules',
    () {
      expect(
        validatePortfolioVideo(
          flagEnabled: false,
          durationSeconds: 15,
          sizeBytes: 1024,
          hasPosterFrame: true,
        ).allowed,
        isFalse,
      );
      expect(
        validatePortfolioVideo(
          flagEnabled: true,
          durationSeconds: 45,
          sizeBytes: 1024,
          hasPosterFrame: true,
        ).allowed,
        isFalse,
      );
      expect(
        validatePortfolioVideo(
          flagEnabled: true,
          durationSeconds: 20,
          sizeBytes: 30 * 1024 * 1024,
          hasPosterFrame: true,
        ).allowed,
        isFalse,
      );
      expect(
        validatePortfolioVideo(
          flagEnabled: true,
          durationSeconds: 20,
          sizeBytes: 5 * 1024 * 1024,
          hasPosterFrame: false,
        ).allowed,
        isFalse,
      );
      expect(
        validatePortfolioVideo(
          flagEnabled: true,
          durationSeconds: 20,
          sizeBytes: 5 * 1024 * 1024,
          hasPosterFrame: true,
        ).allowed,
        isTrue,
      );
    },
  );

  testWidgets(
    'AT-07 card shows FR-B14 disabled notice when PORTFOLIO_VIDEO OFF',
    (tester) async {
      await tester.pumpWidget(_wrap(enabled: false));
      await tester.pumpAndSettle();
      expect(find.textContaining('FR-B14'), findsOneWidget);
      expect(find.text('تشغيل الفيديو'), findsNothing);
    },
  );

  testWidgets(
    'AT-07 card disables cellular autoplay and requires tap to play',
    (tester) async {
      var played = false;
      await tester.pumpWidget(
        _wrap(enabled: true, onPlay: () => played = true),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('لا يتم التشغيل التلقائي على بيانات الهاتف.'),
        findsOneWidget,
      );
      expect(played, isFalse);
      await tester.tap(find.text('تشغيل الفيديو'));
      await tester.pumpAndSettle();
      expect(played, isTrue);
    },
  );

  testWidgets(
    'AT-07 validates video via repository and handles FEATURE_DISABLED',
    (tester) async {
      final okRepo = _FakeVideoRepo(const Result.success('VALIDATED'));
      String? validatedState;
      final cache =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'PORTFOLIO_VIDEO': true},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'PORTFOLIO_VIDEO': true},
              config: {},
            );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cache),
            portfolioVideoRepositoryProvider.overrideWithValue(okRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PortfolioVideoCard(
                title: 'فيديو بورتفوليو',
                durationSeconds: 15,
                posterMediaId: '11111111-1111-4111-8111-111111111111',
                sizeBytes: 2 * 1024 * 1024,
                isOnCellular: true,
                onValidated: (s) => validatedState = s,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('أنتِ على بيانات الهاتف'), findsOneWidget);
      await tester.tap(find.text('التحقق من صلاحية الفيديو'));
      await tester.pumpAndSettle();
      expect(okRepo.calls, 1);
      expect(validatedState, 'VALIDATED');
      expect(
        find.text('تم التحقق من الفيديو من الخادم (VALIDATED).'),
        findsOneWidget,
      );

      final failRepo = _FakeVideoRepo(
        const Result.failure(
          CommandError(
            code: 'FEATURE_DISABLED',
            messageKey: 'PORTFOLIO_VIDEO_DISABLED',
            retryable: false,
          ),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cache),
            portfolioVideoRepositoryProvider.overrideWithValue(failRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: PortfolioVideoCard(
                title: 'فيديو بورتفوليو',
                durationSeconds: 15,
                posterMediaId: '11111111-1111-4111-8111-111111111111',
                sizeBytes: 2 * 1024 * 1024,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('التحقق من صلاحية الفيديو'));
      await tester.pumpAndSettle();
      expect(find.textContaining('FR-B14'), findsOneWidget);
    },
  );
}

class _FakeVideoRepo implements PortfolioVideoRepository {
  _FakeVideoRepo(this._result);
  final Result<String, CommandError> _result;
  int calls = 0;

  @override
  Future<Result<String, CommandError>> validateVideo({
    required int durationSeconds,
    required int sizeBytes,
    required String mimeType,
    required String posterMediaId,
    required String intentId,
  }) async {
    calls += 1;
    return _result;
  }
}
