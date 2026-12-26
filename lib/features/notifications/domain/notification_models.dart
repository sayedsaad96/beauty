class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.category,
    required this.templateKey,
    required this.targetType,
    required this.targetId,
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final String
  category; // BOOKING_TRANSACTIONAL | COLLABORATION_OPERATIONAL | SAFETY_ALERT
  final String templateKey;
  final String targetType;
  final String targetId;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isUnread => readAt == null;

  NotificationItem copyWith({DateTime? readAt}) => NotificationItem(
    id: id,
    category: category,
    templateKey: templateKey,
    targetType: targetType,
    targetId: targetId,
    createdAt: createdAt,
    readAt: readAt ?? this.readAt,
  );

  factory NotificationItem.fromJson(Map<dynamic, dynamic> json) =>
      NotificationItem(
        id: json['id'] as String? ?? '',
        category: json['category'] as String? ?? 'BOOKING_TRANSACTIONAL',
        templateKey: json['template_key'] as String? ?? '',
        targetType: json['target_type'] as String? ?? '',
        targetId: json['target_id'] as String? ?? '',
        createdAt:
            DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        readAt: DateTime.tryParse(json['read_at'] as String? ?? '')?.toUtc(),
      );
}

String? resolveNotificationTargetRoute({
  required String targetType,
  required String targetId,
}) => switch (targetType) {
  'booking' => '/bookings/$targetId',
  'collaboration_agreement' => '/collabs/$targetId',
  'casting_application' => '/model/applications',
  'verification_check' => '/model/verification',
  'collaboration_session' => '/collabs/$targetId',
  _ => null,
};

String? resolveNotificationRoute(NotificationItem item) =>
    resolveNotificationTargetRoute(
      targetType: item.targetType,
      targetId: item.targetId,
    );

String notificationTitleAr(String templateKey) => switch (templateKey) {
  'booking_requested' => 'طلب حجز جديد',
  'booking_confirmed' => 'تم تأكيد الحجز',
  'booking_rejected' => 'تم رفض طلب الحجز',
  'booking_awaiting_deposit' => 'بانتظار إرسال العربون',
  'booking_deposit_verified_manually' => 'تم تأكيد استلام العربون يدوياً',
  'booking_cancelled' => 'تم إلغاء الحجز',
  'booking_completed' => 'اكتملت الخدمة',
  'booking_review_available' => 'يمكنكِ تقييم الخدمة الآن',
  'collaboration_terms_changed' => 'تم تحديث بنود التعاون',
  'collaboration_agreement_confirmed' => 'تم تأكيد اتفاق التعاون',
  'collaboration_agreement_cancelled' => 'تم إلغاء اتفاق التعاون',
  'verification_succeeded' => 'تم توثيق الصورة',
  'verification_failed' => 'تعذّر توثيق الصورة',
  _ => templateKey.replaceAll('_', ' '),
};
