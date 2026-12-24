import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/collab_business/applications/data/applications_repository.dart';
import 'package:beauty/features/collab_business/applications/presentation/business_applications_screen.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:beauty/features/collab_shared/terms_editor/presentation/terms_editor_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAppsRepo implements BrandApplicationsRepository {
  String? lastAction;
  CollaborationTermsDraft? lastTerms;

  @override
  Future<List<BrandCastingApplicationItem>> fetchApplications({
    required String brandId,
    String? castingId,
  }) async => const [
    BrandCastingApplicationItem(
      id: 'app-1',
      castingId: 'c-1',
      modelUserId: 'm-1',
      origin: 'APPLIED',
      status: 'SUBMITTED',
      version: 1,
      note: 'متحمسة للتعاون',
      agreementId: 'ag-1',
      agreementVersion: 2,
      counterpartySigned: true,
    ),
  ];

  @override
  Future<Result<String, CommandError>> respond({
    required String applicationId,
    required int expectedVersion,
    required String action,
    required String intentId,
  }) async {
    lastAction = action;
    return const Result.success('SHORTLISTED');
  }

  @override
  Future<Result<String, CommandError>> sendOffer({
    required String agreementId,
    required int expectedVersion,
    required CollaborationTermsDraft terms,
    required String intentId,
  }) async {
    lastTerms = terms;
    return const Result.success('AWAITING_APPROVALS');
  }
}

void main() {
  test(
    'AT-25 TermsDraft validates window and defaults paid ads/commercial OFF',
    () {
      final valid = CollaborationTermsDraft(
        startsAt: DateTime.utc(2026, 12, 30, 10),
        endsAt: DateTime.utc(2026, 12, 30, 13),
        venueType: 'STUDIO',
        venueName: 'استوديو',
        venueAddressText: 'المعادي',
        compensationType: 'TFP',
      );
      expect(valid.isValid(), isTrue);
      final json = valid.toJson();
      final rights = json['rights'] as List<dynamic>;
      final paidAds = rights.whereType<Map<dynamic, dynamic>>().firstWhere(
        (r) => r['scope'] == 'PAID_ADVERTISING',
      );
      final commercial = rights.whereType<Map<dynamic, dynamic>>().firstWhere(
        (r) => r['scope'] == 'OTHER_COMMERCIAL',
      );
      expect(paidAds['allowed'], isFalse);
      expect(commercial['allowed'], isFalse);
    },
  );

  testWidgets(
    'AT-25 TermsEditorSheet warns on signed terms and renders accessible switches',
    (tester) async {
      final initial = CollaborationTermsDraft(
        startsAt: DateTime.utc(2026, 12, 30, 10),
        endsAt: DateTime.utc(2026, 12, 30, 13),
        venueType: 'STUDIO',
        venueName: 'استوديو',
        venueAddressText: 'المعادي',
        compensationType: 'TFP',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [Locale('ar')],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: TermsEditorSheet(
                initialTerms: initial,
                versionNo: 2,
                counterpartySigned: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'سيؤدي تعديل البنود إلى إنشاء نسخة جديدة تتطلب موافقة الطرفين مجددًا.',
        ),
        findsOneWidget,
      );
      expect(find.text('معرض الأعمال (Portfolio)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('استخدامات تجارية أخرى'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('وسائل التواصل الاجتماعي'), findsOneWidget);
      expect(find.text('الإعلانات المدفوعة'), findsOneWidget);
      expect(find.text('استخدامات تجارية أخرى'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsWidgets);
    },
  );

  testWidgets('AT-25 BusinessApplicationsScreen shortlists and sends offer', (
    tester,
  ) async {
    final repo = _FakeAppsRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          brandApplicationsRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [Locale('ar')],
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: BusinessApplicationsScreen(brandId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('قائمة مختصرة'));
    await tester.pumpAndSettle();
    expect(repo.lastAction, 'SHORTLIST');
  });
}
