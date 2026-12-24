import 'package:beauty/features/booking_admin/domain/booking_admin_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'AT-13 AT-14 AT-20 status x permission matrix strictly gates actions',
    () {
      // REQUESTED + BOOKINGS_MANAGE only => no deposit verify or whatsapp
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

      // MARKED_SENT + DEPOSITS_VERIFY only => no booking confirm/cancel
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

      // CONFIRMED + contact view + phone => whatsapp enabled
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
}
