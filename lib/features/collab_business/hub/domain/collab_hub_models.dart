class BrandTrustCheckItem {
  const BrandTrustCheckItem({
    required this.checkType,
    required this.result,
    this.checkedAt,
  });

  final String checkType;
  final String result;
  final DateTime? checkedAt;

  bool get passed => result == 'PASS';
  bool get failed => result == 'FAIL';

  String get labelAr => switch (checkType) {
    'PHONE_VERIFIED' => 'توثيق رقم الهاتف',
    'PROFILE_COMPLETE' => 'اكتمال ملف البراند',
    'SERVICE_PUBLISHED' => 'وجود خدمة منشورة',
    'LOCATION_SET' => 'تحديد موقع/فرع نشط',
    'PORTFOLIO_MIN' => 'الحد الأدنى من الإطلالات المنشورة',
    'RESTRICTIONS_CLEAR' => 'خلو الحساب من القيود',
    'ACCOUNT_AGE' => 'عمر الحساب',
    'RISK_SIGNALS' => 'فحص المخاطر',
    'ADMIN_REVIEW' => 'مراجعة فريق السلامة',
    _ => checkType,
  };
}

class CollabHubData {
  const CollabHubData({
    required this.brandId,
    required this.brandVersion,
    required this.trustStatus,
    required this.hasCollabAccess,
    required this.isOwner,
    this.canViewDirectory = false,
    this.canWriteCastings = false,
    this.canSign = false,
    this.checks = const [],
    this.castingsCount = 0,
    this.applicationsCount = 0,
    this.sessionsCount = 0,
  });

  final String brandId;
  final int brandVersion;
  final String trustStatus;
  final bool hasCollabAccess;
  final bool isOwner;
  final bool canViewDirectory;
  final bool canWriteCastings;
  final bool canSign;
  final List<BrandTrustCheckItem> checks;
  final int castingsCount;
  final int applicationsCount;
  final int sessionsCount;

  bool get isTrustActive => trustStatus == 'ACTIVE';
  bool get isPendingReview =>
      trustStatus == 'PENDING_REVIEW' || trustStatus == 'AUTO_CHECKS_PENDING';
  bool get isRestricted =>
      trustStatus == 'RESTRICTED' || trustStatus == 'REVOKED';
  bool get canRequestAccess =>
      isOwner && !isTrustActive && !isPendingReview && !isRestricted;
}
