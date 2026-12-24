import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/collab_business/directory/data/directory_repository.dart';
import 'package:beauty/features/collab_business/directory/domain/directory_models.dart';
import 'package:beauty/features/collab_business/directory/presentation/business_model_profile_screen.dart';
import 'package:beauty/features/collab_business/directory/presentation/model_directory_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeDirectoryRepo implements DirectoryRepository {
  DirectorySearchResult searchResult = const DirectorySearchResult(
    items: [
      DirectoryModelSummary(
        modelUserId: 'm-1',
        displayName: 'نور علي',
        workTypes: ['عرائس'],
        hasOpenCall: true,
        compensationType: 'PAID',
      ),
    ],
  );
  DirectoryProfileResult profileResult = const DirectoryProfileResult(
    profile: DirectoryModelProfile(
      modelUserId: 'm-1',
      displayName: 'نور علي',
      bio: 'موديل محترفة لجلسات التجميل',
      workTypes: ['عرائس'],
      eligibleToConfirm: 'PENDING',
      ratingAverage: 4.8,
      ratingSampleSize: 5,
    ),
  );
  String? lastInvitedCastingId;

  @override
  Future<List<DirectoryAreaOption>> fetchAreas() async => const [
    DirectoryAreaOption(id: 'a-1', name: 'المعادي'),
  ];

  @override
  Future<DirectorySearchResult> search({
    required String brandId,
    required DirectoryFilter filter,
    int offset = 0,
    int limit = 20,
    required String intentId,
  }) async => searchResult;

  @override
  Future<DirectoryProfileResult> fetchProfile({
    required String brandId,
    required String modelUserId,
    int portfolioOffset = 0,
    required String intentId,
  }) async => profileResult;

  @override
  Future<List<InviteCastingOption>> fetchInvitableCastings(
    String brandId,
  ) async => const [
    InviteCastingOption(id: 'c-1', title: 'جلسة عرائس', status: 'PUBLISHED'),
  ];

  @override
  Future<Result<String, CommandError>> inviteToCasting({
    required String castingId,
    required String modelUserId,
    required String intentId,
  }) async {
    lastInvitedCastingId = castingId;
    return const Result.success('app-1');
  }
}

Widget _app(_FakeDirectoryRepo repo, Widget child) => ProviderScope(
  overrides: [directoryRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: const [Locale('ar')],
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  ),
);

void main() {
  testWidgets(
    'AT-22 renders model directory results without sensitive fields',
    (tester) async {
      final repo = _FakeDirectoryRepo();
      await tester.pumpWidget(
        _app(repo, const ModelDirectoryScreen(brandId: 'b-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('نور علي'), findsOneWidget);
      expect(find.text('مفتوحة للتعاون'), findsOneWidget);
      expect(find.textContaining('18–20'), findsNothing);
      expect(find.textContaining('AI'), findsNothing);
    },
  );

  testWidgets('AT-22 shows quota reached with reset time', (tester) async {
    final repo = _FakeDirectoryRepo()
      ..searchResult = const DirectorySearchResult(
        items: [],
        isQuotaReached: true,
        quotaResetAt: '2026-12-25T00:00:00Z',
      );
    await tester.pumpWidget(
      _app(repo, const ModelDirectoryScreen(brandId: 'b-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('وصلتِ للحد اليومي لعرض الدليل'), findsOneWidget);
    expect(find.textContaining('2026-12-25T00:00:00Z'), findsOneWidget);
  });

  testWidgets('AT-22 shows RestrictedView when directory access is forbidden', (
    tester,
  ) async {
    final repo = _FakeDirectoryRepo()
      ..searchResult = const DirectorySearchResult(
        items: [],
        isForbidden: true,
      );
    await tester.pumpWidget(
      _app(repo, const ModelDirectoryScreen(brandId: 'b-1')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RestrictedView), findsOneWidget);
  });

  testWidgets(
    'AT-24 shows profile rating with sample size and invites to casting',
    (tester) async {
      final repo = _FakeDirectoryRepo();
      await tester.pumpWidget(
        _app(
          repo,
          const BusinessModelProfileScreen(brandId: 'b-1', modelUserId: 'm-1'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('قيد المراجعة'), findsOneWidget);
      expect(find.text('4.8 (5 تقييم)'), findsOneWidget);
      await tester.tap(find.text('دعوة لكاستينج'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('جلسة عرائس'));
      await tester.pumpAndSettle();

      expect(repo.lastInvitedCastingId, 'c-1');
    },
  );
}
