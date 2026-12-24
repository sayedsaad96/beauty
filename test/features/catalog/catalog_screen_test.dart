import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/catalog/data/catalog_repository.dart';
import 'package:beauty/features/catalog/domain/catalog_models.dart';
import 'package:beauty/features/catalog/presentation/catalog_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCatalogRepo implements CatalogRepository {
  _FakeCatalogRepo({
    this.canManageServices = true,
    this.canManagePricing = true,
    this.missingResourceRule = false,
  });

  final bool canManageServices;
  final bool canManagePricing;
  final bool missingResourceRule;

  @override
  Future<CatalogOverview> fetchCatalog(String brandId) async => CatalogOverview(
    brandId: brandId,
    categories: const {'cat-1': 'عرائس'},
    branches: const {'br-1': 'فرع المعادي'},
    canManageServices: canManageServices,
    canManagePricing: canManagePricing,
    services: const [
      CatalogServiceItem(
        id: 'svc-1',
        brandId: 'brand-1',
        categoryId: 'cat-1',
        categoryName: 'عرائس',
        name: 'مكياج عروس',
        isActive: true,
        branchConfigs: [
          BranchServiceConfig(
            id: 'bs-1',
            branchId: 'br-1',
            branchName: 'فرع المعادي',
            serviceId: 'svc-1',
            priceAmount: 3000,
            durationMin: 120,
            prepBufferMin: 15,
            cleanupBufferMin: 15,
            locationModes: ['IN_BRANCH'],
            depositMode: 'FIXED',
            depositValue: 500,
            requiresApproval: true,
            holdPolicy: 'HOLD_ON_DEPOSIT',
            maxQuantity: 1,
            isActive: false,
            hasResourceRule: false,
          ),
        ],
      ),
    ],
  );

  @override
  Future<Result<String, CommandError>> upsertService({
    required String brandId,
    String? serviceId,
    required String categoryId,
    required String name,
    String? description,
    required bool isActive,
    required String intentId,
  }) async => const Result.success('svc-1');

  @override
  Future<Result<String, CommandError>> upsertBranchService({
    required String brandId,
    String? branchServiceId,
    required String branchId,
    required String serviceId,
    required double priceAmount,
    required int durationMin,
    required int prepBufferMin,
    required int cleanupBufferMin,
    required List<String> locationModes,
    required String depositMode,
    required double depositValue,
    required bool requiresApproval,
    required String holdPolicy,
    required int maxQuantity,
    required bool isActive,
    required String intentId,
  }) async => missingResourceRule
      ? const Result.failure(
          CommandError(
            code: 'VALIDATION_ERROR',
            messageKey: 'RESOURCE_RULE_REQUIRED',
            retryable: false,
          ),
        )
      : const Result.success('bs-1');

  @override
  Future<Result<int, CommandError>> setCapacityRule({
    required String brandId,
    required String branchId,
    required String branchServiceId,
    required String resourceType,
    required String intentId,
  }) async => const Result.success(2);
}

Widget _wrap(Widget child, CatalogRepository repo) => ProviderScope(
  overrides: [catalogRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

void main() {
  testWidgets(
    'AT-02 AT-06 shows price-edit notice and inline missing-resource error',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const CatalogScreen(brandId: 'brand-1'),
          _FakeCatalogRepo(missingResourceRule: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('لا تؤثر على الحجوزات القائمة'),
        findsOneWidget,
      );
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('بدون قاعدة مورد واحدة على الأقل'),
        findsOneWidget,
      );
    },
  );

  testWidgets('AT-06 hides pricing field when lacking PRICING_MANAGE', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const CatalogScreen(brandId: 'brand-1'),
        _FakeCatalogRepo(canManageServices: true, canManagePricing: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(SwitchListTile), findsOneWidget);
  });

  testWidgets('AT-06 shows RestrictedView when lacking both permissions', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const CatalogScreen(brandId: 'brand-1'),
        _FakeCatalogRepo(canManageServices: false, canManagePricing: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RestrictedView), findsOneWidget);
  });
}
