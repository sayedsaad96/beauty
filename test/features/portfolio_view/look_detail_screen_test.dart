import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/portfolio_view/data/look_detail_repository.dart';
import 'package:beauty/features/portfolio_view/domain/look_detail_models.dart';
import 'package:beauty/features/portfolio_view/presentation/look_detail_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeLookRepo implements LookDetailRepository {
  _FakeLookRepo(this.data);

  final LookDetailData? data;
  int discoveryTouches = 0;

  @override
  Future<LookDetailData?> fetchLook(String lookId) async => data;

  @override
  Future<void> recordDiscoveryTouch(
    String brandId, {
    required String intentId,
  }) async {
    discoveryTouches++;
  }

  @override
  Future<Result<bool, CommandError>> setSaved({
    required String lookId,
    required bool saved,
    required String intentId,
  }) async => Result.success(saved);
}

Widget _wrap(_FakeLookRepo repo, {bool fromShareLink = false}) => ProviderScope(
  overrides: [lookDetailRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: LookDetailScreen(
      lookId: 'look-1',
      fromShareLink: fromShareLink,
      onBookLook: (_, _, _) {},
      onOpenBrand: (_) {},
    ),
  ),
);

void main() {
  testWidgets(
    'AT-04 linked and bookable look shows booking CTA and records discovery touch',
    (tester) async {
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
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('احجزي موعدك'), findsOneWidget);
      expect(repo.discoveryTouches, 1);
    },
  );

  testWidgets('AT-04 unlinked look shows عرض الخدمات and never احجزي', (
    tester,
  ) async {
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
    await tester.pumpWidget(_wrap(repo, fromShareLink: true));
    await tester.pumpAndSettle();

    expect(find.text('عرض الخدمات'), findsOneWidget);
    expect(find.textContaining('احجزي'), findsNothing);
    expect(repo.discoveryTouches, 0);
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
