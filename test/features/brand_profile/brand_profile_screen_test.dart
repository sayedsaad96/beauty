import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/brand_profile/data/brand_profile_repository.dart';
import 'package:beauty/features/brand_profile/domain/brand_profile_models.dart';
import 'package:beauty/features/brand_profile/presentation/brand_profile_screen.dart';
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

class _FakeBrandProfileRepo implements BrandProfileRepository {
  _FakeBrandProfileRepo(this.data, {this.discoveryToken});

  final BrandProfileData? data;
  final String? discoveryToken;
  int discoveryTouches = 0;

  @override
  Future<BrandProfileData?> fetchById(String brandId) async => data;

  @override
  Future<BrandProfileData?> fetchBySlug(String slug) async => data;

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
    required String brandId,
    required bool saved,
    required String intentId,
  }) async => Result.success(saved);
}

Widget _wrap(
  _FakeBrandProfileRepo repo, {
  ExternalUrlLauncher? launcher,
  AttributionTokenStore? store,
  bool fromShareLink = true,
  String? attributionToken,
}) => ProviderScope(
  overrides: [
    brandProfileRepositoryProvider.overrideWithValue(repo),
    if (store != null) attributionTokenStoreProvider.overrideWithValue(store),
    if (launcher != null)
      externalUrlLauncherProvider.overrideWithValue(launcher),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: BrandProfileScreen(
      brandId: 'b-1',
      fromShareLink: fromShareLink,
      attributionToken: attributionToken,
    ),
  ),
);

void main() {
  testWidgets('paused or unpublished brand shows غير متاح حاليًا', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_FakeBrandProfileRepo(null)));
    await tester.pumpAndSettle();

    expect(find.text('غير متاح حاليًا'), findsOneWidget);
  });

  testWidgets(
    'AT-02 AT-06 requires branch selection when prices differ and launches WhatsApp externally',
    (tester) async {
      Uri? launched;
      await tester.pumpWidget(
        _wrap(
          _FakeBrandProfileRepo(
            const BrandProfileData(
              id: 'b-1',
              slug: 'bella',
              brandType: 'BEAUTY_CENTER',
              name: 'بيلا سنتر',
              whatsappE164: '+201012345678',
              branches: [
                BrandProfileBranch(
                  id: 'br-1',
                  name: 'الزمالك',
                  timezone: 'Africa/Cairo',
                  isPrimary: true,
                  acceptsHomeService: false,
                ),
                BrandProfileBranch(
                  id: 'br-2',
                  name: 'المعادي',
                  timezone: 'Africa/Cairo',
                  isPrimary: false,
                  acceptsHomeService: true,
                ),
              ],
              services: [
                BrandProfileService(
                  branchServiceId: 'bs-1',
                  branchId: 'br-1',
                  serviceId: 'svc-1',
                  name: 'مكياج عروس',
                  priceAmount: 5000,
                  durationMin: 120,
                  locationModes: ['IN_BRANCH'],
                  requiresApproval: true,
                  depositMode: 'FIXED',
                  depositValue: 1000,
                ),
                BrandProfileService(
                  branchServiceId: 'bs-2',
                  branchId: 'br-2',
                  serviceId: 'svc-1',
                  name: 'مكياج عروس',
                  priceAmount: 4200,
                  durationMin: 120,
                  locationModes: ['IN_BRANCH', 'CLIENT_HOME'],
                  requiresApproval: false,
                  depositMode: 'NONE',
                  depositValue: 0,
                ),
              ],
              works: [
                BrandProfileWork(
                  id: 'w-1',
                  title: 'لوك زفاف',
                  publicPath: 'p-1',
                  bookableNow: true,
                ),
              ],
              reviews: [
                BrandProfileReview(
                  id: 'r-1',
                  rating: 5,
                  body: 'خدمة ممتازة',
                  authorName: 'سارة م.',
                  replyBody: 'شكراً لكِ!',
                ),
              ],
            ),
          ),
          launcher: (uri) async {
            launched = uri;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('السعر يختلف حسب الفرع'), findsOneWidget);
      await tester.tap(find.text('المعادي'));
      await tester.pumpAndSettle();
      expect(find.textContaining('٤٬٢٠٠'), findsOneWidget);

      await tester.tap(find.text('تواصل عبر واتساب'));
      await tester.pumpAndSettle();
      expect(launched?.host, 'wa.me');
      expect(find.textContaining('تم الإرسال'), findsNothing);

      await tester.tap(find.text('التقييمات'));
      await tester.pumpAndSettle();
      expect(find.text('خدمة ممتازة'), findsOneWidget);
      expect(find.text('شكراً لكِ!'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-03 saves discovery touch token and preserves incoming share-link token without overwriting',
    (tester) async {
      const brand = BrandProfileData(
        id: 'b-1',
        slug: 'bella',
        brandType: 'MAKEUP_ARTIST',
        name: 'بيلا',
        branches: [],
        services: [],
        works: [],
        reviews: [],
      );
      final store = AttributionTokenStore(storage: _InMemoryAttributionKv());
      final discoveryRepo = _FakeBrandProfileRepo(
        brand,
        discoveryToken: 'disc-tok-1',
      );
      await tester.pumpWidget(
        _wrap(discoveryRepo, store: store, fromShareLink: false),
      );
      await tester.pumpAndSettle();
      expect(discoveryRepo.discoveryTouches, 1);
      expect(await store.readForBrand('b-1'), 'disc-tok-1');

      final shareRepo = _FakeBrandProfileRepo(
        brand,
        discoveryToken: 'should-not-overwrite',
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('share-link'),
          overrides: [
            brandProfileRepositoryProvider.overrideWithValue(shareRepo),
            attributionTokenStoreProvider.overrideWithValue(store),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BrandProfileScreen(
              brandId: 'b-1',
              fromShareLink: true,
              attributionToken: 'share-tok-9',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(shareRepo.discoveryTouches, 0);
      expect(await store.readForBrand('b-1'), 'share-tok-9');
    },
  );
}
