enum BookingAdminAction {
  confirm,
  reject,
  verifyDeposit,
  markDepositFailed,
  markRefundPending,
  markRefunded,
  reschedule,
  cancel,
  complete,
  markNoShow,
  reportDispute,
  whatsappReminder,
}

/// Pure table-driven visibility helper matching state-machines §A × permissions
/// and server transition guards (m3_06, m3_07).
Set<BookingAdminAction> allowedBusinessBookingActions({
  required String bookingStatus,
  required String depositStatus,
  required bool canManageBookings,
  required bool canVerifyDeposits,
  required bool canViewContact,
  required bool hasCustomerPhone,
  bool isRefundableCancellation = false,
  bool hasResolvedRefundDispute = false,
}) {
  final actions = <BookingAdminAction>{};
  if (canManageBookings) {
    if (bookingStatus == 'REQUESTED') {
      actions.add(BookingAdminAction.confirm);
      actions.add(BookingAdminAction.reject);
      actions.add(BookingAdminAction.cancel);
    } else if (bookingStatus == 'AWAITING_DEPOSIT') {
      actions.add(BookingAdminAction.reschedule);
      actions.add(BookingAdminAction.cancel);
    } else if (bookingStatus == 'CONFIRMED') {
      actions.add(BookingAdminAction.reschedule);
      actions.add(BookingAdminAction.cancel);
      actions.add(BookingAdminAction.complete);
      actions.add(BookingAdminAction.markNoShow);
      actions.add(BookingAdminAction.reportDispute);
    } else if (bookingStatus == 'COMPLETED' || bookingStatus == 'NO_SHOW') {
      actions.add(BookingAdminAction.reportDispute);
    }
  }
  if (canVerifyDeposits) {
    if (bookingStatus == 'AWAITING_DEPOSIT' &&
        (depositStatus == 'REQUIRED' ||
            depositStatus == 'INSTRUCTIONS_SHOWN' ||
            depositStatus == 'MARKED_SENT')) {
      actions.add(BookingAdminAction.verifyDeposit);
    }
    if (depositStatus == 'MARKED_SENT') {
      actions.add(BookingAdminAction.markDepositFailed);
    } else if ((depositStatus == 'VERIFIED_MANUALLY' ||
            depositStatus == 'FAILED_OR_DISPUTED') &&
        (isRefundableCancellation || hasResolvedRefundDispute)) {
      actions.add(BookingAdminAction.markRefundPending);
    } else if (depositStatus == 'REFUND_PENDING') {
      actions.add(BookingAdminAction.markRefunded);
    }
  }
  if (canViewContact && hasCustomerPhone) {
    actions.add(BookingAdminAction.whatsappReminder);
  }
  return actions;
}

class BusinessBookingSummary {
  const BusinessBookingSummary({
    required this.id,
    required this.code,
    required this.brandId,
    required this.branchId,
    required this.bookingStatus,
    required this.bookingOrigin,
    required this.customerRelationship,
    required this.scheduledStartAt,
    required this.totalSnapshot,
  });

  final String id;
  final String code;
  final String brandId;
  final String branchId;
  final String bookingStatus;
  final String bookingOrigin;
  final String customerRelationship;
  final DateTime scheduledStartAt;
  final num totalSnapshot;
}

class BusinessBookingDetail {
  const BusinessBookingDetail({
    required this.id,
    required this.code,
    required this.brandId,
    required this.branchId,
    required this.bookingStatus,
    required this.depositStatus,
    required this.bookingOrigin,
    required this.customerRelationship,
    required this.locationMode,
    required this.scheduledStartAt,
    required this.scheduledEndAt,
    required this.totalSnapshot,
    required this.version,
    this.depositAmountSnapshot = 0,
    this.depositInstructions,
    this.depositHoldExpiresAt,
    this.paymentReference,
    this.refundEligibleOnCancel = false,
    this.resolvedRefundDisputeId,
    this.customerPhone,
    this.addressText,
    required this.canManageBookings,
    required this.canVerifyDeposits,
    required this.canViewContact,
  });

  final String id;
  final String code;
  final String brandId;
  final String branchId;
  final String bookingStatus;
  final String depositStatus;
  final num depositAmountSnapshot;
  final String? depositInstructions;
  final DateTime? depositHoldExpiresAt;
  final String? paymentReference;
  final bool refundEligibleOnCancel;
  final String? resolvedRefundDisputeId;
  final String bookingOrigin;
  final String customerRelationship;
  final String locationMode;
  final DateTime scheduledStartAt;
  final DateTime scheduledEndAt;
  final num totalSnapshot;
  final int version;
  final String? customerPhone;
  final String? addressText;
  final bool canManageBookings;
  final bool canVerifyDeposits;
  final bool canViewContact;

  /// FR-S11: home address visible only after CONFIRMED.
  bool get showHomeAddress =>
      locationMode == 'CLIENT_HOME' &&
      bookingStatus == 'CONFIRMED' &&
      addressText != null &&
      addressText!.trim().isNotEmpty;

  Set<BookingAdminAction> get allowedActions => allowedBusinessBookingActions(
    bookingStatus: bookingStatus,
    depositStatus: depositStatus,
    canManageBookings: canManageBookings,
    canVerifyDeposits: canVerifyDeposits,
    canViewContact: canViewContact,
    hasCustomerPhone: customerPhone != null && customerPhone!.isNotEmpty,
    isRefundableCancellation: refundEligibleOnCancel,
    hasResolvedRefundDispute:
        resolvedRefundDisputeId != null && resolvedRefundDisputeId!.isNotEmpty,
  );
}
