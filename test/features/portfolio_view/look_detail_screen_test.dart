import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/portfolio_view/data/look_detail_repository.dart';
import 'package:beauty/features/portfolio_view/domain/look_detail_models.dart';
import 'package:beauty/features/portfolio_view/presentation/look_detail_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryAttributionKv implements AttributionKeyValue {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _FakeLookRepo implements LookDetailRepository {
  _FakeLookRepo(this.data, {this.discoveryToken});

  final LookDetailData? data;
  final String? discoveryToken;
  int discoveryTouches = 0;

  @override
  Future<LookDetailData?> fetchLook(String lookId) async => data;

  @override
  Future<String?> recordDiscoveryTouch(
    String brandId, {
    required String intentId,
  }) async {
    discoveryTouches++;
    return discoveryToken;
  }

  @override
  Future<Result<bool, CommandError>> setSaved({
    required String lookId,
    required bool saved,
    required String intentId,
  }) async => Result.success(saved);
}

Widget _wrap(
  _FakeLookRepo repo, {
  bool fromShareLink = false,
  String? attributionToken,
  AttributionTokenStore? store,
}) => ProviderScope(
  overrides: [
    lookDetailRepositoryProvider.overrideWithValue(repo),
    if (store != null) attributionTokenStoreProvider.overrideWithValue(store),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: LookDetailScreen(
      lookId: 'look-1',
      fromShareLink: fromShareLink,
      attributionToken: attributionToken,
      onBookLook: (_, _, _) {},
      onOpenBrand: (_) {},
    ),
  ),
);

void main() {
  testWidgets(
    'AT-04 linked and bookable look shows booking CTA and records discovery touch',
    (tester) async {
      final store = AttributionTokenStore(storage: _InMemoryAttributionKv());
      final repo = _FakeLookRepo(
        const LookDetailData(
          id: 'look-1',
          brandId: 'b-1',
          brandName: 'سارة للجمال',
          brandSlug: 'sara',
          title: 'إطلالة عروس',
          publicPath: 'p-1',
          sharePath: 'tok123',
          bookableNow: true,
          linkedServices: [
            LookLinkedService(
              branchServiceId: 'bs-1',
              branchId: 'br-1',
              branchName: 'الزمالك',
              serviceName: 'مكياج عروس',
              priceAmount: 4500,
              durationMin: 120,
              isActive: true,
            ),
          ],
          otherWorks: [],
        ),
        discoveryToken: 'look-disc-tok',
      );
      await tester.pumpWidget(_wrap(repo, store: store));
      await tester.pumpAndSettle();

      expect(find.text('احجزي موعدك'), findsOneWidget);
      expect(repo.discoveryTouches, 1);
      expect(await store.readForBrand('b-1'), 'look-disc-tok');
    },
  );

  testWidgets('AT-04 unlinked look shows عرض الخدمات and never احجزي', (
    tester,
  ) async {
    final store = AttributionTokenStore(storage: _InMemoryAttributionKv());
    final repo = _FakeLookRepo(
      const LookDetailData(
        id: 'look-1',
        brandId: 'b-1',
        brandName: 'سارة للجمال',
        brandSlug: 'sara',
        title: 'لوك عرض',
        publicPath: 'p-1',
        bookableNow: false,
        linkedServices: [],
        otherWorks: [],
      ),
    );
    await tester.pumpWidget(
      _wrap(
        repo,
        fromShareLink: true,
        attributionToken: 'look-share-tok',
        store: store,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('عرض الخدمات'), findsOneWidget);
    expect(find.textContaining('احجزي'), findsNothing);
    expect(repo.discoveryTouches, 0);
    expect(await store.readForBrand('b-1'), 'look-share-tok');
  });

  testWidgets(
    'AT-04 linked-but-inactive service shows عرض الخدمات and never احجزي',
    (tester) async {
      final repo = _FakeLookRepo(
        const LookDetailData(
          id: 'look-1',
          brandId: 'b-1',
          brandName: 'سارة للجمال',
          brandSlug: 'sara',
          title: 'لوك متوقف',
          publicPath: 'p-1',
          bookableNow: true,
          linkedServices: [
            LookLinkedService(
              branchServiceId: 'bs-1',
              branchId: 'br-1',
              branchName: 'الزمالك',
              serviceName: 'مكياج سهرة',
              priceAmount: 2000,
              durationMin: 90,
              isActive: false,
            ),
          ],
          otherWorks: [],
        ),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('عرض الخدمات'), findsOneWidget);
      expect(find.textContaining('احجزي'), findsNothing);
    },
  );

  testWidgets('unknown or hidden look shows not-found state', (tester) async {
    await tester.pumpWidget(_wrap(_FakeLookRepo(null)));
    await tester.pumpAndSettle();

    expect(find.text('المحتوى غير متاح'), findsOneWidget);
  });
}
