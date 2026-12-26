import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/model/castings/data/promoted_casting_repository.dart';
import 'package:beauty/features/model/castings/presentation/promoted_casting_badge.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({
  required bool enabled,
  required bool brandTrusted,
  required bool castingReviewed,
  required bool isPromoted,
}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'promoted_casting': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'promoted_casting': enabled},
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
        body: PromotedCastingBadge(
          brandTrusted: brandTrusted,
          castingReviewed: castingReviewed,
          isPromoted: isPromoted,
        ),
      ),
    ),
  );
}

void main() {
  test(
    'AT-48 requires flag ON, trusted brand, reviewed casting, and promoted',
    () {
      expect(
        canDisplayPromotedCasting(
          flagEnabled: false,
          brandTrusted: true,
          castingReviewed: true,
          isPromoted: true,
        ),
        isFalse,
      );
      expect(
        canDisplayPromotedCasting(
          flagEnabled: true,
          brandTrusted: false,
          castingReviewed: true,
          isPromoted: true,
        ),
        isFalse,
      );
      expect(
        canDisplayPromotedCasting(
          flagEnabled: true,
          brandTrusted: true,
          castingReviewed: false,
          isPromoted: true,
        ),
        isFalse,
      );
      expect(
        canDisplayPromotedCasting(
          flagEnabled: true,
          brandTrusted: true,
          castingReviewed: true,
          isPromoted: true,
        ),
        isTrue,
      );
    },
  );

  testWidgets('AT-48 hides badge when untrusted or unreviewed', (tester) async {
    await tester.pumpWidget(
      _wrap(
        enabled: true,
        brandTrusted: false,
        castingReviewed: true,
        isPromoted: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('مُروَّج'), findsNothing);
  });

  testWidgets(
    'AT-48 displays promoted label with no-completion-guarantee caveat',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: true,
          brandTrusted: true,
          castingReviewed: true,
          isPromoted: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('مُروَّج · الترويج لا يضمن إتمام التعاون أو القبول.'),
        findsOneWidget,
      );
    },
  );

  test(
    'AT-48 promotedCastingRepositoryProvider forwards promote call',
    () async {
      final repo = _FakePromotedCastingRepo();
      final container = ProviderContainer(
        overrides: [promotedCastingRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final res = await container
          .read(promotedCastingRepositoryProvider)!
          .promoteCasting(castingId: 'cast-1', intentId: 'intent-1');
      expect(res.isSuccess, isTrue);
      expect(res.value, 'ACTIVE');
      expect(repo.lastCastingId, 'cast-1');
    },
  );
}

class _FakePromotedCastingRepo implements PromotedCastingRepository {
  String? lastCastingId;

  @override
  Future<Result<String, CommandError>> promoteCasting({
    required String castingId,
    DateTime? startsAt,
    DateTime? endsAt,
    required String intentId,
  }) async {
    lastCastingId = castingId;
    return const Result.success('ACTIVE');
  }
}
