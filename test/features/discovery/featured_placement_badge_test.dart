import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/discovery/featured/data/featured_placement_repository.dart';
import 'package:beauty/features/discovery/featured/presentation/featured_placement_badge.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required bool isFeatured}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'featured_placement': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'featured_placement': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [featureFlagsProvider.overrideWith((ref) => cache)],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: FeaturedPlacementBadge(isFeatured: isFeatured)),
    ),
  );
}

void main() {
  testWidgets('AT-47 hides label when featured_placement flag is OFF', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(enabled: false, isFeatured: true));
    await tester.pumpAndSettle();
    expect(find.text('مُروَّج / إعلان'), findsNothing);
  });

  testWidgets('AT-47 displays labelled ad disclosure when flag is ON', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(enabled: true, isFeatured: true));
    await tester.pumpAndSettle();
    expect(find.text('مُروَّج / إعلان'), findsOneWidget);
  });

  test(
    'AT-47 maps active featured brand ids and gates provider on flag',
    () async {
      expect(
        mapFeaturedPlacementBrandIds([
          {'brand_id': 'b-1'},
          {'brand_id': ''},
          {'brand_id': null},
          {'brand_id': 'b-2'},
        ]),
        {'b-1', 'b-2'},
      );

      final repo = _FakeFeaturedRepo({'b-1'});
      final cacheOff =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'featured_placement': false},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'featured_placement': false},
              config: {},
            );
      final offContainer = ProviderContainer(
        overrides: [
          featureFlagsProvider.overrideWith((ref) => cacheOff),
          featuredPlacementRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(offContainer.dispose);
      expect(await offContainer.read(featuredBrandIdsProvider.future), isEmpty);
      expect(repo.calls, 0);

      final cacheOn =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'featured_placement': true},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'featured_placement': true},
              config: {},
            );
      final onContainer = ProviderContainer(
        overrides: [
          featureFlagsProvider.overrideWith((ref) => cacheOn),
          featuredPlacementRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(onContainer.dispose);
      expect(await onContainer.read(featuredBrandIdsProvider.future), {'b-1'});
      expect(repo.calls, 1);
    },
  );
}

class _FakeFeaturedRepo implements FeaturedPlacementRepository {
  _FakeFeaturedRepo(this._ids);
  final Set<String> _ids;
  int calls = 0;

  @override
  Future<Set<String>> fetchActiveBrandIds() async {
    calls += 1;
    return _ids;
  }
}
