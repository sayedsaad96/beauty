import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/plans/data/plan_status_repository.dart';
import 'package:beauty/features/plans/domain/plan_status_models.dart';
import 'package:beauty/features/plans/presentation/plan_status_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakePlanRepo implements PlanStatusRepository {
  _FakePlanRepo(this.status);

  final BrandEntitlementStatus status;

  @override
  Future<BrandEntitlementStatus> fetchEntitlement(String brandId) async =>
      status;
}

Widget _wrap(BrandEntitlementStatus status, {DateTime? now}) {
  final flags = FeatureFlagsCache(
    load: () async =>
        const PublicSettings(flags: {'PAID_SUBSCRIPTIONS': false}, config: {}),
  );
  return ProviderScope(
    overrides: [
      planStatusRepositoryProvider.overrideWithValue(_FakePlanRepo(status)),
      featureFlagsProvider.overrideWith((ref) => flags),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PlanStatusScreen(
        brandId: 'brand-1',
        clock: () => now ?? DateTime.utc(2026, 12, 24),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'AT-43 FREE state shows limits and no purchase UI when PAID_SUBSCRIPTIONS OFF',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const BrandEntitlementStatus(
            brandId: 'brand-1',
            source: 'FREE_BASE',
            portfolioUsed: 12,
            portfolioMax: 60,
            branchesUsed: 1,
            branchesMax: 1,
            managersUsed: 0,
            managersMax: 1,
            castingsUsed: 1,
            castingsMax: 3,
            insightsLevel: 'BASIC',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الباقة المجانية'), findsOneWidget);
      expect(find.text('12 / 60'), findsOneWidget);
      expect(find.textContaining('لا تُخصم أي رسوم تلقائياً'), findsOneWidget);
      expect(find.textContaining('اشترك'), findsNothing);
      expect(find.textContaining('ترقية'), findsNothing);
      expect(find.textContaining('ج.م'), findsNothing);
    },
  );

  testWidgets('AT-46 active promotional grant shows days remaining', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        BrandEntitlementStatus(
          brandId: 'brand-1',
          source: 'PROMOTIONAL_GRANT',
          portfolioUsed: 20,
          portfolioMax: 150,
          branchesUsed: 2,
          branchesMax: 5,
          managersUsed: 2,
          managersMax: 5,
          castingsUsed: 3,
          castingsMax: 15,
          insightsLevel: 'EXTENDED_90D',
          expiresAt: DateTime.utc(2027, 1, 3),
        ),
        now: DateTime.utc(2026, 12, 24),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('منحة ترويجية مفعّلة'), findsOneWidget);
    expect(find.textContaining('10'), findsOneWidget);
    expect(find.text('ممتدة (90 يوماً)'), findsOneWidget);
    expect(find.textContaining('ج.م'), findsNothing);
  });

  testWidgets('AT-62 expired grant shows post-expiry protection notice', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const BrandEntitlementStatus(
          brandId: 'brand-1',
          source: 'FREE_BASE',
          portfolioUsed: 65,
          portfolioMax: 60,
          branchesUsed: 2,
          branchesMax: 1,
          managersUsed: 1,
          managersMax: 1,
          castingsUsed: 0,
          castingsMax: 3,
          insightsLevel: 'BASIC',
          hasExpiredGrant: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('انتهت المنحة الترويجية السابقة'), findsOneWidget);
    expect(find.textContaining('تبقى بياناتك'), findsOneWidget);
  });
}
