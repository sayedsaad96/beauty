import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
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
}
