const safetyReasonLabelsAr = <String, String>{
  'IMPERSONATION': 'انتحال شخصية',
  'UNSAFE_LOCATION': 'مكان غير آمن',
  'HARASSMENT': 'مضايقة أو إساءة',
  'MINOR_RISK': 'خطر يخص قاصراً',
  'RIGHTS_VIOLATION': 'انتهاك حقوق الصور',
  'FAKE_REVIEW': 'تقييم مزيف',
  'SPAM': 'رسائل مزعجة',
  'HOME_VISIT_SAFETY': 'سلامة الزيارة المنزلية',
  'OTHER': 'سبب آخر',
};

List<String> safetyReasonsForTarget(String targetType) => switch (targetType) {
  'BOOKING' => const [
    'HOME_VISIT_SAFETY',
    'HARASSMENT',
    'UNSAFE_LOCATION',
    'OTHER',
  ],
  'SERVICE_REVIEW' ||
  'COLLAB_REVIEW' => const ['FAKE_REVIEW', 'HARASSMENT', 'SPAM', 'OTHER'],
  'PORTFOLIO_ITEM' => const [
    'RIGHTS_VIOLATION',
    'IMPERSONATION',
    'SPAM',
    'OTHER',
  ],
  'CASTING' => const [
    'UNSAFE_LOCATION',
    'MINOR_RISK',
    'IMPERSONATION',
    'HARASSMENT',
    'SPAM',
    'OTHER',
  ],
  _ => const [
    'IMPERSONATION',
    'HARASSMENT',
    'MINOR_RISK',
    'RIGHTS_VIOLATION',
    'SPAM',
    'OTHER',
  ],
};

class MyReportItem {
  const MyReportItem({
    required this.id,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String status;
  final DateTime createdAt;
}

class MyDecisionItem {
  const MyDecisionItem({
    required this.id,
    required this.caseCode,
    required this.decisionCode,
    this.decisionReason,
    this.decidedAt,
  });

  final String id;
  final String caseCode;
  final String decisionCode;
  final String? decisionReason;
  final DateTime? decidedAt;
}

class BlockedUserItem {
  const BlockedUserItem({required this.blockedUserId, required this.createdAt});

  final String blockedUserId;
  final DateTime createdAt;
}
