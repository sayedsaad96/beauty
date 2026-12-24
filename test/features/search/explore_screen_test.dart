import 'package:beauty/app/app.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/search/data/search_repository.dart';
import 'package:beauty/features/search/domain/search_models.dart';
import 'package:beauty/features/search/presentation/explore_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSearchRepo implements SearchRepository {
  final List<SearchFilterState> calls = [];
  bool returnEmpty = false;

  @override
  Future<SearchReferenceData> fetchReferenceData() async =>
      const SearchReferenceData(
        areas: [SearchCatalogOption(id: 'a-1', nameAr: 'المعادي')],
        categories: [SearchCatalogOption(id: 'c-1', nameAr: 'عرائس')],
        ratingMinThreshold: 3,
      );

  @override
  Future<SearchPageResult> search(
    SearchFilterState filter, {
    Map<String, dynamic>? cursor,
    int limit = 20,
  }) async {
    calls.add(filter);
    if (returnEmpty) {
      return const SearchPageResult(
        items: [],
        nextCursor: null,
        ratingMinThreshold: 3,
      );
    }
    if (filter.kind == 'BRAND') {
      return const SearchPageResult(
        items: [
          SearchCatalogItem(
            resultKind: 'BRAND',
            refId: 'b-1',
            brandId: 'b-1',
            name: 'مركز ندى',
            minPrice: 1200,
            verifiedRatingAverage: 4.8,
            verifiedRatingCount: 5,
          ),
          SearchCatalogItem(
            resultKind: 'BRAND',
            refId: 'b-2',
            brandId: 'b-2',
            name: 'مريم ميكاب',
            verifiedRatingAverage: 5.0,
            verifiedRatingCount: 1,
          ),
        ],
        nextCursor: null,
        ratingMinThreshold: 3,
      );
    }
    return const SearchPageResult(
      items: [
        SearchCatalogItem(
          resultKind: 'LOOK',
          refId: 'l-1',
          brandId: 'b-1',
          name: 'مكياج عروسة ناعم',
          minPrice: 3500,
        ),
      ],
      nextCursor: null,
      ratingMinThreshold: 3,
    );
  }
}

Widget _wrap(_FakeSearchRepo repo) => ProviderScope(
  overrides: [searchRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const ExploreScreen(),
  ),
);

void main() {
  testWidgets(
    'AT-01 AT-02 debounces search, shows rating threshold, and omits date/time filters',
    (tester) async {
      final repo = _FakeSearchRepo();
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('مكياج عروسة ناعم'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'عروسه');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(repo.calls.last.query, 'عروسه');

      await tester.tap(find.text('العلامات'));
      await tester.pumpAndSettle();
      expect(find.text('مركز ندى'), findsOneWidget);
      expect(find.textContaining('4.8'), findsOneWidget);
      expect(find.text('لا توجد تقييمات كافية بعد'), findsOneWidget);

      await tester.tap(find.byTooltip('تصفية النتائج'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('يُتحقّق من التوافر الدقيق أثناء خطوة الحجز'),
        findsOneWidget,
      );
      expect(find.textContaining('تاريخ'), findsNothing);
      expect(find.textContaining('وقت'), findsNothing);
    },
  );

  testWidgets('shows empty state with reset action', (tester) async {
    final repo = _FakeSearchRepo()..returnEmpty = true;
    await tester.pumpWidget(_wrap(repo));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد نتائج مطابقة للبحث الحالي.'), findsOneWidget);
    expect(find.text('إعادة ضبط الفلاتر'), findsOneWidget);

    repo.returnEmpty = false;
    await tester.tap(find.text('إعادة ضبط الفلاتر'));
    await tester.pumpAndSettle();
    expect(find.text('مكياج عروسة ناعم'), findsOneWidget);
  });
}
