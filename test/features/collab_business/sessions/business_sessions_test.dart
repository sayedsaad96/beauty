import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/collab_business/sessions/presentation/business_session_detail_screen.dart';
import 'package:beauty/features/collab_shared/agreement/data/agreement_repository.dart';
import 'package:beauty/features/collab_shared/agreement/domain/agreement_models.dart';
import 'package:beauty/features/collab_shared/agreement/presentation/agreement_detail_view.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAgreementRepo implements AgreementRepository {
  _FakeAgreementRepo({required this.detail});

  AgreementDetailData detail;

  @override
  Future<List<BusinessSessionSummary>> fetchBrandSessions(
    String brandId,
  ) async => const [];

  @override
  Future<BusinessSessionDetailData> fetchBrandSessionDetail({
    required String brandId,
    required String sessionId,
  }) async => BusinessSessionDetailData(
    summary: BusinessSessionSummary(
      sessionId: sessionId,
      castingId: 'c-1',
      title: 'جلسة صيفية',
      status: 'SCHEDULED',
      startsAt: DateTime.utc(2026, 12, 30, 10),
      endsAt: DateTime.utc(2026, 12, 30, 13),
      occupiedSeats: 2,
      modelSlots: 2,
    ),
    agreements: const [
      SessionAgreementCardItem(
        agreementId: 'ag-1',
        status: 'CONFIRMED',
        version: 1,
      ),
      SessionAgreementCardItem(
        agreementId: 'ag-2',
        status: 'DISPUTED',
        version: 2,
        isDisputedConfirmed: true,
      ),
    ],
    canSign: true,
    canViewFinance: false,
  );

  @override
  Future<AgreementDetailData> fetchAgreementDetail({
    required String agreementId,
    required bool isBrandView,
  }) async => detail;

  @override
  Future<Result<String, CommandError>> approveTerms({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  }) async => const Result.success('READY_TO_CONFIRM');

  @override
  Future<Result<String, CommandError>> confirmAgreement({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  }) async => const Result.success('CONFIRMED');

  @override
  Future<Result<String, CommandError>> cancelAgreement({
    required String agreementId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required String intentId,
  }) async => const Result.success('CANCELLED');

  @override
  Future<Result<String, CommandError>> cancelSession({
    required String sessionId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required String intentId,
  }) async => const Result.success('CANCELLED');

  @override
  Future<Result<String, CommandError>> completeSession({
    required String sessionId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('SESSION_COMPLETED');

  @override
  Future<Result<String, CommandError>> paymentEvent({
    required String agreementId,
    required int expectedVersion,
    required String event,
    String? reasonText,
    required String intentId,
  }) async => const Result.success('MARKED_SENT');

  @override
  Future<Result<String, CommandError>> submitDeliverable({
    required String agreementId,
    required int expectedVersion,
    required String deliverableId,
    required String url,
    required String intentId,
  }) async => const Result.success('LINK_SUBMITTED');

  @override
  Future<Result<String, CommandError>> acknowledgeDeliverable({
    required String agreementId,
    required int expectedVersion,
    required String deliverableId,
    required String decision,
    String? revisionNote,
    required String intentId,
  }) async => const Result.success('RECEIVED');

  @override
  Future<Result<String, CommandError>> openDispute({
    required String agreementId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required bool affectsReviews,
    required bool affectsCapacity,
    required String intentId,
  }) async => const Result.success('OPEN');

  @override
  Future<Result<String, CommandError>> setPhoneShare({
    required String agreementId,
    required int expectedVersion,
    required bool grant,
    required String intentId,
  }) async => const Result.success('OK');

  @override
  Future<Result<String, CommandError>> revealContact({
    required String agreementId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('+201000000000');

  @override
  Future<Result<String, CommandError>> submitCollaborationReview({
    required String agreementId,
    required int expectedVersion,
    required int rating,
    String? comment,
    required String intentId,
  }) async => const Result.success('SUBMITTED_HIDDEN');
}

void main() {
  test('computeTermsDiff reports changed compensation and rights scopes', () {
    final prev = CollaborationTermsDraft(
      startsAt: DateTime.utc(2026, 12, 30, 10),
      endsAt: DateTime.utc(2026, 12, 30, 13),
      venueType: 'STUDIO',
      venueName: 'A',
      venueAddressText: 'Addr',
      compensationType: 'TFP',
    );
    final next = CollaborationTermsDraft(
      startsAt: DateTime.utc(2026, 12, 30, 10),
      endsAt: DateTime.utc(2026, 12, 30, 13),
      venueType: 'STUDIO',
      venueName: 'A',
      venueAddressText: 'Addr',
      compensationType: 'PAID',
      amount: 1500,
    );
    final diffs = computeTermsDiff(prev, next);
    expect(diffs, isNotEmpty);
  });

  testWidgets(
    'AT-26 session detail displays isolated cards and occupancy incl. disputed',
    (tester) async {
      final repo = _FakeAgreementRepo(
        detail: const AgreementDetailData(
          id: 'ag-1',
          sessionId: 's-1',
          castingId: 'c-1',
          brandId: 'b-1',
          modelUserId: 'm-1',
          status: 'READY_TO_CONFIRM',
          version: 1,
          isBrandView: true,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [agreementRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: BusinessSessionDetailScreen(
                brandId: 'b-1',
                sessionId: 's-1',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('المقاعد المشغولة (تشمل المشاركات محل النزاع): 2 من 2'),
        findsOneWidget,
      );
      expect(find.text('اتفاق الموديل #1'), findsOneWidget);
      expect(find.text('اتفاق الموديل #2'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-27 hides financial amounts without COLLAB_FINANCE_ACK and shows honest manual copy',
    (tester) async {
      final repo = _FakeAgreementRepo(
        detail: AgreementDetailData(
          id: 'ag-1',
          sessionId: 's-1',
          castingId: 'c-1',
          brandId: 'b-1',
          modelUserId: 'm-1',
          status: 'READY_TO_CONFIRM',
          version: 1,
          isBrandView: true,
          canViewFinance: false,
          canSign: false,
          activeVersionId: 'v-1',
          versions: [
            AgreementVersionItem(
              id: 'v-1',
              versionNo: 1,
              terms: CollaborationTermsDraft(
                startsAt: DateTime.utc(2026, 12, 30, 10),
                endsAt: DateTime.utc(2026, 12, 30, 13),
                venueType: 'STUDIO',
                venueName: 'A',
                venueAddressText: 'Addr',
                compensationType: 'PAID',
                amount: 2500,
              ),
            ),
          ],
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [agreementRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: AgreementDetailView(
                  agreementId: 'ag-1',
                  isBrandView: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('إقرار يدوي — لا يمثل تحققًا بنكيًا'), findsOneWidget);
      expect(find.textContaining('2500'), findsNothing);
      expect(find.textContaining('18–20'), findsNothing);
      expect(
        find.text(
          'يتطلب تأكيد الاتفاق صلاحية التوقيع (SIGN_COLLABORATION) ورقم هاتف موثّق.',
        ),
        findsOneWidget,
      );
    },
  );
}
