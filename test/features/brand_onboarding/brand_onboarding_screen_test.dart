import 'dart:typed_data';

import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/brand_onboarding/data/brand_onboarding_repository.dart';
import 'package:beauty/features/brand_onboarding/domain/brand_onboarding_models.dart';
import 'package:beauty/features/brand_onboarding/presentation/brand_onboarding_screen.dart';
import 'package:beauty/features/onboarding/founder_code/founder_code_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeOnboardingRepo implements BrandOnboardingRepository {
  BrandDraft? draft;
  bool shouldFailPublish = false;

  @override
  Future<BrandOnboardingBootstrap> loadBootstrap() async =>
      BrandOnboardingBootstrap(
        areas: const [LookupOption(id: 'area-1', label: 'المعادي')],
        categories: const [LookupOption(id: 'cat-1', label: 'عرائس')],
        existingDraft: draft,
      );

  @override
  Future<Result<BrandDraft, CommandError>> createDraft({
    required String brandType,
    required String name,
    required String slug,
    required String intentId,
  }) async {
    draft = BrandDraft(
      id: 'brand-1',
      brandType: brandType,
      name: name,
      slug: slug,
      status: 'DRAFT',
      version: 1,
    );
    return Result.success(draft!);
  }

  @override
  Future<Result<int, CommandError>> updateBrand({
    required String brandId,
    required int expectedVersion,
    required Map<String, dynamic> fields,
    required String intentId,
  }) async => Result.success(expectedVersion + 1);

  @override
  Future<Result<String, CommandError>> uploadBrandImage({
    required String brandId,
    required Uint8List sourceBytes,
    required int width,
    required int height,
    required String intentId,
  }) async => const Result.success('media-1');

  @override
  Future<Result<String, CommandError>> upsertPrimaryBranch({
    required String brandId,
    required String name,
    required String areaId,
    required String addressText,
    required bool acceptsHomeService,
    required String intentId,
  }) async => const Result.success('branch-1');

  @override
  Future<Result<String, CommandError>> upsertDefaultResource({
    required String brandId,
    required String branchId,
    required String resourceType,
    required String name,
    required String intentId,
  }) async => const Result.success('res-1');

  @override
  Future<Result<String, CommandError>> upsertFirstService({
    required String brandId,
    required String branchId,
    required String categoryId,
    required String name,
    required double priceAmount,
    required int durationMin,
    required List<String> locationModes,
    required String depositMode,
    required double depositValue,
    required bool requiresApproval,
    required String resourceType,
    required String intentId,
  }) async => const Result.success('bs-1');

  @override
  Future<Result<int, CommandError>> publishPolicy({
    required String brandId,
    required int freeCancelHours,
    required int freeRescheduleHours,
    String? depositInstructions,
    required String intentId,
  }) async => const Result.success(2);

  @override
  Future<Result<int, CommandError>> publishBrand({
    required String brandId,
    required int expectedVersion,
    required String intentId,
  }) async {
    if (shouldFailPublish) {
      return const Result.failure(
        CommandError(
          code: 'VALIDATION_ERROR',
          messageKey: 'BRANCH_REQUIRED',
          retryable: false,
        ),
      );
    }
    return Result.success(expectedVersion + 1);
  }
}

class _FakeFounderGateway implements FounderInviteGateway {
  String? lastCode;
  @override
  Future<Result<String, CommandError>> claimInvite({
    required String code,
    required String targetRole,
    required String intentId,
  }) async {
    lastCode = code;
    return const Result.success('claim-1');
  }
}

Widget _wrap(
  Widget child, {
  required BrandOnboardingRepository repo,
  required FounderInviteGateway founder,
}) => ProviderScope(
  overrides: [
    brandOnboardingRepositoryProvider.overrideWithValue(repo),
    founderInviteGatewayProvider.overrideWithValue(founder),
  ],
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
    'AT-05 AT-06 validates slug, resumes draft, and opens founder code sheet',
    (tester) async {
      final repo = _FakeOnboardingRepo();
      final founder = _FakeFounderGateway();
      await tester.pumpWidget(
        _wrap(const BrandOnboardingScreen(), repo: repo, founder: founder),
      );
      await tester.pumpAndSettle();

      expect(find.text('خبيرة تجميل (Makeup Artist)'), findsOneWidget);
      await tester.tap(find.text('هل لديكِ كود مؤسس؟'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).last,
        '0123456789ABCDEF0123456789ABCDEF',
      );
      await tester.tap(find.text('تفعيل الكود'));
      await tester.pumpAndSettle();
      expect(founder.lastCode, '0123456789ABCDEF0123456789ABCDEF');
      expect(find.textContaining('لا تُمنح باقة Pro تلقائياً'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'نور بيوتي');
      await tester.enterText(find.byType(TextField).at(1), 'Bad Slug');
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.textContaining('٣–٤٠ حرفاً'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'noor-beauty');
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(repo.draft?.slug, 'noor-beauty');
      expect(find.textContaining('EXIF'), findsOneWidget);
    },
  );
}
