const allCanonicalBookingStatuses = <String>[
  'REQUESTED',
  'AWAITING_DEPOSIT',
  'CONFIRMED',
  'REJECTED',
  'EXPIRED',
  'CANCELLED_BY_CLIENT',
  'CANCELLED_BY_BUSINESS',
  'COMPLETED',
  'NO_SHOW',
];

const allCanonicalDepositStatuses = <String>[
  'NOT_REQUIRED',
  'REQUIRED',
  'INSTRUCTIONS_SHOWN',
  'MARKED_SENT',
  'VERIFIED_MANUALLY',
  'FAILED_OR_DISPUTED',
  'REFUND_PENDING',
  'REFUNDED',
];

const disputeReasonCodes = <String>[
  'SERVICE_NOT_PROVIDED',
  'NO_SHOW_CONTESTED',
  'DEPOSIT',
  'QUALITY',
  'SAFETY',
  'OTHER',
];

String bookingStatusExplainerAr(String status) => switch (status) {
  'REQUESTED' => 'بانتظار مراجعة العلامة وتأكيد الموعد.',
  'AWAITING_DEPOSIT' =>
    'تم قبول الموعد مبدئياً وبانتظار إرسال العربون خارج التطبيق.',
  'CONFIRMED' => 'الموعد مؤكد ومثبّت في جدول العلامة.',
  'REJECTED' => 'اعتذرت العلامة عن قبول طلب الحجز.',
  'EXPIRED' => 'انتهت مهلة تأكيد الطلب أو سداد العربون.',
  'CANCELLED_BY_CLIENT' => 'تم إلغاء الحجز بناءً على طلبك.',
  'CANCELLED_BY_BUSINESS' => 'تم إلغاء الحجز من قبل العلامة.',
  'COMPLETED' =>
    'اكتملت الخدمة. يمكنك تأكيد الإتمام ومراجعة التقييم عند إتاحته.',
  'NO_SHOW' => 'تم تسجيل عدم حضور للعميلة في الموعد المحدد.',
  _ => 'حالة الحجز قيد المتابعة.',
};

String depositStatusExplainerAr(String status) => switch (status) {
  'NOT_REQUIRED' => 'هذا الحجز لا يتطلب دفع عربون.',
  'REQUIRED' => 'يتطلب الحجز دفع عربون خارج التطبيق لتثبيت الموعد.',
  'INSTRUCTIONS_SHOWN' =>
    'تم عرض تعليمات التحويل؛ يرجى تحويل العربون خارج التطبيق ثم تأكيد الإرسال.',
  'MARKED_SENT' =>
    'أبلغتِ بإرسال العربون. بانتظار تأكيد العلامة اليدوي للاستلام.',
  'VERIFIED_MANUALLY' => 'أكّدت العلامة استلام العربون يدوياً (خارج التطبيق).',
  'FAILED_OR_DISPUTED' => 'هناك إشكالية أو نزاع حول العربون ويجري مراجعته.',
  'REFUND_PENDING' => 'استرداد العربون قيد الانتظار لدى العلامة.',
  'REFUNDED' => 'تم تسجيل استرداد العربون خارج التطبيق.',
  _ => 'حالة العربون قيد المتابعة.',
};

class ClientBookingSummary {
  const ClientBookingSummary({
    required this.id,
    required this.code,
    required this.brandId,
    required this.branchId,
    required this.bookingStatus,
    required this.scheduledStartAt,
    required this.scheduledEndAt,
    required this.totalSnapshot,
    required this.currency,
    this.depositStatus = 'NOT_REQUIRED',
    this.depositAmountSnapshot = 0,
  });

  final String id;
  final String code;
  final String brandId;
  final String branchId;
  final String bookingStatus;
  final DateTime scheduledStartAt;
  final DateTime scheduledEndAt;
  final num totalSnapshot;
  final String currency;
  final String depositStatus;
  final num depositAmountSnapshot;

