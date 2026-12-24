import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/collab_business/hub/data/collab_hub_repository.dart';
import 'package:beauty/features/collab_business/hub/domain/collab_hub_models.dart';
import 'package:beauty/features/collab_business/hub/presentation/business_collab_hub_screen.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCollabHubRepository implements CollabHubRepository {
  _FakeCollabHubRepository(this.data);

  CollabHubData data;
  var requestCalls = 0;

  @override
  Future<CollabHubData> fetchHub(String brandId) async => data;

  @override
  Future<Result<String, CommandError>> requestProfessionalAccess({
    required String brandId,
    required int expectedVersion,
    required String intentId,
  }) async {
    requestCalls++;
    data = CollabHubData(
      brandId: brandId,
      brandVersion: expectedVersion + 1,
      trustStatus: 'PENDING_REVIEW',
      hasCollabAccess: true,
      isOwner: true,
      checks: data.checks,
    );
    return const Result.success('PENDING_REVIEW');
  }
}

Widget _wrap(CollabHubRepository repo, {VoidCallback? onOpenAppeal}) =>
    ProviderScope(
      overrides: [collabHubRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: const [Locale('ar')],
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: BusinessCollabHubScreen(
            brandId: 'brand-1',
            onOpenAppeal: onOpenAppeal,
          ),
        ),
      ),
    );

void main() {
  test(
    'BrandMembershipCapability recognizes canonical ACTIVE trust status',
    () {
      final cap = BrandMembershipCapability.fromJson({
        'brand_id': 'b1',
        'brand_name': 'صالون',
        'brand_type': 'BEAUTY_CENTER',
        'member_role': 'OWNER',
        'trust_status': 'ACTIVE',
      });
      expect(cap.isTrusted, isTrue);
    },
  );

  testWidgets(
    'AT-22 shows RestrictedView for manager without collab permissions',
    (tester) async {
      final repo = _FakeCollabHubRepository(
        const CollabHubData(
          brandId: 'brand-1',
          brandVersion: 1,
          trustStatus: 'ACTIVE',
          hasCollabAccess: false,
          isOwner: false,
        ),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.byType(RestrictedView), findsOneWidget);
    },
  );

  testWidgets(
    'AT-32 renders trust checklist and request button when NOT_REQUESTED',
    (tester) async {
      final repo = _FakeCollabHubRepository(
        const CollabHubData(
          brandId: 'brand-1',
          brandVersion: 2,
          trustStatus: 'NOT_REQUESTED',
          hasCollabAccess: true,
          isOwner: true,
          checks: [
            BrandTrustCheckItem(checkType: 'PHONE_VERIFIED', result: 'PASS'),
            BrandTrustCheckItem(checkType: 'PORTFOLIO_MIN', result: 'FAIL'),
          ],
        ),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(
        find.text('نشر البراند لا يمنح الوصول المهني تلقائيًا'),
        findsOneWidget,
      );
      expect(find.text('توثيق رقم الهاتف'), findsOneWidget);
      expect(find.text('مستوفى'), findsOneWidget);
      expect(find.text('غير مستوفى'), findsOneWidget);

      await tester.tap(find.text('طلب الوصول المهني'));
      await tester.pumpAndSettle();
      expect(repo.requestCalls, 1);
      expect(find.text('طلبك قيد المراجعة'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-32 shows appeal button when restricted and never self-clears',
    (tester) async {
      var appealed = false;
      final repo = _FakeCollabHubRepository(
        const CollabHubData(
          brandId: 'brand-1',
          brandVersion: 3,
          trustStatus: 'RESTRICTED',
          hasCollabAccess: true,
          isOwner: true,
        ),
      );
      await tester.pumpWidget(_wrap(repo, onOpenAppeal: () => appealed = true));
      await tester.pumpAndSettle();

      expect(find.text('الوصول المهني مقيّد'), findsOneWidget);
      expect(find.text('طلب الوصول المهني'), findsNothing);
      await tester.tap(find.text('تقديم اعتراض'));
      await tester.pumpAndSettle();
      expect(appealed, isTrue);
    },
  );

  testWidgets('AT-53 renders active collaboration hub sections with counts', (
    tester,
  ) async {
    final repo = _FakeCollabHubRepository(
      const CollabHubData(
        brandId: 'brand-1',
        brandVersion: 4,
        trustStatus: 'ACTIVE',
        hasCollabAccess: true,
        isOwner: true,
        canViewDirectory: true,
        canWriteCastings: true,
        canSign: true,
        castingsCount: 3,
        applicationsCount: 7,
        sessionsCount: 2,
      ),
    );
    await tester.pumpWidget(_wrap(repo));
    await tester.pumpAndSettle();

    expect(find.text('الكاستينغ'), findsOneWidget);
    expect(find.text('دليل الموديلز'), findsOneWidget);
    expect(find.text('الطلبات والدعوات'), findsOneWidget);
    expect(find.text('الجلسات والاتفاقات'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });
}
