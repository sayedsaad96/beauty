import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/collab_business/castings/data/castings_repository.dart';
import 'package:beauty/features/collab_business/castings/domain/casting_models.dart';
import 'package:beauty/features/collab_business/castings/presentation/business_castings_screen.dart';
import 'package:beauty/features/collab_business/castings/presentation/casting_editor_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCastingsRepo implements CastingsRepository {
  List<BrandCastingItem> items = [
    BrandCastingItem(
      id: 'c-1',
      brandId: 'b-1',
      branchId: 'br-1',
      title: 'جلسة تصوير عرائس',
      description: 'وصف',
      workType: 'عرائس',
      venueType: 'STUDIO',
      venueName: 'استوديو المعادي',
      venueAddressText: 'شارع 9',
      areaId: 'a-1',
      startsAt: DateTime.utc(2026, 12, 30, 10),
      endsAt: DateTime.utc(2026, 12, 30, 13),
      modelSlots: 2,
      compensationType: 'PAID',
      compensationSummary: 'مدفوع',
      visibility: 'PUBLIC_PROFESSIONAL',
      castingStatus: 'PUBLISHED',
      reviewState: 'PENDING',
      revision: 1,
      version: 1,
      occupiedSeats: 2,
      isFilled: true,
    ),
    BrandCastingItem(
      id: 'c-2',
      brandId: 'b-1',
      branchId: 'br-1',
      title: 'كاستينغ تعديل',
      description: 'وصف',
      workType: 'إديتوريال',
      venueType: 'SALON_PREMISES',
      venueName: 'صالون',
      venueAddressText: 'عنوان',
      areaId: 'a-1',
      startsAt: DateTime.utc(2026, 12, 31, 10),
      endsAt: DateTime.utc(2026, 12, 31, 13),
      modelSlots: 1,
      compensationType: 'TFP',
      compensationSummary: 'TFP',
      visibility: 'INVITE_ONLY',
      castingStatus: 'DRAFT',
      reviewState: 'CHANGES_REQUESTED',
      revision: 1,
      version: 2,
      reviewerNote: 'يرجى توضيح مدة الجلسة',
    ),
  ];
  bool cancelled = false;

  @override
  Future<List<BrandCastingItem>> fetchBrandCastings(String brandId) async =>
      items;

  @override
  Future<CastingEditorLookups> fetchEditorLookups(String brandId) async =>
      const CastingEditorLookups(
        branches: [CastingLookupOption(id: 'br-1', name: 'الفرع الرئيسي')],
        areas: [CastingLookupOption(id: 'a-1', name: 'المعادي')],
        resources: [],
      );

  @override
  Future<Result<String, CommandError>> saveOrPublish({
    required CastingDraftPayload payload,
    String? castingId,
    int? expectedVersion,
    required String intentId,
  }) async => const Result.success('DRAFT');

  @override
  Future<Result<String, CommandError>> submitForReview({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('PENDING');

  @override
  Future<Result<String, CommandError>> closeCasting({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('CLOSED');

  @override
  Future<Result<String, CommandError>> cancelCasting({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    cancelled = true;
    return const Result.success('CANCELLED');
  }
}

Widget _app(_FakeCastingsRepo repo, Widget child) => ProviderScope(
  overrides: [castingsRepositoryProvider.overrideWithValue(repo)],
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
    'AT-23 displays pending review, changes requested, filled badge, and cancel confirm',
    (tester) async {
      final repo = _FakeCastingsRepo();
      await tester.pumpWidget(
        _app(repo, const BusinessCastingsScreen(brandId: 'b-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('اكتمل العدد'), findsOneWidget);
      expect(
        find.text(
          'يظهر هذا الكاستينغ للبراند فقط حتى إتمام مراجعة الكاستينغ الأول من فريق السلامة.',
        ),
        findsOneWidget,
      );
      expect(find.text('يرجى توضيح مدة الجلسة'), findsOneWidget);

      await tester.tap(find.text('إلغاء الكاستينغ').first);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'سيؤدي إلغاء الكاستينغ إلى إغلاق جميع الطلبات والدعوات المفتوحة المرتبطة به.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('إلغاء الكاستينغ').last);
      await tester.pumpAndSettle();
      expect(repo.cancelled, isTrue);
    },
  );

  test('AT-23 venue types strictly exclude private homes', () {
    expect(allowedCastingVenueTypes, const [
      'STUDIO',
      'SALON_PREMISES',
      'PROFESSIONAL_VENUE',
    ]);
    expect(allowedCastingVenueTypes.any((v) => v.contains('HOME')), isFalse);
  });

  testWidgets('AT-23 editor stepper exposes only professional venue types', (
    tester,
  ) async {
    final repo = _FakeCastingsRepo();
    await tester.pumpWidget(
      _app(repo, const CastingEditorScreen(brandId: 'b-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('الفكرة والوصف'), findsOneWidget);
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('المكان والوقت'), findsOneWidget);
    expect(find.text('منزل'), findsNothing);
  });
}
