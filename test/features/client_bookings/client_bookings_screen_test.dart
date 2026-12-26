import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/format/money.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:beauty/features/client_bookings/data/client_bookings_repository.dart';
import 'package:beauty/features/client_bookings/domain/client_booking_models.dart';
import 'package:beauty/features/client_bookings/presentation/client_booking_detail_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeClientBookingsRepo implements ClientBookingsRepository {
  _FakeClientBookingsRepo({
    this.detail,
    this.failReschedule = false,
    this.detailError,
  });

  final ClientBookingDetail? detail;
  final bool failReschedule;
  final Object? detailError;
  final List<BookingPreviewSlot> rescheduleSlots = const [
    BookingPreviewSlot(
      startAtUtc: '2026-12-31T10:00:00Z',
      endAtUtc: '2026-12-31T12:00:00Z',
      planKind: 'REQUESTED',
      items: [],
    ),
  ];
  String? lastDepositEvent;
  String? lastRefundBookingId;
  String? lastRescheduleUtc;

  @override
  bool get isAuthenticated => true;

  @override
  Future<List<ClientBookingSummary>> fetchMyBookings() async => const [];

  @override
  Future<ClientBookingDetail?> fetchBookingDetail(String bookingId) async {
    if (detailError != null) throw detailError!;
    return detail;
  }

  @override
  Future<List<BookingPreviewSlot>> fetchRescheduleSlots({
    required ClientBookingDetail detail,
    required String dateIso,
  }) async => rescheduleSlots;

  @override
  Future<Result<String, CommandError>> sendDepositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    String? reference,
    required String intentId,
  }) async {
    lastDepositEvent = event;
    return const Result.success('MARKED_SENT');
  }

  @override
  Future<Result<String, CommandError>> acknowledgeRefund({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    lastRefundBookingId = bookingId;
    return const Result.success('REFUNDED');
  }

  @override
  Future<Result<String, CommandError>> reschedule({
    required String bookingId,
    required int expectedVersion,
    required String startAtUtc,
    required String intentId,
  }) async {
    lastRescheduleUtc = startAtUtc;
    return failReschedule
        ? const Result.failure(
            CommandError(
              code: 'RESOURCE_CONFLICT',
              messageKey: 'RESOURCE_CONFLICT',
              retryable: false,
            ),
          )
        : const Result.success('CONFIRMED');
  }

  @override
  Future<Result<String, CommandError>> cancel({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('CANCELLED_BY_CLIENT');

  @override
  Future<Result<String, CommandError>> acknowledgeCompletion({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('COMPLETED');

  @override
  Future<Result<String, CommandError>> reportDispute({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  }) async => const Result.success('DISPUTED');
}

Map<String, dynamic> _bookingRow({String bookingStatus = 'AWAITING_DEPOSIT'}) =>
    {
      'id': 'bk-1',
      'code': 'B-101',
      'brand_id': 'b-1',
      'branch_id': 'br-1',
      'booking_status': bookingStatus,
      'location_mode': 'IN_BRANCH',
      'scheduled_start_at': '2026-12-30T10:00:00Z',
      'scheduled_end_at': '2026-12-30T12:00:00Z',
      'subtotal_snapshot': 3000,
      'travel_fee_snapshot': 0,
      'total_snapshot': 3000,
      'currency': 'EGP',
      'version': 2,
    };

void main() {
  test('AT-13 every canonical booking and deposit status has an Arabic explainer without bank claims', () {
    for (final status in allCanonicalBookingStatuses) {
      final text = bookingStatusExplainerAr(status);
      expect(text.trim(), isNotEmpty);
      expect(text, isNot(contains('بنك')));
    }
    for (final status in allCanonicalDepositStatuses) {
      final text = depositStatusExplainerAr(status);
      expect(text.trim(), isNotEmpty);
      expect(text, isNot(contains('بنك')));
    }
  });

  test('buildClientBookingDetail reads immutable deposit snapshot across full lifecycle and fails closed when missing', () {
    final itemRows = [
      {
        'id': 'i-1',
        'quantity': 1,
        'service_snapshot': {'service_name': 'مكياج عروس'},
        'unit_price_snapshot': 3000,
        'duration_snapshot': 120,
      },
    ];

    // New booking with REQUIRED deposit and zero events.
    final requiredDetail = buildClientBookingDetail(
      bookingRow: _bookingRow(),
      itemRows: itemRows,
      depositRow: {
        'deposit_status': 'REQUIRED',
        'amount_snapshot': 500,
        'instructions_snapshot': 'تحويل فودافون كاش الأصلي',
        'payment_reference': null,
      },
    );
    expect(requiredDetail.depositStatus, 'REQUIRED');
    expect(requiredDetail.depositAmountSnapshot, 500);
    expect(requiredDetail.depositInstructions, 'تحويل فودافون كاش الأصلي');
    expect(requiredDetail.items.single.name, 'مكياج عروس');
    expect(requiredDetail.canMarkDepositSent, isTrue);
    expect(requiredDetail.canAcknowledgeRefund, isFalse);

    // Lifecycle states & canMarkDepositSent gating.
    for (final status in [
      'MARKED_SENT',
      'VERIFIED_MANUALLY',
      'REFUND_PENDING',
      'REFUNDED',
    ]) {
      final detail = buildClientBookingDetail(
        bookingRow: _bookingRow(
          bookingStatus: status == 'VERIFIED_MANUALLY'
              ? 'CONFIRMED'
              : status == 'REFUND_PENDING' || status == 'REFUNDED'
              ? 'CANCELLED_BY_BUSINESS'
              : 'AWAITING_DEPOSIT',
        ),
        itemRows: itemRows,
        depositRow: {
          'deposit_status': status,
          'amount_snapshot': 500,
          'instructions_snapshot': 'تحويل فودافون كاش الأصلي',
          'payment_reference': 'REF-77',
        },
      );
      expect(detail.depositStatus, status);
      expect(detail.depositInstructions, 'تحويل فودافون كاش الأصلي');
      expect(detail.paymentReference, 'REF-77');
      expect(detail.canMarkDepositSent, isFalse);
      expect(detail.canAcknowledgeRefund, status == 'REFUND_PENDING');
    }

    // Booking not in AWAITING_DEPOSIT cannot mark deposit sent.
    for (final bookingStatus in ['REQUESTED', 'CONFIRMED', 'EXPIRED']) {
      final detail = buildClientBookingDetail(
        bookingRow: _bookingRow(bookingStatus: bookingStatus),
        itemRows: itemRows,
        depositRow: {
          'deposit_status': 'REQUIRED',
          'amount_snapshot': 500,
          'instructions_snapshot': 'تعليمات',
        },
      );
      expect(detail.canMarkDepositSent, isFalse);
    }

    // Missing deposit row fails closed instead of defaulting to NOT_REQUIRED.
    expect(
      () => buildClientBookingDetail(
        bookingRow: _bookingRow(),
        itemRows: itemRows,
        depositRow: null,
      ),
      throwsStateError,
    );
    expect(
      () => buildClientBookingSummaries(
        bookingRows: [_bookingRow()],
        depositRows: const [],
      ),
      throwsStateError,
    );
  });

  testWidgets(
    'AT-14 AT-16 renders snapshot deposit amount/instructions, sends MARKED_SENT, hides expired instructions live, and uses branch-time reschedule slots',
    (tester) async {
      await initializeTimeFormatting();
      final repo = _FakeClientBookingsRepo(
        failReschedule: true,
        detail: ClientBookingDetail(
          id: 'bk-1',
          code: 'B-101',
          brandId: 'b-1',
          branchId: 'br-1',
          bookingStatus: 'AWAITING_DEPOSIT',
          depositStatus: 'REQUIRED',
          depositAmountSnapshot: 500,
          depositInstructions: 'تحويل إنستاباي على الحساب الأصلي',
          depositHoldExpiresAt: DateTime.utc(2026, 12, 26, 10, 5),
          locationMode: 'IN_BRANCH',
          scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
          scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
          subtotalSnapshot: 3000,
          travelFeeSnapshot: 0,
          totalSnapshot: 3000,
          currency: 'EGP',
          version: 2,
          items: const [
            ClientBookingLineItem(
              id: 'i-1',
              name: 'مكياج عروس',
              quantity: 1,
              unitPriceSnapshot: 3000,
              durationSnapshot: 120,
              branchServiceId: 'bs-1',
            ),
          ],
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clientBookingsRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ClientBookingDetailScreen(
              bookingId: 'bk-1',
              clock: () => DateTime.utc(2026, 12, 26, 10),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining(formatEgp(500 * 100)), findsOneWidget);
      expect(find.text('تحويل إنستاباي على الحساب الأصلي'), findsOneWidget);
      await tester.tap(find.text('أرسلت العربون'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'REF-99');
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(repo.lastDepositEvent, 'MARKED_SENT');

      await tester.pumpAndSettle(const Duration(seconds: 4));
      final rescheduleBtn = find.text('إعادة جدولة');
      await tester.ensureVisible(rescheduleBtn);
      await tester.tap(rescheduleBtn);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('يُحتفظ بالموعد الأصلي حتى تأكيد الجديد'),
        findsOneWidget,
      );
      // No manual UTC text field in reschedule dialog.
      expect(find.text('UTC'), findsNothing);
      expect(find.byType(ChoiceChip), findsOneWidget);
      await tester.tap(find.byType(ChoiceChip));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(repo.lastRescheduleUtc, '2026-12-31T10:00:00Z');
      expect(find.textContaining('تم الاحتفاظ بموعدك الأصلي'), findsOneWidget);

      // Expired hold hides instructions and mark-sent CTA even before status sweep.
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('expired-hold'),
          overrides: [clientBookingsRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ClientBookingDetailScreen(
              bookingId: 'bk-1',
              clock: () => DateTime.utc(2026, 12, 26, 10, 6),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('تحويل إنستاباي على الحساب الأصلي'), findsNothing);
      expect(find.text('أرسلت العربون'), findsNothing);
      expect(find.textContaining('انتهت مهلة تحويل العربون'), findsOneWidget);

      // Live timer expiry while screen stays open hides instructions & button.
      var nowUtc = DateTime.utc(2026, 12, 26, 10, 4, 58);
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('live-expiry'),
          overrides: [clientBookingsRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ClientBookingDetailScreen(
              bookingId: 'bk-1',
              clock: () => nowUtc,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('تحويل إنستاباي على الحساب الأصلي'), findsOneWidget);
      expect(find.text('أرسلت العربون'), findsOneWidget);

      nowUtc = DateTime.utc(2026, 12, 26, 10, 5, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('تحويل إنستاباي على الحساب الأصلي'), findsNothing);
      expect(find.text('أرسلت العربون'), findsNothing);
      expect(find.textContaining('انتهت مهلة تحويل العربون'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-13 REFUND_PENDING lets client acknowledge refund and network failure shows error view instead of NOT_REQUIRED',
    (tester) async {
      final refundRepo = _FakeClientBookingsRepo(
        detail: ClientBookingDetail(
          id: 'bk-refund',
          code: 'B-202',
          brandId: 'b-1',
          branchId: 'br-1',
          bookingStatus: 'CANCELLED_BY_BUSINESS',
          depositStatus: 'REFUND_PENDING',
          depositAmountSnapshot: 500,
          locationMode: 'IN_BRANCH',
          scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
          scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
          subtotalSnapshot: 3000,
          travelFeeSnapshot: 0,
          totalSnapshot: 3000,
          currency: 'EGP',
          version: 4,
          items: const [],
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clientBookingsRepositoryProvider.overrideWithValue(refundRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ClientBookingDetailScreen(bookingId: 'bk-refund'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('تأكيد استلام الاسترداد'));
      await tester.pumpAndSettle();
      expect(refundRepo.lastRefundBookingId, 'bk-refund');

      final failingRepo = _FakeClientBookingsRepo(
        detailError: StateError('network down'),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('error-case'),
          overrides: [
            clientBookingsRepositoryProvider.overrideWithValue(failingRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ClientBookingDetailScreen(bookingId: 'bk-err'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('تعذّر التحميل'), findsOneWidget);
      expect(find.text('هذا الحجز لا يتطلب دفع عربون.'), findsNothing);
    },
  );
}
