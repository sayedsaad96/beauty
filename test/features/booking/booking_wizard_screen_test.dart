import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/booking/data/booking_repository.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:beauty/features/booking/presentation/booking_wizard_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryDraftStore implements BookingDraftStore {
  BookingDraft? draft;

  @override
  Future<void> clear() async => draft = null;

  @override
  Future<BookingDraft?> read() async => draft;

  @override
  Future<void> save(BookingDraft value) async => draft = value;
}

class _FakeBookingRepo implements BookingRepository {
  _FakeBookingRepo({
    required this.isAuthenticated,
    this.previewTotal = 3500,
    this.slotPlanKind = 'REQUESTED',
  });

  @override
  final bool isAuthenticated;
  num previewTotal;
  String slotPlanKind;
  final List<String> submitIntentIds = [];
  Map<String, dynamic>? lastPayload;

  @override
  Future<BookingCatalogData> fetchCatalog(String brandId) async =>
      const BookingCatalogData(
        brandId: 'b-1',
        brandName: 'سارة للجمال',
        branches: [
          BookingBranchOption(
            id: 'br-1',
            name: 'الزمالك',
            timezone: 'Africa/Cairo',
            acceptsHomeService: true,
            coverageAreas: [
              BookingCoverageOption(
                areaId: 'a-1',
                areaName: 'المعادي',
                travelFeeAmount: 200,
                travelBufferMin: 30,
              ),
            ],
          ),
        ],
        services: [
          BookingServiceOption(
            branchServiceId: 'bs-1',
            branchId: 'br-1',
            name: 'مكياج عروس',
            priceAmount: 3500,
            durationMin: 120,
            locationModes: ['IN_BRANCH', 'CLIENT_HOME'],
            requiresApproval: true,
            depositMode: 'FIXED',
            depositValue: 500,
            maxQuantity: 3,
          ),
        ],
      );

  @override
  Future<Result<BookingPreviewResult, CommandError>> preview({
    required String branchId,
    required String dateIso,
    required String locationMode,
    String? clientAreaId,
    required List<BookingSelectedItem> items,
    String? attributionToken,
    required String intentId,
  }) async => Result.success(
    BookingPreviewResult(
      branchTimezone: 'Africa/Cairo',
      slots: [
        BookingPreviewSlot(
          startAtUtc: '2026-12-30T10:00:00Z',
          endAtUtc: '2026-12-30T12:00:00Z',
          planKind: slotPlanKind,
          items: const [],
        ),
      ],
      quote: BookingPreviewQuote(
        quoteHash:
            '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        currency: 'EGP',
        subtotal: previewTotal,
        travelFee: 0,
        total: previewTotal,
        depositTotal: 500,
        requiresApproval: true,
      ),
    ),
  );

  @override
  Future<Result<BookingSubmitResult, CommandError>> submitBooking({
    required String branchId,
    required List<BookingSelectedItem> items,
    required String locationMode,
    String? clientAreaId,
    required String startAtUtc,
    required String planKind,
    required String quoteHash,
    String? addressText,
    String? addressNotes,
    String? attributionToken,
    String? rebookSourceType,
    String? rebookSourceId,
    required String intentId,
  }) async {
    submitIntentIds.add(intentId);
    lastPayload = {
      'branch_id': branchId,
      'location_mode': locationMode,
      'start_at_utc': startAtUtc,
      'plan_kind': planKind,
      'quote_hash': quoteHash,
    };
    return const Result.success(
      BookingSubmitResult(bookingId: 'bk-1', bookingStatus: 'REQUESTED'),
    );
  }
}

Widget _wrap({
  required _FakeBookingRepo repo,
  required _InMemoryDraftStore store,
  ValueChanged<String>? onRequireSignIn,
  DateTime Function()? clock,
}) => ProviderScope(
  overrides: [
    bookingRepositoryProvider.overrideWithValue(repo),
    bookingDraftStoreProvider.overrideWithValue(store),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: BookingWizardScreen(
      brandId: 'b-1',
      initialBranchId: 'br-1',
      initialServiceId: 'bs-1',
      onRequireSignIn: onRequireSignIn,
      clock: clock,
    ),
  ),
);

void main() {
  testWidgets(
    'AT-09 AT-12 sequential alternative requires explicit acceptance and guest saves draft',
    (tester) async {
      final repo = _FakeBookingRepo(
        isAuthenticated: false,
        slotPlanKind: 'SEQUENTIAL_ALTERNATIVE',
      );
      final store = _InMemoryDraftStore();
      String? signInTarget;
      await tester.pumpWidget(
        _wrap(
          repo: repo,
          store: store,
          onRequireSignIn: (t) => signInTarget = t,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض الأوقات المتاحة'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('2026-12-30T10:00:00Z'));
      await tester.pumpAndSettle();
      expect(find.textContaining('متتابعة'), findsOneWidget);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('الدفع يتم خارج التطبيق'), findsOneWidget);
      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();

      expect(signInTarget, '/book/b-1');
      expect(store.draft, isNotNull);
    },
  );

  testWidgets(
    'AT-01 restored draft flags price change and submits without origin field',
    (tester) async {
      final repo = _FakeBookingRepo(isAuthenticated: true, previewTotal: 4000);
      final store = _InMemoryDraftStore()
        ..draft = BookingDraft(
          intentId: 'draft-intent-7',
          expiresAt: DateTime.utc(2026, 12, 24, 15),
          brandId: 'b-1',
          branchId: 'br-1',
          items: const [
            BookingSelectedItem(branchServiceId: 'bs-1', quantity: 1),
          ],
          locationMode: 'IN_BRANCH',
          dateIso: '2026-12-30',
          selectedSlot: const BookingPreviewSlot(
            startAtUtc: '2026-12-30T10:00:00Z',
            endAtUtc: '2026-12-30T12:00:00Z',
            planKind: 'REQUESTED',
            items: [],
          ),
          quoteHash: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          expectedTotal: 3500,
        );
      await tester.pumpWidget(
        _wrap(
          repo: repo,
          store: store,
          clock: () => DateTime.utc(2026, 12, 24, 14),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'تغيّر السعر منذ اختيارك الموعد. راجعي السعر الجديد للمتابعة.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('قبول السعر الجديد'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();

      expect(repo.submitIntentIds, ['draft-intent-7']);
      expect(repo.lastPayload!.containsKey('origin'), isFalse);
      expect(find.text('تم إرسال طلب الحجز بنجاح'), findsWidgets);
    },
  );
}
