import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/discovery/home/data/home_repository.dart';
import 'package:beauty/features/discovery/home/domain/home_models.dart';
import 'package:beauty/features/discovery/home/presentation/home_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeHomeRepo implements HomeRepository {
  _FakeHomeRepo(this.data);

  final HomeFeedData data;

  @override
  Future<HomeFeedData> fetchHome({String? areaId}) async => data;
}

Widget _wrap(HomeFeedData data, {bool collectionsFlag = false}) {
  final flags = FeatureFlagsCache(
    load: () async => PublicSettings(
      flags: {'editorial_collections_rail': collectionsFlag},
      config: const {},
    ),
  );
  return ProviderScope(
    overrides: [
      homeRepositoryProvider.overrideWithValue(_FakeHomeRepo(data)),
      featureFlagsProvider.overrideWith((ref) => flags),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeScreen(),
    ),
  );
}

void main() {
  testWidgets(
    'AT-01 AT-04 guest home renders looks, hides price on unbookable looks, and omits P1 labels',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const HomeFeedData(
            areas: [HomeAreaChip(id: 'a-1', nameAr: 'الزمالك')],
            categories: [
              HomeCategoryItem(id: 'c-1', slug: 'bridal', nameAr: 'عرائس'),
            ],
            editorial: [
              HomeEditorialBanner(
                id: 'e-1',
                title: 'إطلالات الموسم',
                placement: 'HERO',
              ),
              HomeEditorialBanner(
                id: 'e-2',
                title: 'مجموعة مخفية',
                placement: 'COLLECTION',
              ),
            ],
            trendingLooks: [
              HomeLookCardItem(
                id: 'l-1',
                brandId: 'b-1',
                title: 'عروس ناعمة',
                publicPath: 'p-1',
                bookableNow: true,
                minPriceAmount: 3500,
              ),
              HomeLookCardItem(
                id: 'l-2',
                brandId: 'b-1',
                title: 'عرض فقط',
                publicPath: 'p-2',
                bookableNow: false,
                minPriceAmount: 9999,
              ),
            ],
            artists: [
              HomeBrandSummary(
                id: 'b-1',
                name: 'سارة للجمال',
                brandType: 'MAKEUP_ARTIST',
                minPrice: 2000,
              ),
            ],
            centers: [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تصفّحي بحرية بدون تسجيل دخول'), findsOneWidget);
      expect(find.text('إطلالات الموسم'), findsOneWidget);
      expect(find.text('مجموعة مخفية'), findsNothing);
      expect(find.textContaining('مُروَّج'), findsNothing);
      expect(find.textContaining('موديل'), findsNothing);
      expect(find.textContaining('كاستينغ'), findsNothing);
      expect(find.textContaining('٣٬٥٠٠'), findsOneWidget);
      expect(find.textContaining('٩٬٩٩٩'), findsNothing);
      final centersEmpty = find.text(
        'لا توجد مراكز تجميل متاحة في هذه المنطقة حالياً.',
      );
      await tester.scrollUntilVisible(
        centersEmpty,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(centersEmpty, findsOneWidget);
    },
  );
}
