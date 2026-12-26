import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/follow/data/follow_digest_repository.dart';
import 'package:beauty/features/follow/domain/follow_models.dart';
import 'package:beauty/features/follow/presentation/follow_button.dart';
import 'package:beauty/features/follow/presentation/weekly_digest_section.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required Widget child}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'follow_and_digest': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'follow_and_digest': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [featureFlagsProvider.overrideWith((ref) => cache)],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets(
    'AT-55 FollowButton and WeeklyDigestSection stay hidden when flag OFF',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: false,
          child: const Column(
            children: [
              FollowButton(brandId: 'brand-1'),
              WeeklyDigestSection(),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('متابعة'), findsNothing);
      expect(find.text('الملخص الأسبوعي للمتابَعات'), findsNothing);
    },
  );

  testWidgets(
    'AT-55 FollowButton toggles and WeeklyDigestSection opts in when flag ON',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: true,
          child: const Column(
            children: [
              FollowButton(brandId: 'brand-1'),
              WeeklyDigestSection(),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();
      expect(find.text('إلغاء المتابعة'), findsOneWidget);

      expect(find.text('الملخص الأسبوعي للمتابَعات'), findsOneWidget);
      expect(find.textContaining('ساعات الهدوء'), findsOneWidget);
      expect(find.textContaining('لا يعرض دليل الموديلز'), findsOneWidget);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
    },
  );

  test('AT-55 Follow and weekly digest persist across fresh ProviderContainer and roll back on failure', () async {
    final backing = _InMemoryFollowDigestRepo();
    final first = ProviderContainer(
      overrides: [followDigestRepositoryProvider.overrideWithValue(backing)],
    );
    addTearDown(first.dispose);

    first.read(followedBrandsProvider);
    first.read(weeklyDigestPreferencesProvider);
    await Future<void>.delayed(Duration.zero);

    first.read(followedBrandsProvider.notifier).toggle('brand-7');
    first.read(weeklyDigestPreferencesProvider.notifier).setOptIn(true);
    await Future<void>.delayed(Duration.zero);

    expect(backing.followed, {'brand-7'});
    expect(backing.digestOptIn, isTrue);

    // Simulate re-login / fresh container hydrate.
    final second = ProviderContainer(
      overrides: [followDigestRepositoryProvider.overrideWithValue(backing)],
    );
    addTearDown(second.dispose);
    second.read(followedBrandsProvider);
    second.read(weeklyDigestPreferencesProvider);
    await Future<void>.delayed(Duration.zero);

    expect(second.read(followedBrandsProvider), {'brand-7'});
    expect(second.read(weeklyDigestPreferencesProvider).optIn, isTrue);

    // Simulate server failure rollback.
    backing.failNext = true;
    second.read(followedBrandsProvider.notifier).toggle('brand-8');
    await Future<void>.delayed(Duration.zero);
    expect(second.read(followedBrandsProvider), {'brand-7'});
  });
}

class _InMemoryFollowDigestRepo implements FollowDigestRepository {
  Set<String> followed = {};
  bool digestOptIn = false;
  bool failNext = false;

  @override
  Future<Set<String>> fetchFollowedBrandIds() async => Set.from(followed);

  @override
  Future<Result<String, CommandError>> setBrandFollow({
    required String brandId,
    required bool follow,
    required bool digestOptIn,
    required String intentId,
  }) async {
    if (failNext) {
      failNext = false;
      return const Result.failure(
        CommandError(
          code: 'FEATURE_DISABLED',
          messageKey: 'FOLLOW_DIGEST_DISABLED',
          retryable: false,
        ),
      );
    }
    if (follow) {
      followed.add(brandId);
    } else {
      followed.remove(brandId);
    }
    this.digestOptIn = digestOptIn;
    return Result.success(follow ? 'FOLLOWED' : 'UNFOLLOWED');
  }

  @override
  Future<WeeklyDigestPreferences> fetchDigestPreferences() async =>
      WeeklyDigestPreferences(optIn: digestOptIn);

  @override
  Future<Result<bool, CommandError>> saveDigestOptIn({
    required bool optIn,
    required Set<String> followedBrandIds,
    required String intentId,
  }) async {
    if (failNext) {
      failNext = false;
      return const Result.failure(
        CommandError(
          code: 'FEATURE_DISABLED',
          messageKey: 'FOLLOW_DIGEST_DISABLED',
          retryable: false,
        ),
      );
    }
    digestOptIn = optIn;
    return Result.success(optIn);
  }
}
