import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/discovery/collections/data/editorial_collections_repository.dart';
import 'package:beauty/features/discovery/collections/domain/editorial_collection.dart';
import 'package:beauty/features/discovery/collections/presentation/editorial_collections_rail.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({
  required bool flagEnabled,
  required List<EditorialCollection> collections,
}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'editorial_collections_rail': flagEnabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'editorial_collections_rail': flagEnabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [
      featureFlagsProvider.overrideWith((ref) => cache),
      editorialCollectionsProvider.overrideWithValue(collections),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: EditorialCollectionsRail()),
    ),
  );
}

void main() {
  const sampleCollections = [
    EditorialCollection(
      id: 'col-1',
      title: 'مجموعة العرائس',
      occasion: CollectionOccasion.bridal,
      items: [
        EditorialCollectionItem(
          id: 'ok-1',
          title: 'إطلالة عروس ناعمة',
          occasion: CollectionOccasion.bridal,
          brandName: 'استوديو نور',
          isLicensed: true,
          isPublished: true,
        ),
        EditorialCollectionItem(
          id: 'blocked-unlicensed',
          title: 'صورة غير مرخصة',
          occasion: CollectionOccasion.bridal,
          brandName: 'براند',
          isLicensed: false,
          isPublished: true,
        ),
        EditorialCollectionItem(
          id: 'blocked-ugc',
          title: 'صورة عميلة',
          occasion: CollectionOccasion.soiree,
          brandName: 'براند',
          isLicensed: true,
          isPublished: true,
          isClientUgc: true,
        ),
      ],
    ),
  ];

  testWidgets('AT-04 rail is hidden when editorial_collections_rail flag OFF', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(flagEnabled: false, collections: sampleCollections),
    );
    await tester.pumpAndSettle();
    expect(find.text('مجموعة العرائس'), findsNothing);
  });

  testWidgets('AT-04 rail is hidden when collections list is empty', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(flagEnabled: true, collections: const []));
    await tester.pumpAndSettle();
    expect(find.text('مجموعات مختارة للمناسبات'), findsNothing);
  });

  testWidgets(
    'AT-04 rail shows occasion label, opens sheet, and excludes unlicensed/UGC items',
    (tester) async {
      await tester.pumpWidget(
        _wrap(flagEnabled: true, collections: sampleCollections),
      );
      await tester.pumpAndSettle();

      expect(find.text('عرائس'), findsOneWidget);
      expect(find.text('مجموعة العرائس'), findsOneWidget);
      expect(find.text('1 إطلالة مرخّصة'), findsOneWidget);

      await tester.tap(find.text('مجموعة العرائس'));
      await tester.pumpAndSettle();

      expect(find.text('إطلالة عروس ناعمة'), findsOneWidget);
      expect(find.text('صورة غير مرخصة'), findsNothing);
      expect(find.text('صورة عميلة'), findsNothing);
    },
  );

  test('AT-04 mapEditorialCollectionRows groups licensed items by rank', () {
    final collections = mapEditorialCollectionRows([
      {
        'collection_id': 'c-2',
        'title': 'سهرة فاخرة',
        'subtitle': 'سوارية مسائية',
        'placement': 'COLLECTION',
        'display_rank': 2,
        'item_id': 'i-2',
        'item_type': 'BRAND',
        'portfolio_license_id': 'lic-2',
      },
      {
        'collection_id': 'c-1',
        'title': 'إطلالات عرائس',
        'subtitle': 'مجموعة خطوبة وعروس',
        'placement': 'COLLECTION',
        'display_rank': 1,
        'item_id': 'i-1',
        'item_type': 'PORTFOLIO_ITEM',
        'portfolio_license_id': 'lic-1',
      },
      {
        'collection_id': 'c-1',
        'title': 'إطلالات عرائس',
        'subtitle': 'بدون ترخيص',
        'placement': 'COLLECTION',
        'display_rank': 1,
        'item_id': 'i-unlicensed',
        'item_type': 'PORTFOLIO_ITEM',
        'portfolio_license_id': null,
      },
    ]);

    expect(collections, hasLength(2));
    expect(collections.first.id, 'c-1');
    expect(collections.first.occasion, CollectionOccasion.bridal);
    expect(collections.first.visibleItems, hasLength(1));
    expect(collections.first.visibleItems.single.id, 'i-1');
    expect(collections.last.id, 'c-2');
    expect(collections.last.occasion, CollectionOccasion.soiree);
  });

  testWidgets(
    'AT-04 loads collections from repository when flag ON and skips when OFF',
    (tester) async {
      final repo = _FakeCollectionsRepo(sampleCollections);
      final cacheOn =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'editorial_collections_rail': true},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'editorial_collections_rail': true},
              config: {},
            );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cacheOn),
            editorialCollectionsRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: EditorialCollectionsRail()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, 1);
      expect(find.text('مجموعة العرائس'), findsOneWidget);

      final repoOff = _FakeCollectionsRepo(sampleCollections);
      final cacheOff =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'editorial_collections_rail': false},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'editorial_collections_rail': false},
              config: {},
            );
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cacheOff),
            editorialCollectionsRepositoryProvider.overrideWithValue(repoOff),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: EditorialCollectionsRail()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repoOff.calls, 0);
    },
  );
}

class _FakeCollectionsRepo implements EditorialCollectionsRepository {
  _FakeCollectionsRepo(this._data);
  final List<EditorialCollection> _data;
  int calls = 0;

  @override
  Future<List<EditorialCollection>> fetchCollections() async {
    calls += 1;
    return _data;
  }
}
