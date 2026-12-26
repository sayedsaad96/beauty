import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/format/money.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/booking_admin/data/booking_admin_repository.dart';
import 'package:beauty/features/booking_admin/domain/booking_admin_models.dart';
import 'package:beauty/features/booking_admin/presentation/business_booking_detail_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBookingAdminRepo implements BookingAdminRepository {
  _FakeBookingAdminRepo(this.detail, {this.nextDetail, this.depositError});

  BusinessBookingDetail detail;
  final BusinessBookingDetail? nextDetail;
  final CommandError? depositError;
  final List<String> refundEvents = [];
  final List<String?> refundDisputeIds = [];

  @override
  Future<List<BusinessBookingSummary>> fetchBookings(
    String brandId, {
    String? status,
    String? origin,
    String? branchId,
  }) async => const [];

  @override
  Future<BusinessBookingDetail?> fetchDetail(
    String brandId,
    String bookingId,
  ) async => detail;

  @override
  Future<Result<String, CommandError>> confirm({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('CONFIRMED');

  @override
  Future<Result<String, CommandError>> reject({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  }) async => const Result.success('REJECTED');

  @override
  Future<Result<String, CommandError>> cancel({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  }) async => const Result.success('CANCELLED_BY_BUSINESS');

  @override
  Future<Result<String, CommandError>> complete({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('COMPLETED');

  @override
  Future<Result<String, CommandError>> markNoShow({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('NO_SHOW');

  @override
  Future<Result<String, CommandError>> depositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    required String intentId,
  }) async {
    if (depositError != null) {
      if (nextDetail != null) detail = nextDetail!;
      return Result.failure(depositError!);
    }
    return Result.success(event);
  }

  @override
  Future<Result<String, CommandError>> refundEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    String? disputeId,
    required String intentId,
  }) async {
    refundEvents.add(event);
    refundDisputeIds.add(disputeId);
    return Result.success(event);
  }
}

Map<String, dynamic> _adminBookingRow({
  String bookingStatus = 'AWAITING_DEPOSIT',
}) => {
  'id': 'bk-1',
  'code': 'B-1',
  'branch_id': 'bh',
  'booking_status': bookingStatus,
  'booking_origin': 'MARKETPLACE_DISCOVERY',
  'customer_relationship': 'NEW',
  'location_mode': 'IN_BRANCH',
  'scheduled_start_at': '2026-12-30T10:00:00Z',
  'scheduled_end_at': '2026-12-30T12:00:00Z',
  'total_snapshot': 3000,
  'version': 2,
};

void main() {
  test(
    'AT-13 AT-14 AT-20 status x permission matrix strictly gates actions',
    () {
      final requestedManage = allowedBusinessBookingActions(
        bookingStatus: 'REQUESTED',
        depositStatus: 'REQUIRED',
        canManageBookings: true,
        canVerifyDeposits: false,
        canViewContact: false,
        hasCustomerPhone: true,
      );
      expect(requestedManage, contains(BookingAdminAction.confirm));
      expect(requestedManage, contains(BookingAdminAction.reject));
      expect(
        requestedManage,
        isNot(contains(BookingAdminAction.verifyDeposit)),
      );
      expect(
        requestedManage,
        isNot(contains(BookingAdminAction.whatsappReminder)),
      );

      final depositOnly = allowedBusinessBookingActions(
        bookingStatus: 'AWAITING_DEPOSIT',
        depositStatus: 'MARKED_SENT',
        canManageBookings: false,
        canVerifyDeposits: true,
        canViewContact: false,
        hasCustomerPhone: true,
      );
      expect(depositOnly, contains(BookingAdminAction.verifyDeposit));
      expect(depositOnly, contains(BookingAdminAction.markDepositFailed));
      expect(depositOnly, isNot(contains(BookingAdminAction.confirm)));

      final confirmedFull = allowedBusinessBookingActions(
        bookingStatus: 'CONFIRMED',
        depositStatus: 'VERIFIED_MANUALLY',
        canManageBookings: true,
        canVerifyDeposits: true,
        canViewContact: true,
        hasCustomerPhone: true,
      );
      expect(confirmedFull, contains(BookingAdminAction.complete));
      expect(confirmedFull, contains(BookingAdminAction.markNoShow));
      expect(confirmedFull, contains(BookingAdminAction.whatsappReminder));
      // Non-refundable confirmed booking cannot start refund.
      expect(
        confirmedFull,
        isNot(contains(BookingAdminAction.markRefundPending)),
      );

      // REQUIRED deposit cannot be marked failed before MARKED_SENT.
      final awaitingRequired = allowedBusinessBookingActions(
        bookingStatus: 'AWAITING_DEPOSIT',
        depositStatus: 'REQUIRED',
        canManageBookings: true,
        canVerifyDeposits: true,
        canViewContact: false,
        hasCustomerPhone: false,
      );
      expect(awaitingRequired, contains(BookingAdminAction.verifyDeposit));
      expect(
        awaitingRequired,
        isNot(contains(BookingAdminAction.markDepositFailed)),
      );
      expect(awaitingRequired, isNot(contains(BookingAdminAction.confirm)));

      // Refundable cancellation allows markRefundPending; non-refundable does not.
      final refundableCancel = allowedBusinessBookingActions(
        bookingStatus: 'CANCELLED_BY_BUSINESS',
        depositStatus: 'VERIFIED_MANUALLY',
        canManageBookings: false,
        canVerifyDeposits: true,
        canViewContact: false,
        hasCustomerPhone: false,
        isRefundableCancellation: true,
      );
      expect(refundableCancel, contains(BookingAdminAction.markRefundPending));
      final nonRefundableCancel = allowedBusinessBookingActions(
        bookingStatus: 'CANCELLED_BY_CLIENT',
        depositStatus: 'VERIFIED_MANUALLY',
        canManageBookings: false,
        canVerifyDeposits: true,
        canViewContact: false,
        hasCustomerPhone: false,
        isRefundableCancellation: false,
      );
      expect(
        nonRefundableCancel,
        isNot(contains(BookingAdminAction.markRefundPending)),
      );

      // Resolved REFUND_DUE dispute enables markRefundPending.
      final disputeRefund = allowedBusinessBookingActions(
        bookingStatus: 'COMPLETED',
        depositStatus: 'FAILED_OR_DISPUTED',
        canManageBookings: false,
        canVerifyDeposits: true,
        canViewContact: false,
        hasCustomerPhone: false,
        hasResolvedRefundDispute: true,
      );
      expect(disputeRefund, contains(BookingAdminAction.markRefundPending));
    },
  );

  test('buildBusinessBookingDetail reads deposit snapshot for DEPOSITS_VERIFY and fails closed when missing', () {
    for (final status in [
      'REQUIRED',
      'MARKED_SENT',
      'VERIFIED_MANUALLY',
      'REFUND_PENDING',
      'REFUNDED',
    ]) {
      final d = buildBusinessBookingDetail(
        brandId: 'br',
        bookingRow: _adminBookingRow(),
        permissions: const {'DEPOSITS_VERIFY'},
        depositRow: {
          'deposit_status': status,
          'amount_snapshot': 500,
          'instructions_snapshot': 'تعليمات',
          'payment_reference': 'REF-1',
        },
      );
      expect(d.depositStatus, status);
      expect(d.depositAmountSnapshot, 500);
      expect(d.paymentReference, 'REF-1');
    }

    expect(
      () => buildBusinessBookingDetail(
        brandId: 'br',
        bookingRow: _adminBookingRow(),
        permissions: const {'DEPOSITS_VERIFY'},
        depositRow: null,
      ),
      throwsStateError,
    );

    final withoutDepositPerm = buildBusinessBookingDetail(
      brandId: 'br',
      bookingRow: _adminBookingRow(),
      permissions: const {'BOOKINGS_MANAGE'},
    );
    expect(withoutDepositPerm.depositStatus, 'NOT_REQUIRED');
    expect(withoutDepositPerm.depositAmountSnapshot, 0);
  });

  testWidgets(
    'BusinessBookingDetailScreen exposes refund buttons and invokes refundEvent',
    (tester) async {
      final pendingRepo = _FakeBookingAdminRepo(
        BusinessBookingDetail(
          id: 'bk-1',
          code: 'B-1',
          brandId: 'br',
          branchId: 'bh',
          bookingStatus: 'CANCELLED_BY_BUSINESS',
          depositStatus: 'VERIFIED_MANUALLY',
          depositAmountSnapshot: 500,
          paymentReference: 'REF-42',
          refundEligibleOnCancel: true,
          bookingOrigin: 'MARKETPLACE_DISCOVERY',
          customerRelationship: 'NEW',
          locationMode: 'IN_BRANCH',
          scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
          scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
          totalSnapshot: 3000,
          version: 3,
          canManageBookings: false,
          canVerifyDeposits: true,
          canViewContact: false,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bookingAdminRepositoryProvider.overrideWithValue(pendingRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BusinessBookingDetailScreen(
              brandId: 'br',
              bookingId: 'bk-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(formatEgp(500 * 100)), findsOneWidget);
      expect(find.text('REF-42'), findsOneWidget);
      await tester.tap(find.text('بدء استرداد العربون'));
      await tester.pumpAndSettle();
      expect(pendingRepo.refundEvents, ['REFUND_PENDING']);

      final refundedRepo = _FakeBookingAdminRepo(
        BusinessBookingDetail(
          id: 'bk-2',
          code: 'B-2',
          brandId: 'br',
          branchId: 'bh',
          bookingStatus: 'CANCELLED_BY_BUSINESS',
          depositStatus: 'REFUND_PENDING',
          depositAmountSnapshot: 500,
          bookingOrigin: 'MARKETPLACE_DISCOVERY',
          customerRelationship: 'NEW',
          locationMode: 'IN_BRANCH',
          scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
          scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
          totalSnapshot: 3000,
          version: 4,
          canManageBookings: false,
          canVerifyDeposits: true,
          canViewContact: false,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('refunded-case'),
          overrides: [
            bookingAdminRepositoryProvider.overrideWithValue(refundedRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BusinessBookingDetailScreen(
              brandId: 'br',
              bookingId: 'bk-2',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد إرسال الاسترداد'));
      await tester.pumpAndSettle();
      expect(refundedRepo.refundEvents, ['REFUNDED']);
    },
  );

  test('FR-S11 home address only visible after CONFIRMED', () {
    final pending = BusinessBookingDetail(
      id: 'b1',
      code: 'B-1',
      brandId: 'br',
      branchId: 'bh',
      bookingStatus: 'REQUESTED',
      depositStatus: 'NOT_REQUIRED',
      bookingOrigin: 'MARKETPLACE_DISCOVERY',
      customerRelationship: 'NEW',
      locationMode: 'CLIENT_HOME',
      scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
      scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
      totalSnapshot: 3000,
      version: 1,
      addressText: 'شارع 9 المعادي',
      canManageBookings: true,
      canVerifyDeposits: false,
      canViewContact: true,
    );
    expect(pending.showHomeAddress, isFalse);

    final confirmed = BusinessBookingDetail(
      id: 'b1',
      code: 'B-1',
      brandId: 'br',
      branchId: 'bh',
      bookingStatus: 'CONFIRMED',
      depositStatus: 'NOT_REQUIRED',
      bookingOrigin: 'MARKETPLACE_DISCOVERY',
      customerRelationship: 'NEW',
      locationMode: 'CLIENT_HOME',
      scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
      scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
      totalSnapshot: 3000,
      version: 2,
      addressText: 'شارع 9 المعادي',
      canManageBookings: true,
      canVerifyDeposits: false,
      canViewContact: true,
    );
    expect(confirmed.showHomeAddress, isTrue);
  });

  testWidgets(
    'late deposit confirmation returning HOLD_EXPIRED reloads booking and explains REBOOK_OR_REFUND',
    (tester) async {
      final repo = _FakeBookingAdminRepo(
        BusinessBookingDetail(
          id: 'bk-late',
          code: 'B-LATE',
          brandId: 'br',
          branchId: 'bh',
          bookingStatus: 'AWAITING_DEPOSIT',
          depositStatus: 'MARKED_SENT',
          depositAmountSnapshot: 500,
          bookingOrigin: 'MARKETPLACE_DISCOVERY',
          customerRelationship: 'NEW',
          locationMode: 'IN_BRANCH',
          scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
          scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
          totalSnapshot: 3000,
          version: 3,
          canManageBookings: false,
          canVerifyDeposits: true,
          canViewContact: false,
        ),
        nextDetail: BusinessBookingDetail(
          id: 'bk-late',
          code: 'B-LATE',
          brandId: 'br',
          branchId: 'bh',
          bookingStatus: 'EXPIRED',
          depositStatus: 'VERIFIED_MANUALLY',
          depositAmountSnapshot: 500,
          bookingOrigin: 'MARKETPLACE_DISCOVERY',
          customerRelationship: 'NEW',
          locationMode: 'IN_BRANCH',
          scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
          scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
          totalSnapshot: 3000,
          version: 4,
          canManageBookings: false,
          canVerifyDeposits: true,
          canViewContact: false,
        ),
        depositError: const CommandError(
          code: 'HOLD_EXPIRED',
          messageKey: 'HOLD_EXPIRED',
          retryable: false,
          nextAction: 'REBOOK_OR_REFUND',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [bookingAdminRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BusinessBookingDetailScreen(
              brandId: 'br',
              bookingId: 'bk-late',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد استلام العربون يدوياً'));
      await tester.pumpAndSettle();

      expect(find.text('EXPIRED'), findsOneWidget);
      expect(
        find.textContaining('انتهت مهلة الاحتفاظ بالموعد'),
        findsOneWidget,
      );
      expect(find.text('تأكيد استلام العربون يدوياً'), findsNothing);
    },
  );
}