  bool get isPast =>
      bookingStatus == 'COMPLETED' ||
      bookingStatus == 'REJECTED' ||
      bookingStatus == 'EXPIRED' ||
      bookingStatus == 'CANCELLED_BY_CLIENT' ||
      bookingStatus == 'CANCELLED_BY_BUSINESS' ||
      bookingStatus == 'NO_SHOW';
}

class ClientBookingLineItem {
  const ClientBookingLineItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unitPriceSnapshot,
    required this.durationSnapshot,
    this.branchServiceId,
    this.executionMode = 'SEQUENTIAL',
    this.scheduleGroup = 0,
  });

  final String id;
  final String name;
  final int quantity;
  final num unitPriceSnapshot;
  final int durationSnapshot;
  final String? branchServiceId;
  final String executionMode;
  final int scheduleGroup;
}

class ClientBookingDetail {
  const ClientBookingDetail({
    required this.id,
    required this.code,
    required this.brandId,
    required this.branchId,
    required this.bookingStatus,
    required this.depositStatus,
    required this.locationMode,
    required this.scheduledStartAt,
    required this.scheduledEndAt,
    required this.subtotalSnapshot,
    required this.travelFeeSnapshot,
    required this.totalSnapshot,
    required this.currency,
    required this.version,
    required this.items,
    this.depositInstructions,
    this.depositAmountSnapshot = 0,
    this.depositHoldExpiresAt,
    this.paymentReference,
    this.reviewEligibleAt,
    this.clientCompletionAckAt,
    this.hasExistingReview = false,
    this.branchTimezone = 'Africa/Cairo',
    this.clientAreaId,
  });

  final String id;
  final String code;
  final String brandId;
  final String branchId;
  final String bookingStatus;
  final String depositStatus;
  final String locationMode;
  final DateTime scheduledStartAt;
  final DateTime scheduledEndAt;
  final num subtotalSnapshot;
  final num travelFeeSnapshot;
  final num totalSnapshot;
  final String currency;
  final int version;
  final List<ClientBookingLineItem> items;
  final String? depositInstructions;
  final num depositAmountSnapshot;
  final DateTime? depositHoldExpiresAt;
  final String? paymentReference;
  final DateTime? reviewEligibleAt;
  final DateTime? clientCompletionAckAt;
  final bool hasExistingReview;
  final String branchTimezone;
  final String? clientAreaId;

  bool get isHomeVisit => locationMode == 'CLIENT_HOME';
  bool get canAckCompletion =>
      bookingStatus == 'COMPLETED' && clientCompletionAckAt == null;
  bool get canReview => reviewEligibleAt != null && !hasExistingReview;
  bool get canCancel =>
      bookingStatus == 'REQUESTED' ||
      bookingStatus == 'AWAITING_DEPOSIT' ||
      bookingStatus == 'CONFIRMED';
  bool get canReschedule =>
      bookingStatus == 'CONFIRMED' || bookingStatus == 'AWAITING_DEPOSIT';

  bool isDepositHoldExpired([DateTime? now]) {
    final expiresAt = depositHoldExpiresAt;
    if (expiresAt == null) return false;
    final current = (now ?? DateTime.now()).toUtc();
    return !expiresAt.toUtc().isAfter(current);
  }

  bool canMarkDepositSentAt([DateTime? now]) =>
      bookingStatus == 'AWAITING_DEPOSIT' &&
      (depositStatus == 'REQUIRED' || depositStatus == 'INSTRUCTIONS_SHOWN') &&
      !isDepositHoldExpired(now);

  bool showDepositInstructionsAt([DateTime? now]) =>
      depositInstructions != null &&
      depositInstructions!.trim().isNotEmpty &&
      canMarkDepositSentAt(now);

  bool get canMarkDepositSent => canMarkDepositSentAt();
  bool get canAcknowledgeRefund => depositStatus == 'REFUND_PENDING';
}
