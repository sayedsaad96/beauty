import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/branches/data/branches_repository.dart';
import 'package:beauty/features/branches/domain/branch_models.dart';
import 'package:beauty/features/branches/presentation/branch_editor_screen.dart';
import 'package:beauty/features/branches/presentation/branches_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBranchesRepo implements BranchesRepository {
  _FakeBranchesRepo({required this.isCenter, this.quotaError = false});
  final bool isCenter;
  final bool quotaError;

  @override
  Future<BranchesOverview> fetchBranches(String brandId) async =>
      BranchesOverview(
        brandId: brandId,
        isBeautyCenter: isCenter,
        areas: const {'area-1': 'المعادي'},
        branches: const [
          BranchModel(
            id: 'br-1',
            brandId: 'brand-1',
            name: 'فرع المعادي',
            status: 'ACTIVE',
            isPrimary: true,
            acceptsHomeService: true,
            areaId: 'area-1',
          ),
        ],
      );

  @override
  Future<Result<String, CommandError>> upsertBranch({
    required String brandId,
    String? branchId,
    required String name,
    String? areaId,
    String? addressText,
    required bool isPrimary,
    required String status,
    required bool acceptsHomeService,
    required String intentId,
  }) async => quotaError
      ? const Result.failure(
          CommandError(
            code: 'QUOTA_EXCEEDED',
            messageKey: 'QUOTA_EXCEEDED',
            retryable: false,
          ),
        )
      : const Result.success('br-2');

  @override
  Future<Result<int, CommandError>> setHours({
    required String brandId,
    required String branchId,
    required List<WorkingInterval> intervals,
    required String intentId,
  }) async => const Result.success(2);

  @override
  Future<Result<int, CommandError>> setCoverage({
    required String brandId,
    required String branchId,
    required List<CoverageZone> zones,
    required String intentId,
  }) async => const Result.success(2);
}

Widget _wrap(Widget child, BranchesRepository repo) => ProviderScope(
  overrides: [branchesRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

void main() {
  test(
    'AT-06 hasOverlappingIntervals detects overlapping and invalid ranges',
    () {
      expect(
        hasOverlappingIntervals(const [
          WorkingInterval(weekday: 1, opensAt: '09:00', closesAt: '14:00'),
          WorkingInterval(weekday: 1, opensAt: '13:30', closesAt: '18:00'),
        ]),
        isTrue,
      );
      expect(
        hasOverlappingIntervals(const [
          WorkingInterval(weekday: 1, opensAt: '09:00', closesAt: '14:00'),
          WorkingInterval(weekday: 1, opensAt: '14:00', closesAt: '18:00'),
        ]),
        isFalse,
      );
    },
  );

  testWidgets('AT-06 Center sees add CTA', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const BranchesScreen(brandId: 'brand-1'),
        _FakeBranchesRepo(isCenter: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('إضافة فرع جديد'), findsOneWidget);
  });

  testWidgets('AT-06 MUA shows single location mode without add CTA', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const BranchesScreen(brandId: 'brand-1'),
        _FakeBranchesRepo(isCenter: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('إضافة فرع جديد'), findsNothing);
    expect(find.text('موقع العمل الأساسي'), findsOneWidget);
  });

  testWidgets('AT-06 editor displays quota exceeded banner', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const BranchEditorScreen(
          brandId: 'brand-1',
          areas: {'area-1': 'المعادي'},
        ),
        _FakeBranchesRepo(isCenter: true, quotaError: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'فرع جديد');
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.textContaining('وصلتِ للحد الأقصى للفروع'), findsOneWidget);
  });
}
