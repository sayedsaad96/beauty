// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'بيوتي';

  @override
  String get wordmark => 'BEAUTY STUDIO';

  @override
  String get designStatusUnknown => 'الحالة غير معروفة';

  @override
  String get designCastingFilled => 'اكتمل العدد';

  @override
  String get designTrustPhone => 'الهاتف مؤكد';

  @override
  String get designTrustPhoneBody => 'تم تأكيد رقم الهاتف لهذا الحساب.';

  @override
  String get designTrustPhoto => 'الصورة موثقة';

  @override
  String get designTrustPhotoBody => 'اكتملت مطابقة الصورة لهذا الحساب.';

  @override
  String get designTrustPending => 'الصورة قيد المراجعة';

  @override
  String get designTrustPendingBody => 'طلب مطابقة الصورة قيد المراجعة.';

  @override
  String get designTrustProfessional => 'وصول مهني';

  @override
  String get designTrustProfessionalBody =>
      'هذا الحساب مؤهل للوصول إلى الأدوات المهنية.';

  @override
  String get designLoading => 'جارٍ التحميل';

  @override
  String get designEmpty => 'لا توجد نتائج';

  @override
  String get designError => 'تعذّر التحميل';

  @override
  String get designErrorMessage => 'حدَث خطأ أثناء تحميل البيانات.';

  @override
  String get designRetry => 'حاولي مرة أخرى';

  @override
  String get designOffline => 'الاتصال بالإنترنت غير متاح';

  @override
  String get designAuthExpired => 'انتهت جلسة الدخول';

  @override
  String get designSignIn => 'تسجيل الدخول';

  @override
  String get designForbidden => 'ليس لديك صلاحية الوصول';

  @override
  String get designNotFound => 'المحتوى غير متاح';

  @override
  String get designNotAllowed => 'هذا الإجراء غير متاح لكِ';

  @override
  String get designSignInRequired => 'سجّلي الدخول للمتابعة';

  @override
  String get designCatalog => 'كتالوج المكوّنات';

  @override
  String get designActions => 'الأزرار';

  @override
  String get designFields => 'حقول الإدخال';

  @override
  String get designSelections => 'الاختيارات';

  @override
  String get designStatuses => 'الحالات والشارات';

  @override
  String get designCards => 'البطاقات';

  @override
  String get designNavigation => 'التنقّل والنوافذ';

  @override
  String get designFeedback => 'حالات العرض والتنبيهات';

  @override
  String get designBooking => 'عناصر الحجز';

  @override
  String get designDetails => 'التنسيق والعناصر البصرية';

  @override
  String get designDemoTitle => 'موعد العناية';

  @override
  String get designDemoDescription => 'اختاري الفرع والموعد المناسب لكِ.';

  @override
  String get designSave => 'حفظ';

  @override
  String get designCancel => 'إلغاء';

  @override
  String get designBack => 'رجوع';

  @override
  String get designClose => 'إغلاق';

  @override
  String get designName => 'الاسم';

  @override
  String get designNotes => 'ملاحظات';

  @override
  String get designPhone => 'رقم الموبايل';

  @override
  String get designOtp => 'رمز التأكيد';

  @override
  String get designBranch => 'الفرع';

  @override
  String get designBranchCairo => 'القاهرة';

  @override
  String get designBranchGiza => 'الجيزة';

  @override
  String get designDate => 'اليوم';

  @override
  String get designTime => 'الوقت';

  @override
  String get designReason => 'السبب';

  @override
  String get designRequired => 'هذا الحقل مطلوب';

  @override
  String get designDemoConfirm => 'تأكيد الحجز';

  @override
  String get designDemoService => 'جلسة عناية';

  @override
  String get designDemoLook => 'إطلالة هادئة';

  @override
  String get designDemoSheet => 'عرض التفاصيل';

  @override
  String get designDemoLightbox => 'تكبير الصورة';

  @override
  String get designDemoToast => 'إظهار التنبيه';

  @override
  String get designDemoSaved => 'تم الحفظ';

  @override
  String get designHome => 'الرئيسية';

  @override
  String get designExplore => 'استكشاف';

  @override
  String get designBookings => 'الحجوزات';

  @override
  String get designSaved => 'المحفوظات';

  @override
  String get designProfile => 'حسابي';

  @override
  String get designNotifications => 'الإشعارات';

  @override
  String get designSelectionAll => 'الكل';

  @override
  String get designUnavailable => 'غير متاح';

  @override
  String get designDemoDelete => 'حذف';

  @override
  String get designDemoMore => 'المزيد';

  @override
  String get designTotal => 'الإجمالي';

  @override
  String get bookingStatus_REQUESTED => 'بانتظار موافقة البراند';

  @override
  String get bookingStatus_AWAITING_DEPOSIT => 'بانتظار تأكيد العربون';

  @override
  String get bookingStatus_CONFIRMED => 'حجز مؤكد';

  @override
  String get bookingStatus_COMPLETED => 'موعد مكتمل';

  @override
  String get bookingStatus_REJECTED => 'تم الاعتذار';

  @override
  String get bookingStatus_EXPIRED => 'انتهت المهلة';

  @override
  String get bookingStatus_CANCELLED_BY_CLIENT => 'ملغى من العميلة';

  @override
  String get bookingStatus_CANCELLED_BY_BUSINESS => 'ملغى من البراند';

  @override
  String get bookingStatus_NO_SHOW => 'عدم حضور';

  @override
  String get depositStatus_NOT_REQUIRED => 'بدون عربون مسبق';

  @override
  String get depositStatus_REQUIRED => 'عربون مطلوب خارجياً';

  @override
  String get depositStatus_INSTRUCTIONS_SHOWN => 'تم عرض تعليمات العربون';

  @override
  String get depositStatus_MARKED_SENT =>
      'أشارت العميلة للإرسال (بانتظار الفحص)';

  @override
  String get depositStatus_VERIFIED_MANUALLY => 'تم تأكيد استلام العربون';

  @override
  String get depositStatus_FAILED_OR_DISPUTED => 'عربون فاشل أو محل نزاع';

  @override
  String get depositStatus_REFUND_PENDING => 'استرداد قيد التسوية';

  @override
  String get depositStatus_REFUNDED => 'تم استرداد العربون';

  @override
  String get reservationKind_TEMP_HOLD => 'حجز مؤقت';

  @override
  String get reservationKind_CONFIRMED_BOOKING => 'حجز مؤكد';

  @override
  String get reservationKind_CONFIRMED_SESSION => 'جلسة مؤكدة';

  @override
  String get reservationStatus_ACTIVE => 'نشط';

  @override
  String get reservationStatus_RELEASED => 'تم الإفراج عنه';

  @override
  String get reservationStatus_EXPIRED => 'منتهي';

  @override
  String get reservationStatus_CONSUMED => 'تم استخدامه';

  @override
  String get bookingOrigin_MARKETPLACE_DISCOVERY => 'اكتشاف المنصة';

  @override
  String get bookingOrigin_BRAND_SHARE_LINK => 'رابط مشاركة البراند';

  @override
  String get bookingOrigin_MANUAL_EXTERNAL => 'حجز خارجي (واتساب/هاتف)';

  @override
  String get bookingOrigin_UNKNOWN => 'مصدر غير معروف';

  @override
  String get externalChannel_WHATSAPP => 'واتساب';

  @override
  String get externalChannel_PHONE => 'هاتف';

  @override
  String get externalChannel_WALK_IN => 'زيارة مباشرة';

  @override
  String get externalChannel_OTHER => 'قناة أخرى';

  @override
  String get customerRelationship_NEW => 'عميلة جديدة';

  @override
  String get customerRelationship_RETURNING => 'عميلة عائدة';

  @override
  String get customerRelationship_UNKNOWN => 'غير معروف';

  @override
  String get executionMode_SEQUENTIAL => 'خدمات متتالية';

  @override
  String get executionMode_PARALLEL => 'خدمات متوازية';

  @override
  String get castingStatus_DRAFT => 'مسودة';

  @override
  String get castingStatus_PUBLISHED => 'منشور';

  @override
  String get castingStatus_CLOSED => 'مغلق';

  @override
  String get castingStatus_CANCELLED => 'ملغى';

  @override
  String get applicationStatus_SUBMITTED => 'تم التقديم';

  @override
  String get applicationStatus_SHORTLISTED => 'في القائمة المختصرة';

  @override
  String get applicationStatus_OFFERED => 'تم إرسال عرض';

  @override
  String get applicationStatus_COUNTER_PROPOSED => 'تم اقتراح تعديل العرض';

  @override
  String get applicationStatus_DECLINED => 'تم الرفض';

  @override
  String get applicationStatus_WITHDRAWN => 'تم سحب الطلب';

  @override
  String get applicationStatus_EXPIRED => 'منتهي';

  @override
  String get applicationStatus_ACCEPTED => 'تم القبول';

  @override
  String get agreementStatus_DRAFT => 'مسودة اتفاق';

  @override
  String get agreementStatus_AWAITING_APPROVALS => 'بانتظار موافقة الطرفين';

  @override
  String get agreementStatus_AWAITING_VERIFICATION =>
      'بانتظار مطابقة الصورة الحية';

  @override
  String get agreementStatus_READY_TO_CONFIRM => 'جاهز للتأكيد النهائي';

  @override
  String get agreementStatus_CONFIRMED => 'اتفاق مؤكد';

  @override
  String get agreementStatus_CANCELLED => 'اتفاق ملغى';

  @override
  String get agreementStatus_DISPUTED => 'قيد المراجعة';

  @override
  String get sessionStatus_SCHEDULED => 'جلسة مجدولة';

  @override
  String get sessionStatus_SESSION_COMPLETED => 'جلسة مكتملة';

  @override
  String get sessionStatus_CANCELLED => 'جلسة ملغاة';

  @override
  String get fulfillmentStatus_OPEN => 'مفتوح';

  @override
  String get fulfillmentStatus_DELIVERY_PENDING => 'بانتظار التسليم';

  @override
  String get fulfillmentStatus_FULFILLED => 'تم التنفيذ';

  @override
  String get fulfillmentStatus_DISPUTED => 'محل نزاع';

  @override
  String get fulfillmentStatus_CLOSED_BY_RESOLUTION => 'مغلق بقرار';

  @override
  String get paymentStatus_NOT_APPLICABLE => 'لا ينطبق';

  @override
  String get paymentStatus_AWAITING_PAYMENT => 'بانتظار إرسال المقابل';

  @override
  String get paymentStatus_MARKED_SENT =>
      'أشار الدافع للإرسال (بانتظار المستلم)';

  @override
  String get paymentStatus_RECEIVED_CONFIRMED => 'تم إقرار استلام المستحقات';

  @override
  String get paymentStatus_DISPUTED => 'المقابل محل نزاع';

  @override
  String get paymentStatus_REFUND_PENDING => 'استرداد قيد التسوية';

  @override
  String get paymentStatus_REFUNDED => 'تم استرداد المقابل';

  @override
  String get deliverableStatus_AWAITING_DELIVERY => 'بانتظار رفع المخرجات';

  @override
  String get deliverableStatus_LINK_SUBMITTED => 'تم إرسال الرابط للاستلام';

  @override
  String get deliverableStatus_RECEIVED => 'تم تأكيد استلام الصور';

  @override
  String get deliverableStatus_REVISION_REQUESTED => 'مطلوب تعديل مخرجات';

  @override
  String get deliverableStatus_DISPUTED => 'مخرجات محل نزاع';

  @override
  String get deliverableStatus_WAIVED => 'تم التنازل عن المخرجات';

  @override
  String get disputeStatus_NONE => 'لا يوجد نزاع';

  @override
  String get disputeStatus_OPEN => 'نزاع مفتوح';

  @override
  String get disputeStatus_UNDER_REVIEW => 'نزاع قيد المراجعة';

  @override
  String get disputeStatus_RESOLVED => 'تم حل النزاع';

  @override
  String get disputeStatus_REJECTED => 'تم رفض النزاع';

  @override
  String get rightsScope_PORTFOLIO => 'معرض أعمال';

  @override
  String get rightsScope_SOCIAL_MEDIA => 'وسائل التواصل الاجتماعي';

  @override
  String get rightsScope_PAID_ADVERTISING => 'إعلانات مدفوعة';

  @override
  String get rightsScope_OTHER_COMMERCIAL => 'استخدام تجاري آخر';

  @override
  String get compensationType_PAID => 'مقابل مادي';

  @override
  String get compensationType_TFP => 'تبادل فني TFP (مقابل صور)';

  @override
  String get compensationType_NEGOTIABLE => 'قابل للتفاوض';

  @override
  String get modelEligibilityState_PENDING_REVIEW => 'قيد مراجعة الأهلية';

  @override
  String get modelEligibilityState_ADDITIONAL_EVIDENCE_REQUIRED =>
      'مطلوب مستند أهلية إضافي';

  @override
  String get modelEligibilityState_ELIGIBLE => 'مؤهلة لإبرام الاتفاق';

  @override
  String get modelEligibilityState_INELIGIBLE => 'غير مستوفية لشروط التعاقد';

  @override
  String get brandStatus_DRAFT => 'مسودة';

  @override
  String get brandStatus_PUBLISHED => 'منشور';

  @override
  String get brandStatus_PAUSED => 'متوقف مؤقتاً';

  @override
  String get brandStatus_RESTRICTED => 'مقيّد';

  @override
  String get adminStaffRole_OWNER_SUPERADMIN => 'المالك (مدير أعلى)';

  @override
  String get adminStaffRole_TRUST_SAFETY => 'الثقة والسلامة';

  @override
  String get brandType_MAKEUP_ARTIST => 'خبيرة مكياج';

  @override
  String get brandType_BEAUTY_CENTER => 'بيوتي سنتر';

  @override
  String get brandTrustStatus_NOT_REQUESTED => 'لم يُطلب بعد';

  @override
  String get brandTrustStatus_AUTO_CHECKS_PENDING =>
      'بانتظار الفحوصات التلقائية';

  @override
  String get brandTrustStatus_PENDING_REVIEW => 'بانتظار المراجعة';

  @override
  String get brandTrustStatus_ACTIVE => 'مفعّل';

  @override
  String get brandTrustStatus_RESTRICTED => 'مقيّد';

  @override
  String get brandTrustStatus_REVOKED => 'مسحوب';

  @override
  String get memberRole_OWNER => 'مالك';

  @override
  String get memberRole_MANAGER => 'مدير';

  @override
  String get membershipStatus_INVITED => 'مدعو';

  @override
  String get membershipStatus_ACTIVE => 'نشط';

  @override
  String get membershipStatus_REVOKED => 'تم سحب العضوية';

  @override
  String get brandPermission_BOOKINGS_VIEW => 'عرض الحجوزات';

  @override
  String get brandPermission_BOOKINGS_MANAGE => 'إدارة الحجوزات';

  @override
  String get brandPermission_MANUAL_BOOKING_CREATE => 'إنشاء حجز يدوي';

  @override
  String get brandPermission_DEPOSITS_VERIFY => 'تأكيد العربون';

  @override
  String get brandPermission_SERVICES_MANAGE => 'إدارة الخدمات';

  @override
  String get brandPermission_PRICING_MANAGE => 'إدارة الأسعار';

  @override
  String get brandPermission_RESOURCES_MANAGE => 'إدارة الموارد';

  @override
  String get brandPermission_MEDIA_MANAGE => 'إدارة الوسائط';

  @override
  String get brandPermission_CRM_VIEW => 'عرض سجل العملاء';

  @override
  String get brandPermission_CRM_CONTACT_VIEW => 'عرض بيانات تواصل العملاء';

  @override
  String get brandPermission_REVIEWS_REPLY => 'الرد على التقييمات';

  @override
  String get brandPermission_COLLAB_DIRECTORY_VIEW => 'عرض دليل الموديل';

  @override
  String get brandPermission_COLLAB_CASTING_WRITE => 'إنشاء وإدارة الكاستينغ';

  @override
  String get brandPermission_SIGN_COLLABORATION => 'توقيع اتفاقيات التعاون';

  @override
  String get brandPermission_COLLAB_FINANCE_ACK => 'إقرار مستحقات التعاون';

  @override
  String get brandPermission_COLLAB_CONTACT_VIEW => 'عرض بيانات تواصل الموديل';

  @override
  String get resourceType_PERSON => 'فرد';

  @override
  String get resourceType_ROOM => 'غرفة';

  @override
  String get resourceType_CHAIR => 'كرسي';

  @override
  String get resourceType_STUDIO => 'استوديو';

  @override
  String get resourceType_STATION => 'محطة عمل';

  @override
  String get resourceType_AGGREGATE => 'مجموعة موارد';

  @override
  String get locationMode_IN_BRANCH => 'في الفرع';

  @override
  String get locationMode_CLIENT_HOME => 'منزل العميلة';

  @override
  String get depositMode_NONE => 'بدون عربون';

  @override
  String get depositMode_FIXED => 'عربون ثابت';

  @override
  String get depositMode_PERCENT => 'عربون بنسبة مئوية';

  @override
  String get holdPolicy_NONE => 'بدون حجز مؤقت';

  @override
  String get holdPolicy_HOLD_ON_DEPOSIT => 'حجز مؤقت حتى العربون';

  @override
  String get castingVisibility_PUBLIC_PROFESSIONAL => 'عام للمحترفات';

  @override
  String get castingVisibility_INVITE_ONLY => 'بالدعوة فقط';

  @override
  String get castingReviewState_NOT_REQUIRED => 'لا تتطلب مراجعة';

  @override
  String get castingReviewState_PENDING => 'بانتظار المراجعة';

  @override
  String get castingReviewState_CHANGES_REQUESTED => 'مطلوب تعديلات';

  @override
  String get castingReviewState_APPROVED => 'تمت الموافقة';

  @override
  String get castingReviewState_REJECTED => 'تم الرفض';

  @override
  String get venueType_STUDIO => 'استوديو';

  @override
  String get venueType_SALON_PREMISES => 'صالون';

  @override
  String get venueType_PROFESSIONAL_VENUE => 'مكان مهني';

  @override
  String get applicationOrigin_APPLIED => 'تقديم';

  @override
  String get applicationOrigin_INVITED => 'دعوة';

  @override
  String get verificationResult_PENDING => 'قيد الانتظار';

  @override
  String get verificationResult_PASSED => 'نجح التحقق';

  @override
  String get verificationResult_FAILED => 'فشل التحقق';

  @override
  String get verificationResult_EXPIRED => 'انتهت صلاحيته';

  @override
  String get verificationResult_CANCELLED => 'تم الإلغاء';

  @override
  String get verificationMethod_LIVENESS_FACE_MATCH => 'مطابقة الصورة الحية';

  @override
  String get verificationMethod_APPROVED_ALTERNATIVE => 'طريقة بديلة معتمدة';

  @override
  String get moderationCategory_FIRST_CASTING_REVIEW => 'مراجعة أول كاستينغ';

  @override
  String get moderationCategory_BRAND_TRUST_REVIEW => 'مراجعة توثيق البراند';

  @override
  String get moderationCategory_REPORT => 'بلاغ';

  @override
  String get moderationCategory_RIGHTS => 'حقوق المحتوى';

  @override
  String get moderationCategory_IMPERSONATION => 'انتحال صفة';

  @override
  String get moderationCategory_PRIVACY => 'خصوصية';

  @override
  String get moderationCategory_HOME_VISIT_SAFETY => 'سلامة الزيارة المنزلية';

  @override
  String get moderationCategory_APPEAL => 'اعتراض';

  @override
  String get moderationCategory_OWNERSHIP_RECOVERY => 'استعادة ملكية الحساب';

  @override
  String get moderationCaseStatus_OPEN => 'مفتوح';

  @override
  String get moderationCaseStatus_IN_REVIEW => 'قيد المراجعة';

  @override
  String get moderationCaseStatus_CHANGES_REQUESTED => 'مطلوب تعديلات';

  @override
  String get moderationCaseStatus_PENDING_SECOND_REVIEW =>
      'بانتظار المراجعة الثانية';

  @override
  String get moderationCaseStatus_DECIDED => 'تم البت';

  @override
  String get moderationCaseStatus_CLOSED => 'مغلق';

  @override
  String get reportStatus_SUBMITTED => 'تم الإرسال';

  @override
  String get reportStatus_LINKED_TO_CASE => 'مرتبط بملف قائم';

  @override
  String get reportStatus_CLOSED => 'مغلق';

  @override
  String get severity_CRITICAL => 'حرج';

  @override
  String get severity_HIGH => 'عالٍ';

  @override
  String get severity_MEDIUM => 'متوسط';

  @override
  String get severity_NORMAL => 'عادي';

  @override
  String get portfolioPublishStatus_DRAFT => 'مسودة';

  @override
  String get portfolioPublishStatus_PUBLISHED => 'منشور';

  @override
  String get portfolioPublishStatus_HIDDEN => 'مخفي';

  @override
  String get portfolioPublishStatus_REMOVED_BY_MODERATION =>
      'أزيل بقرار الإشراف';

  @override
  String get mediaStatus_UPLOADING => 'جارٍ الرفع';

  @override
  String get mediaStatus_READY => 'جاهز';

  @override
  String get mediaStatus_REJECTED => 'مرفوض';

  @override
  String get mediaStatus_DELETED => 'محذوف';

  @override
  String get serviceReviewStatus_PUBLISHED => 'منشور';

  @override
  String get serviceReviewStatus_HIDDEN_BY_MODERATION => 'أخفاه الإشراف';

  @override
  String get collabReviewStatus_SUBMITTED_HIDDEN => 'مرسل وغير ظاهر';

  @override
  String get collabReviewStatus_PUBLISHED => 'منشور';

  @override
  String get collabReviewStatus_FROZEN_BY_DISPUTE => 'مجمّد بسبب نزاع';

  @override
  String get collabReviewStatus_HIDDEN_BY_MODERATION => 'أخفاه الإشراف';

  @override
  String get grantStatus_ACTIVE => 'منحة مجانية نشطة';

  @override
  String get grantStatus_EXPIRED => 'منتهية • السجلات محفوظة بالكامل';

  @override
  String get grantStatus_REVOKED => 'مسحوبة بقرار إداري موثق';

  @override
  String get inviteStatus_ACTIVE => 'نشطة';

  @override
  String get inviteStatus_EXHAUSTED => 'استُنفدت';

  @override
  String get inviteStatus_EXPIRED => 'منتهية';

  @override
  String get inviteStatus_REVOKED => 'تم إلغاؤها';

  @override
  String get subscriptionState_FREE => 'الباقة الأساسية المجانية';

  @override
  String get subscriptionState_TRIAL_ACTIVE => 'فترة تجريبية مجانية نشطة';

  @override
  String get subscriptionState_TRIAL_EXPIRED =>
      'انتهت التجربة • السجلات محفوظة';

  @override
  String get subscriptionState_PAID_ACTIVE => 'باقة Pro مدفوعة نشطة';

  @override
  String get subscriptionState_PAID_CANCEL_SCHEDULED => 'إلغاء التجديد مجدول';

  @override
  String get subscriptionState_PAID_EXPIRED => 'انتهت الباقة المدفوعة';

  @override
  String get benefitBundleStatus_DRAFT => 'مسودة';

  @override
  String get benefitBundleStatus_APPROVED => 'معتمد';

  @override
  String get benefitBundleStatus_RETIRED => 'موقف';

  @override
  String get cmsStatus_DRAFT => 'مسودة';

  @override
  String get cmsStatus_PUBLISHED => 'منشور';

  @override
  String get cmsStatus_ARCHIVED => 'مؤرشف';

  @override
  String get cmsStatus_IN_REVIEW => 'قيد المراجعة';

  @override
  String get cmsStatus_SCHEDULED => 'مجدول';

  @override
  String get accountStatus_ACTIVE => 'نشط';

  @override
  String get accountStatus_RESTRICTED => 'مقيّد';

  @override
  String get accountStatus_SUSPENDED => 'معلّق';

  @override
  String get accountStatus_DELETION_PENDING => 'حذف قيد التنفيذ';

  @override
  String get restrictionScope_ACCOUNT => 'الحساب بالكامل';

  @override
  String get restrictionScope_BOOKING_CREATE => 'إنشاء الحجوزات';

  @override
  String get restrictionScope_MODEL_DIRECTORY => 'دليل الموديل';

  @override
  String get restrictionScope_CASTING_PUBLISH => 'نشر الكاستينغ';

  @override
  String get restrictionScope_CONTENT_PUBLISH => 'نشر المحتوى';

  @override
  String get restrictionScope_COLLAB_CONFIRM => 'تأكيد التعاونات';

  @override
  String get notificationCategory_BOOKING => 'الحجوزات';

  @override
  String get notificationCategory_COLLABORATION => 'التعاونات';

  @override
  String get notificationCategory_VERIFICATION => 'التحقق';

  @override
  String get notificationCategory_REVIEW => 'التقييمات';

  @override
  String get notificationCategory_SAFETY => 'السلامة';

  @override
  String get notificationCategory_ACCOUNT => 'الحساب';

  @override
  String get notificationCategory_MARKETING => 'العروض';

  @override
  String get legalDocType_TERMS => 'شروط الاستخدام';

  @override
  String get legalDocType_PRIVACY => 'سياسة الخصوصية';

  @override
  String get legalDocType_CONTENT_POLICY => 'سياسة المحتوى';

  @override
  String get legalDocType_COLLABORATION_TERMS => 'شروط التعاون';

  @override
  String get legalDocType_HOME_VISIT_SAFETY => 'إرشادات الزيارة المنزلية';

  @override
  String get legalDocType_RIGHTS_DECLARATION => 'إقرار الحقوق';

  @override
  String get consentType_TERMS => 'الموافقة على شروط الاستخدام';

  @override
  String get consentType_PRIVACY => 'الموافقة على سياسة الخصوصية';

  @override
  String get consentType_ADULT_DECLARATION => 'إقرار بلوغ السن القانونية';

  @override
  String get consentType_MARKETING => 'استقبال العروض التسويقية';

  @override
  String get consentType_ANALYTICS => 'المشاركة في تحسين التجربة (تحليلات)';

  @override
  String get consentType_RIGHTS_DECLARATION => 'إقرار حقوق المحتوى';

  @override
  String get attributionConfidence_HIGH => 'مؤكد';

  @override
  String get attributionConfidence_MEDIUM => 'مرجّح';

  @override
  String get attributionConfidence_LOW => 'ضعيف';

  @override
  String get attributionConfidence_NONE => 'غير منسوب';

  @override
  String get splashRegionTag => 'القاهرة • الإسكندرية';

  @override
  String get splashHeadline => 'حيث يلتقي جمالكِ بلمسة المحترفين';

  @override
  String get splashSubtitle =>
      'إطلالات حقيقية، مواعيد بلا ارتباك، وتعاونات فنية موثّقة — في تطبيق واحد.';

  @override
  String get splashStartCta => 'ابدئي الرحلة';

  @override
  String get welcomeBadge => 'عرائس • سهرات • تصوير • تعاونات';

  @override
  String get welcomeHeadline => 'جمالكِ يبدأ من هنا، وإبداعكِ يُرى باحتراف';

  @override
  String get welcomeSubtitle =>
      'اكتشفي إطلالات حقيقية لأمهر الخبيرات والمراكز، أو أديري أعمالكِ وجلسات التصوير في تجربة واحدة راقية.';

  @override
  String get welcomeBrowseGuest => 'استكشفي الخدمات كضيفة بدون تسجيل';

  @override
  String get welcomeSignInOrCreate => 'تسجيل الدخول أو إنشاء حساب';

  @override
  String get welcomeSingleAccountNote =>
      'حساب واحد لكل أدواركِ، مع خصوصية وصلاحيات منفصلة تماماً.';

  @override
  String get authPhoneScreenTitle => 'تسجيل الدخول برقم الهاتف';

  @override
  String get authPhoneHeading => 'أدخلي رقم الموبايل المصري';

  @override
  String get authPhoneDescription =>
      'نرسل رمز تحقق لمرة واحدة عبر رسالة نصية لتأمين حسابكِ بدون كلمات مرور.';

  @override
  String get authPhoneFieldLabel => 'رقم الهاتف';

  @override
  String get authPhoneFieldHelper => 'مثال: 01012345678';

  @override
  String get authSendOtpCta => 'إرسال رمز التحقق';

  @override
  String get authReturnContextBanner =>
      'بعد تأكيد رقم هاتفكِ سنعيدكِ تلقائياً لمتابعة ما كنتِ تقومين به.';

  @override
  String get authOtpScreenTitle => 'تأكيد رمز التحقق';

  @override
  String get authOtpHeading => 'أدخلي رمز التحقق المكوّن من ٦ أرقام';

  @override
  String get authOtpSentTo => 'تم إرسال الرمز إلى الرقم';

  @override
  String get authOtpFieldLabel => 'رمز التحقق';

  @override
  String get authOtpVerifyCta => 'تأكيد الرمز والمتابعة';

  @override
  String get authOtpChangePhone => 'تعديل رقم الهاتف';

  @override
  String get authOtpResend => 'إعادة إرسال الرمز';

  @override
  String authOtpResendIn(String seconds) {
    return 'إعادة الإرسال خلال $seconds ثانية';
  }

  @override
  String get authOtpLockoutTitle => 'تم تقييد المحاولات مؤقتاً';

  @override
  String get authOtpErrorInvalidNumber =>
      'أدخلي رقم موبايل مصري صحيح (يبدأ بـ 010 أو 011 أو 012 أو 015).';

  @override
  String get authOtpErrorSendFailed =>
      'تعذّر إرسال رمز التحقق الآن. حاولي مرة أخرى بعد قليل.';

  @override
  String get authOtpErrorWrongCode =>
      'رمز التحقق غير صحيح. تأكدي من الأرقام الستة وحاولي مجدداً.';

  @override
  String get authOtpErrorCodeIncomplete =>
      'أدخلي رمز التحقق المكوّن من ٦ أرقام.';

  @override
  String get authOtpErrorExpired =>
      'انتهت صلاحية رمز التحقق. اطلبي رمزاً جديداً للمتابعة.';

  @override
  String get authOtpErrorRateLimited =>
      'تجاوزتِ الحد المسموح للمحاولات. يرجى الانتظار قليلاً قبل إعادة المحاولة.';

  @override
  String get authOtpErrorNetwork =>
      'تعذّر الاتصال بالإنترنت. تحققي من الشبكة وحاولي مرة أخرى.';

  @override
  String get authOtpErrorUnknown =>
      'حدث خطأ غير متوقع أثناء التحقق. حاولي مرة أخرى.';

  @override
  String get onboardingProfileTitle => 'إكمال بياناتكِ';

  @override
  String get onboardingProfileHeading => 'أهلاً بكِ في بيوتي';

  @override
  String get onboardingProfileSubtitle =>
      'نكتفي باسمكِ وموافقتكِ على الشروط الآن لتسهيل الحجز، ويمكنكِ استكمال باقي تفضيلاتكِ لاحقاً.';

  @override
  String get onboardingNameLabel => 'الاسم الكامل';

  @override
  String get onboardingNameHelper => 'من حرفين إلى ٦٠ حرفاً';

  @override
  String get onboardingNameInvalid => 'أدخلي اسماً صحيحاً بين حرفين و٦٠ حرفاً.';

  @override
  String get onboardingAcceptConsentsLabel =>
      'أوافق على شروط الاستخدام وسياسة الخصوصية';

  @override
  String get onboardingAcceptConsentsRequired =>
      'يجب الموافقة على شروط الاستخدام وسياسة الخصوصية للمتابعة.';

  @override
  String get onboardingReadTerms => 'قراءة شروط الاستخدام';

  @override
  String get onboardingReadPrivacy => 'قراءة سياسة الخصوصية';

  @override
  String get onboardingSaveAndContinue => 'حفظ ومتابعة';

  @override
  String get onboardingConsentsOutdated =>
      'تم تحديث النصوص القانونية. يرجى مراجعة الإصدار الجديد ثم المحاولة مرة أخرى.';

  @override
  String get onboardingLegalDocsUnavailable =>
      'تعذّر تحميل النصوص القانونية المنشورة الآن. حاولي إعادة التحميل.';

  @override
  String get onboardingSaveFailed => 'تعذّر حفظ بياناتكِ الآن. حاولي مرة أخرى.';

  @override
  String legalDocumentVersion(String version) {
    return 'الإصدار $version';
  }

  @override
  String legalDocumentPublishedAt(String date) {
    return 'تاريخ النشر: $date';
  }

  @override
  String get legalDocumentEmpty => 'النص القانوني غير متاح حالياً.';

  @override
  String get authSignOut => 'تسجيل الخروج';

  @override
  String get authSignOutConfirmTitle => 'تسجيل الخروج؟';

  @override
  String get authSignOutConfirmMessage =>
      'يمكنكِ العودة في أي وقت باستخدام رقم هاتفكِ.';

  @override
  String get navClientHome => 'اكتشفي';

  @override
  String get navClientExplore => 'بحث';

  @override
  String get navClientBookings => 'حجوزاتي';

  @override
  String get navClientSaves => 'المحفوظات';

  @override
  String get navClientAccount => 'حسابي';

  @override
  String get navBusinessOverview => 'نظرة عامة';

  @override
  String get navBusinessCalendar => 'التقويم';

  @override
  String get navBusinessPortfolio => 'المعرض';

  @override
  String get navBusinessBranches => 'الفروع';

  @override
  String get navBusinessCollabs => 'التعاونات';

  @override
  String get navBusinessMore => 'المزيد';

  @override
  String get navModelOpportunities => 'الفرص';

  @override
  String get navModelApplications => 'طلباتي';

  @override
  String get navModelPortfolio => 'أعمالي';

  @override
  String get navModelCollabs => 'تعاوناتي';

  @override
  String get navModelProfile => 'ملفي';

  @override
  String get roleExperienceGuest => 'زائرة';

  @override
  String get roleExperienceClient => 'عميلة';

  @override
  String get roleExperienceMakeupArtist => 'خبيرة مكياج';

  @override
  String get roleExperienceBeautyCenter => 'بيوتي سنتر';

  @override
  String get roleExperienceModel => 'موديل';

  @override
  String get roleSwitcherTitle => 'تبديل التجربة المصرح بها';

  @override
  String get roleSwitcherSubtitle =>
      'حساب واحد بهوية موحدة مع عزل كامل للبيانات والصلاحيات.';

  @override
  String get roleSwitcherCurrentLabel => 'التجربة الحالية';

  @override
  String get roleSwitcherClientDesc => 'تصفح الإطلالات وحجز خدمات التجميل.';

  @override
  String get roleSwitcherBusinessDesc =>
      'إدارة الخدمات والمواعيد وفريق العمل للبراند.';

  @override
  String get roleSwitcherModelDesc =>
      'استعراض فرص التعاون وإدارة الاتفاقات والأعمال.';

  @override
  String get roleSwitcherAddSectionTitle => 'إضافة دور مهني';

  @override
  String get roleSwitcherAddBrand =>
      'إنشاء ملف براند (خبيرة مكياج أو بيوتي سنتر)';

  @override
  String get roleSwitcherAddModel => 'التسجيل كموديل (للبالغين فقط)';

  @override
  String get accountHubTitle => 'حسابي';

  @override
  String get accountHubGuestTitle => 'تصفح كزائرة';

  @override
  String get accountHubGuestSubtitle =>
      'يمكنكِ التصفح بحرية، ويُطلب تسجيل الدخول عند الحجز أو الحفظ فقط.';

  @override
  String get accountHubSignInCta => 'تسجيل الدخول برقم الهاتف';

  @override
  String get accountHubSwitchRoleCta => 'تبديل التجربة';

  @override
  String get accountHubNotifications => 'الإشعارات';

  @override
  String get accountHubSafety => 'الأمان والبلاغات';

  @override
  String get accountHubPrivacy => 'الخصوصية والتفضيلات';

  @override
  String get accountHubLegalTerms => 'شروط الاستخدام';

  @override
  String get accountHubLegalPrivacy => 'سياسة الخصوصية';

  @override
  String get accountHubHelp => 'المساعدة والدعم';

  @override
  String get accountHubSignedOut => 'تم تسجيل الخروج بنجاح.';

  @override
  String get restrictedRouteTitle => 'وصول مقيّد';

  @override
  String get restrictedModelForClientBody =>
      'ملفات الموديلز وفرص التعاون مخصصة للمهنيين المصرح لهم فقط، ولا يتم عرض أي بيانات للعميلات أو الزائرات.';

  @override
  String get restrictedUntrustedBrandBody =>
      'الوصول إلى دليل الموديلز والتعاونات يتطلب استكمال متطلبات الثقة المهنية للبراند أولاً.';

  @override
  String get restrictedBranchBody =>
      'هذا القسم خارج نطاق الفروع المصرح بها لحسابكِ.';

  @override
  String get restrictedBackHome => 'العودة للرئيسية';

  @override
  String get placeholderFeatureSubtitle =>
      'هذا القسم قيد البناء وسيتوفر في المرحلة القادمة.';

  @override
  String get onboardingBrandPlaceholderTitle => 'إنشاء ملف البراند';

  @override
  String get onboardingModelPlaceholderTitle => 'التسجيل كموديل';

  @override
  String get accountEditProfileTitle => 'تعديل الملف الشخصي';

  @override
  String get accountEditProfileSubtitle =>
      'حدّثي اسمكِ الظاهر في الحجوزات والتعاملات.';

  @override
  String get accountEditProfileSaved => 'تم تحديث الاسم بنجاح.';

  @override
  String get accountEditProfileConflict =>
      'تم تعديل الملف من جلسة أخرى. أعيدي التحميل وحاولي مجددًا.';

  @override
  String get accountPhoneChangeTitle => 'تغيير رقم الهاتف';

  @override
  String get accountPhoneChangeCurrentLabel => 'الرقم الحالي';

  @override
  String get accountPhoneReauthIntro =>
      'لأمان حسابكِ، تحققي أولاً من رقمكِ الحالي قبل تغييره.';

  @override
  String get accountPhoneReauthSend => 'إرسال رمز التحقق للرقم الحالي';

  @override
  String get accountPhoneReauthHeading =>
      'أدخلي رمز التحقق المرسل للرقم الحالي';

  @override
  String get accountPhoneReauthConfirm => 'تأكيد الرقم الحالي';

  @override
  String get accountPhoneChangeIntro =>
      'سنرسل رمز تحقق من ٦ أرقام إلى رقمكِ الجديد لتأكيد ملكيته قبل استبدال الرقم الحالي.';

  @override
  String get accountPhoneChangeNewFieldLabel => 'رقم الموبايل الجديد';

  @override
  String get accountPhoneChangeSameNumber =>
      'الرقم الجديد مطابق لرقمكِ الحالي.';

  @override
  String get accountPhoneChangeSendOtpCta => 'إرسال رمز التحقق للرقم الجديد';

  @override
  String get accountPhoneChangeOtpHeading =>
      'أدخلي رمز التحقق المرسل للرقم الجديد';

  @override
  String get accountPhoneChangeConfirmCta => 'تأكيد تغيير الرقم';

  @override
  String get accountPhoneChangeSuccess => 'تم تحديث رقم هاتفكِ بنجاح.';

  @override
  String get accountDeletionTitle => 'حذف الحساب';

  @override
  String get accountDeletionHeading => 'قبل طلب حذف حسابكِ';

  @override
  String get accountDeletionConsequence1 =>
      'سيتم إخفاء هويتكِ الشخصية وإلغاء تفعيل الحساب بعد المراجعة.';

  @override
  String get accountDeletionConsequence2 =>
      'تُحفظ سجلات الحجوزات والاتفاقات المكتملة وفق السياسة القانونية والتنظيمية.';

  @override
  String get accountDeletionConsequence3 =>
      'لا يمكن التراجع عن الطلب بعد بدء المعالجة.';

  @override
  String get accountDeletionRequestCta => 'طلب حذف الحساب';

  @override
  String get accountDeletionConfirmTitle => 'تأكيد طلب حذف الحساب';

  @override
  String get accountDeletionConfirmMessage =>
      'هل أنتِ متأكدة من رغبتكِ في تسجيل طلب حذف الحساب؟';

  @override
  String get accountDeletionPendingTitle => 'طلب حذف الحساب قيد المعالجة';

  @override
  String get accountDeletionPendingBody =>
      'تم تسجيل طلبكِ بالفعل. سيعالج فريق العمليات الطلب وفق سياسة الاحتفاظ بالبيانات.';

  @override
  String get accountDeletionSubmitted => 'تم تسجيل طلب حذف الحساب.';

  @override
  String get accountExportTitle => 'تصدير بياناتي';

  @override
  String get accountExportHeading => 'طلب نسخة من بيانات حسابكِ';

  @override
  String get accountExportDescription =>
      'يمكنكِ طلب نسخة من بيانات حسابكِ الشخصية. في الإصدار الأول يُجهَّز الطلب يدويًا عبر فريق العمليات ويُرسل لكِ عبر قناة التواصل الموثقة.';

  @override
  String get accountExportRequestCta => 'إرسال طلب تصدير البيانات';

  @override
  String get accountExportSubmittedTitle => 'تم تسجيل طلب التصدير';

  @override
  String get accountExportSubmittedBody =>
      'سيتواصل معكِ فريق العمليات فور تجهيز نسخة بياناتكِ.';

  @override
  String get accountExportUnavailable =>
      'خدمة طلب التصدير غير مفعّلة على الخادم بعد. يمكنكِ التواصل مع الدعم للمساعدة.';

  @override
  String get accountHelpTitle => 'المساعدة والدعم';

  @override
  String get accountHelpFaqHeading => 'الأسئلة الشائعة';

  @override
  String get accountHelpFaqBookingQ => 'كيف أؤكد موعد الحجز والعربون؟';

  @override
  String get accountHelpFaqBookingA =>
      'تظهر تعليمات العربون والسياسة بوضوح داخل تفاصيل الحجز، ويتم التأكيد عبر التطبيق فقط لضمان حفظ حقوق الطرفين.';

  @override
  String get accountHelpFaqPhoneQ => 'كيف أغيّر رقم هاتفي المسجل؟';

  @override
  String get accountHelpFaqPhoneA =>
      'من شاشة حسابي اختاري تغيير رقم الهاتف وأدخلي الرقم الجديد لتأكيده برمز تحقق لمرة واحدة.';

  @override
  String get accountHelpFaqPrivacyQ => 'هل تظهر بيانات الموديلز للعميلات؟';

  @override
  String get accountHelpFaqPrivacyA =>
      'لا؛ ملفات الموديلز وفرص التعاون معزولة تمامًا ومخصصة للجهات المهنية المصرح لها فقط.';

  @override
  String get accountHelpContactHeading => 'تواصلي مع الدعم';

  @override
  String get accountHelpContactNote =>
      'لا يوجد محادثة داخل التطبيق في هذا الإصدار؛ يمكنكِ مراسلتنا مباشرة عبر واتساب أو البريد الإلكتروني.';

  @override
  String get accountHelpContactWhatsApp => 'تواصل عبر واتساب';

  @override
  String get accountHelpContactEmail => 'مراسلة عبر البريد الإلكتروني';

  @override
  String get accountHelpLaunchFailed =>
      'تعذّر فتح تطبيق التواصل على هذا الجهاز.';

  @override
  String get accountLegalHubTitle => 'الوثائق القانونية';

  @override
  String get accountLegalHubSubtitle =>
      'اطّلعي على أحدث الإصدارات المنشورة للوثائق والسياسات.';

  @override
  String get booking_requested => 'تم إرسال طلب الحجز.';

  @override
  String get booking_confirmed => 'تم تأكيد الحجز.';

  @override
  String get booking_rejected => 'تم رفض طلب الحجز.';

  @override
  String get booking_awaiting_deposit => 'الحجز في انتظار العربون.';

  @override
  String get booking_deposit_marked_sent => 'تم تسجيل إرسال العربون.';

  @override
  String get booking_deposit_verified_manually => 'تم التحقق من العربون.';

  @override
  String get booking_deposit_failed_or_disputed =>
      'تحتاج حالة العربون إلى مراجعة.';

  @override
  String get booking_refund_pending => 'استرداد العربون قيد المتابعة.';

  @override
  String get booking_refund_marked_sent => 'تم تسجيل إرسال الاسترداد.';

  @override
  String get booking_refund_acknowledged => 'تم تأكيد استلام الاسترداد.';

  @override
  String get booking_refund_closed_by_moderation =>
      'تم إغلاق متابعة الاسترداد.';

  @override
  String get booking_expired => 'انتهت مهلة الحجز.';

  @override
  String get booking_rescheduled => 'تم تغيير موعد الحجز.';

  @override
  String get booking_cancelled => 'تم إلغاء الحجز.';

  @override
  String get booking_completed => 'اكتمل الحجز.';

  @override
  String get booking_no_show => 'تم تسجيل عدم الحضور.';

  @override
  String get booking_client_ack_completion => 'تم تأكيد إتمام الحجز.';

  @override
  String get booking_dispute_opened => 'تم فتح نزاع بخصوص الحجز.';

  @override
  String get booking_dispute_resolved => 'تم إغلاق نزاع الحجز.';

  @override
  String get booking_review_available => 'يمكنك الآن تقييم الحجز.';

  @override
  String get casting_application_changed => 'تم تحديث طلب المشاركة أو الدعوة.';

  @override
  String get collaboration_terms_changed => 'تم تحديث عرض التعاون.';

  @override
  String get collaboration_agreement_confirmed => 'تم تأكيد اتفاق التعاون.';

  @override
  String get collaboration_agreement_cancelled => 'تم إلغاء اتفاق التعاون.';

  @override
  String get collaboration_agreement_amendment_applied =>
      'تم تطبيق تعديل اتفاق التعاون.';

  @override
  String get collaboration_agreement_amendment_proposed =>
      'هناك تعديل مقترح لاتفاق التعاون.';

  @override
  String get collaboration_dispute_opened => 'تم فتح نزاع بخصوص التعاون.';

  @override
  String get collaboration_dispute_resolved => 'تم إغلاق نزاع التعاون.';

  @override
  String get collaboration_reviews_published => 'تم نشر تقييمات التعاون.';

  @override
  String get collaboration_payment_changed => 'تم تحديث حالة الدفع في التعاون.';

  @override
  String get collaboration_deliverable_changed =>
      'تم تحديث حالة التسليم في التعاون.';

  @override
  String get collaboration_review_available => 'يمكنك الآن تقييم التعاون.';

  @override
  String get collaboration_session_cancelled => 'تم إلغاء جلسة التعاون.';

  @override
  String get collaboration_session_completed => 'اكتملت جلسة التعاون.';

  @override
  String get collaboration_session_amendment_applied =>
      'تم تطبيق تعديل موعد الجلسة.';

  @override
  String get collaboration_session_amendment_proposed =>
      'هناك تعديل مقترح لموعد الجلسة.';

  @override
  String get verification_succeeded => 'تم التحقق من الحساب.';

  @override
  String get verification_failed => 'هناك تحديث لنتيجة التحقق.';

  @override
  String get notification_push_title => 'بيوتي';

  @override
  String get notification_push_body => 'لديك تحديث جديد في بيوتي.';

  @override
  String get brand_ownership_recovery_completed =>
      'اكتملت مراجعة استرداد ملكية البراند.';

  @override
  String get booking_reminder => 'اقترب موعد الحجز.';

  @override
  String get booking_deposit_hold_expiring =>
      'مهلة دفع العربون قاربت على الانتهاء.';

  @override
  String get collaboration_session_reminder => 'اقترب موعد جلسة التعاون.';

  @override
  String get collaboration_deliverable_due => 'اقترب موعد تسليم التعاون.';

  @override
  String get safety_case_decided => 'اتّخذ فريق السلامة قرارًا بشأن الحالة.';

  @override
  String get collaboration_verification_required =>
      'يلزم التحقق من الهوية قبل تأكيد التعاون.';

  @override
  String get collaboration_approvals_complete =>
      'تمت الموافقة على شروط التعاون.';

  @override
  String get casting_invitation_received => 'لديك دعوة جديدة للمشاركة.';

  @override
  String get safety_account_restriction_lifted => 'تم رفع التقييد عن حسابك.';

  @override
  String get founderCodeTitle => 'هل لديكِ كود مؤسس؟';

  @override
  String get founderCodeSubtitle =>
      'أدخلي الكود المكوّن من ٣٢ حرفاً ورقماً لحجز مقعدكِ. المطالبة بالكود لا تمنح مزايا Pro تلقائياً؛ تُفعّل المنحة بشكل مستقل بعد مراجعة التفعيل.';

  @override
  String get founderCodeFieldLabel => 'كود المؤسس';

  @override
  String get founderCodeInvalid =>
      'أدخلي كود مؤسس صحيحاً مكوّناً من ٣٢ رمزاً (0-9 و A-F).';

  @override
  String get founderCodeClaimCta => 'تفعيل الكود';

  @override
  String get founderCodeClaimSuccess =>
      'تم تسجيل مطالبتكِ بنجاح. لا تُمنح باقة Pro تلقائياً قبل التفعيل والمراجعة.';

  @override
  String get founderCodeClaimFailed =>
      'تعذّر تفعيل الكود. تحققي من صلاحيته أو انتهاء مقاعده.';

  @override
  String get brandOnboardingTitle => 'إنشاء علامتكِ التجارية';

  @override
  String get brandOnboardingStepType => 'نوع النشاط';

  @override
  String get brandOnboardingStepIdentity => 'الهوية والرابط';

  @override
  String get brandOnboardingStepMedia => 'الشعار والغلاف';

  @override
  String get brandOnboardingStepContact => 'رقم واتساب';

  @override
  String get brandOnboardingStepLocation => 'الموقع أو الفرع الأول';

  @override
  String get brandOnboardingStepService => 'أول خدمة';

  @override
  String get brandOnboardingStepPolicy => 'السياسات';

  @override
  String get brandOnboardingStepReview => 'المراجعة والنشر';

  @override
  String get brandOnboardingNext => 'التالي';

  @override
  String get brandOnboardingPrevious => 'السابق';

  @override
  String get brandOnboardingTypeMuaTitle => 'خبيرة تجميل (Makeup Artist)';

  @override
  String get brandOnboardingTypeMuaDesc =>
      'عمل فردي مع مورد شخصي يُنشأ تلقائياً باسمكِ.';

  @override
  String get brandOnboardingTypeCenterTitle => 'مركز تجميل (Beauty Center)';

  @override
  String get brandOnboardingTypeCenterDesc =>
      'إدارة فرع أو أكثر مع موارد كراسٍ وغرف قابلة للتعديل.';

  @override
  String get brandOnboardingNameLabel => 'اسم البراند';

  @override
  String get brandOnboardingSlugLabel => 'الرابط المخصّص (Slug)';

  @override
  String get brandOnboardingSlugHelper =>
      'أحرف إنجليزية صغيرة وأرقام وشرطة (٣–٤٠ رمزاً).';

  @override
  String get brandOnboardingDescriptionLabel => 'نبذة عن البراند';

  @override
  String get brandOnboardingDraftSaved =>
      'تم حفظ المسودة على الخادم ويمكنكِ المتابعة في أي وقت.';

  @override
  String get brandOnboardingResumeBanner =>
      'لديكِ مسودة براند محفوظة؛ يمكنكِ استكمال الخطوات المتبقية.';

  @override
  String get brandOnboardingLogoLabel => 'شعار البراند';

  @override
  String get brandOnboardingCoverLabel => 'صورة الغلاف';

  @override
  String get brandOnboardingPickImage => 'اختيار وضغط الصورة';

  @override
  String get brandOnboardingMediaHint =>
      'يُضغط الملف تلقائياً (الحد الأقصى 2048px للنسخة الكاملة و480px للمصغرة) مع حذف بيانات الموقع الجغرافي (EXIF).';

  @override
  String get brandOnboardingImageReady =>
      'تم تجهيز الصورة وضغطها بدون بيانات موقع.';

  @override
  String get brandOnboardingWhatsappLabel => 'رقم واتساب للأعمال';

  @override
  String get brandOnboardingBranchNameLabel => 'اسم الفرع الأول';

  @override
  String get brandOnboardingAreaLabel => 'المنطقة';

  @override
  String get brandOnboardingAddressLabel => 'العنوان التفصيلي';

  @override
  String get brandOnboardingAcceptsHome => 'قبول الزيارات المنزلية';

  @override
  String get brandOnboardingServiceNameLabel => 'اسم الخدمة الأولى';

  @override
  String get brandOnboardingCategoryLabel => 'التصنيف';

  @override
  String get brandOnboardingPriceLabel => 'السعر (ج.م)';

  @override
  String get brandOnboardingDurationLabel => 'المدة (بالدقائق)';

  @override
  String get brandOnboardingDepositModeLabel => 'سياسة العربون';

  @override
  String get brandOnboardingDepositNone => 'بدون عربون';

  @override
  String get brandOnboardingDepositFixed => 'مبلغ ثابت';

  @override
  String get brandOnboardingDepositPercent => 'نسبة مئوية';

  @override
  String get brandOnboardingDepositValueLabel => 'قيمة العربون';

  @override
  String get brandOnboardingRequiresApproval =>
      'يتطلب تأكيداً يدوياً قبل تثبيت الحجز';

  @override
  String get brandOnboardingAutoResourceMua =>
      'سيُنشأ مورد شخصي (PERSON) مرتبط بكِ تلقائياً.';

  @override
  String get brandOnboardingAutoResourceCenter =>
      'سيُنشأ مورد كرسي (CHAIR) افتراضي للفرع، ويمكنكِ تعديله لاحقاً.';

  @override
  String get brandOnboardingPolicyCancelLabel => 'ساعات الإلغاء المجاني';

  @override
  String get brandOnboardingPolicyRescheduleLabel =>
      'ساعات إعادة الجدولة المجانية';

  @override
  String get brandOnboardingPolicyInstructionsLabel =>
      'تعليمات دفع العربون (اختياري)';

  @override
  String get brandOnboardingTrustNotice =>
      'ملاحظة مهمة: نشر البراند يتيح استقبال حجوزات العميلات، لكنه لا يفتح دليل الموديلز أو الكاستينغ تلقائياً (يتطلب بوابة الثقة المهنية).';

  @override
  String get brandOnboardingPublishCta => 'نشر البراند الآن';

  @override
  String get brandOnboardingPublishedTitle => 'تم نشر علامتكِ التجارية بنجاح';

  @override
  String get brandOnboardingPublishedSubtitle =>
      'أصبح براندكِ ظاهراً للعميلات الآن. يمكنكِ إضافة حجز خارجي أو مشاركة رابط صفحتكِ.';

  @override
  String get brandOnboardingAddManualBooking => 'إضافة حجز خارجي الآن';

  @override
  String get brandOnboardingShareLinkCta => 'مشاركة رابط البراند';

  @override
  String get brandOnboardingBackToHome => 'الانتقال إلى لوحة الأعمال';

  @override
  String get brandOnboardingFixStepError =>
      'يرجى مراجعة الخطوة المحددة وإكمال الحقول المطلوبة قبل النشر.';

  @override
  String get brandOnboardingSlugInvalid =>
      'استخدمي ٣–٤٠ حرفاً إنجليزياً صغيراً أو رقماً أو شرطة (-).';

  @override
  String get brandOnboardingNameInvalid =>
      'أدخلي اسم براند بين حرفين و١٠٠ حرف.';

  @override
  String get brandOnboardingRequiredField => 'هذا الحقل مطلوب.';

  @override
  String get brandOnboardingInvalidPrice =>
      'أدخلي سعراً صحيحاً أكبر من أو يساوي صفراً.';

  @override
  String get brandOnboardingInvalidDuration =>
      'المدة يجب أن تكون بين ٥ و٦٠٠ دقيقة.';

  @override
  String get businessMoreTitle => 'المزيد وإدارة البراند';

  @override
  String get businessMoreSettings => 'إعدادات البراند والسياسات';

  @override
  String get businessMoreCatalog => 'الخدمات والتسعير';

  @override
  String get businessMoreBranches => 'الفروع وموقع العمل';

  @override
  String get businessMoreResources => 'الموارد وحظر الأوقات';

  @override
  String get businessMoreTeam => 'الفريق والصلاحيات';

  @override
  String get businessMorePortfolio => 'معرض الأعمال';

  @override
  String get businessMorePlan => 'الخطة والمنح الترويجية';

  @override
  String get businessMoreShareLink => 'مشاركة رابط البراند';

  @override
  String get businessMoreAccount => 'حسابي وتبديل الدور';

  @override
  String get businessMoreTrustCard => 'حالة الثقة المهنية';

  @override
  String get businessMoreTrustRequest => 'طلب الوصول المهني';

  @override
  String get brandSettingsTitle => 'إعدادات البراند والسياسات';

  @override
  String get brandSettingsSlugReadOnly =>
      'لا يمكن تعديل الرابط المخصّص (Slug) بعد نشر البراند حفاظاً على الروابط المشاركة.';

  @override
  String get brandSettingsSaveIdentity => 'حفظ الهوية';

  @override
  String get brandSettingsPublishState => 'حالة النشر';

  @override
  String get brandSettingsPauseCta => 'إيقاف البراند مؤقتاً';

  @override
  String get brandSettingsResumeCta => 'إعادة نشر البراند';

  @override
  String get brandSettingsPolicySection => 'السياسة النشطة';

  @override
  String get brandSettingsPublishPolicy => 'نشر إصدار سياسة جديد';

  @override
  String get brandSettingsSavedToast => 'تم حفظ إعدادات البراند بنجاح.';

  @override
  String get shareLinkTitle => 'رابط مشاركة البراند';

  @override
  String get shareLinkDescription =>
      'شاركي رابط صفحتكِ العامة مباشرة مع العميلات عبر واتساب أو وسائل التواصل.';

  @override
  String get shareLinkCopyCta => 'نسخ الرابط';

  @override
  String get shareLinkCopied => 'تم نسخ الرابط.';

  @override
  String get shareLinkShareCta => 'مشاركة الرابط';

  @override
  String get shareLinkRotateCta => 'تجديد الرابط';

  @override
  String get shareLinkRotateNote =>
      'تجديد الرابط يلغي الرابط السابق ويصدر رابطاً جديداً فوراً.';

  @override
  String get branchesTitle => 'الفروع وموقع العمل';

  @override
  String get branchesMuaTitle => 'موقع العمل الأساسي';

  @override
  String get branchesAddCta => 'إضافة فرع جديد';

  @override
  String get branchesTimezoneNote =>
      'التوقيت المعتمد للعرض والحجز: القاهرة (Africa/Cairo)';

  @override
  String get branchesQuotaExceeded =>
      'وصلتِ للحد الأقصى للفروع في خطتكِ الحالية. تبقى الفروع القائمة كما هي بدون أي حذف.';

  @override
  String get branchesHoursSection => 'ساعات العمل الأسبوعية';

  @override
  String get branchesAddInterval => 'إضافة فترة عمل';

  @override
  String get branchesHoursOverlapError =>
      'يوجد تداخل بين فترتي عمل في نفس اليوم. عدّلي الأوقات قبل الحفظ.';

  @override
  String get branchesCoverageSection => 'مناطق التغطية للزيارة المنزلية';

  @override
  String get branchesAddCoverage => 'إضافة منطقة تغطية';

  @override
  String get branchesTravelFeeLabel => 'رسوم الانتقال (ج.م)';

  @override
  String get branchesTravelBufferLabel => 'وقت الانتقال (دقيقة)';

  @override
  String get branchesSavedToast => 'تم حفظ بيانات الفرع بنجاح.';

  @override
  String get catalogTitle => 'الخدمات والتسعير';

  @override
  String get catalogAddService => 'إضافة خدمة';

  @override
  String get catalogPriceEditNotice =>
      'التعديلات على السعر أو المدة لا تؤثر على الحجوزات القائمة.';

  @override
  String get catalogMissingResourceRuleError =>
      'لا يمكن تفعيل الخدمة في هذا الفرع بدون قاعدة مورد واحدة على الأقل.';

  @override
  String get catalogResourceTypeLabel => 'نوع المورد المطلوب';

  @override
  String get catalogPrepBufferLabel => 'وقت تجهيز قبل الخدمة (د)';

  @override
  String get catalogCleanupBufferLabel => 'وقت تنظيف بعد الخدمة (د)';

  @override
  String get catalogMaxQuantityLabel => 'أقصى عدد في الحجز';

  @override
  String get catalogHoldPolicyLabel => 'سياسة الحجز المؤقت';

  @override
  String get catalogActiveLabel => 'مفعّلة في هذا الفرع';

  @override
  String get catalogSavedToast => 'تم حفظ إعدادات الخدمة بنجاح.';

  @override
  String get resourcesTitle => 'الموارد وحظر الأوقات';

  @override
  String get resourcesDescription =>
      'إدارة الكراسي والغرف والأماكن المتاحة للحجز وفترات الإغلاق (لا تُستخدم هذه الشاشة لإدارة ورديات الموظفين).';

  @override
  String get resourcesAddCta => 'إضافة مورد';

  @override
  String get resourcesNameLabel => 'اسم المورد';

  @override
  String get resourcesCapacityLabel => 'السعة (وحدات)';

  @override
  String get resourcesConflictBanner =>
      'توجد حجوزات مؤكدة متعارضة مع التعديل أو فترة الحظر؛ لا تُلغى تلقائياً ويجب مراجعتها يدوياً.';

  @override
  String get timeBlocksSection => 'فترات حظر الأوقات';

  @override
  String get timeBlocksAddCta => 'إضافة فترة حظر';

  @override
  String get timeBlocksRemoveCta => 'إزالة الحظر';

  @override
  String get timeBlocksBranchWide => 'على مستوى الفرع بالكامل';

  @override
  String get resourcesSavedToast => 'تم حفظ المورد بنجاح.';

  @override
  String get teamTitle => 'الفريق والصلاحيات';

  @override
  String get teamInviteCta => 'إنشاء رابط دعوة مدير';

  @override
  String get teamInviteNote =>
      'تتم مشاركة رابط الدعوة يدوياً عبر واتساب أو قائمة المشاركة ولا تُرسل رسائل نصية تلقائية.';

  @override
  String get teamInviteReadyTitle => 'رابط الدعوة جاهز للمشاركة';

  @override
  String get teamInviteShareCta => 'مشاركة رابط الدعوة';

  @override
  String get teamInviteCopyCta => 'نسخ الرابط';

  @override
  String get teamInviteCopied => 'تم نسخ رابط الدعوة.';

  @override
  String get teamQuotaExceeded =>
      'وصلتِ للحد الأقصى للمديرين في خطتكِ الحالية. تبقى الصلاحيات الحالية كما هي.';

  @override
  String get teamEmptyState => 'لا يوجد أعضاء فريق مضافون بعد.';

  @override
  String get teamRoleOwner => 'مالك';

  @override
  String get teamRoleManager => 'مدير';

  @override
  String get teamStatusActive => 'نشط';

  @override
  String get teamStatusInvited => 'مدعو (بانتظار القبول)';

  @override
  String get teamStatusRevoked => 'ملغى';

  @override
  String get teamManagePermissions => 'تعديل الصلاحيات';

  @override
  String get teamRevokeCta => 'إلغاء العضوية';

  @override
  String get teamRevokeConfirmTitle => 'إلغاء عضوية المدير';

  @override
  String get teamRevokeConfirmBody =>
      'سيتم إيقاف وصول هذا العضو فوراً لجميع الفروع.';

  @override
  String get teamPermissionsSaved => 'تم حفظ الصلاحيات بنجاح.';

  @override
  String get teamRevokedToast => 'تم إلغاء العضوية بنجاح.';

  @override
  String get teamBranchLabel => 'الفرع';

  @override
  String get teamGroupBookings => 'الحجوزات';

  @override
  String get teamGroupDeposits => 'العربون';

  @override
  String get teamGroupServices => 'الخدمات';

  @override
  String get teamGroupPricing => 'التسعير';

  @override
  String get teamGroupResources => 'الموارد';

  @override
  String get teamGroupMedia => 'المعرض والوسائط';

  @override
  String get teamGroupCrm => 'العملاء';

  @override
  String get teamGroupReviews => 'التقييمات';

  @override
  String get teamGroupCollabs => 'التعاونات';

  @override
  String get lookPreviewBookCta => 'احجزي موعدك';

  @override
  String get lookPreviewViewServicesCta => 'عرض الخدمات';

  @override
  String lookPreviewDurationMinutes(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get portfolioManageTitle => 'معرض الأعمال';

  @override
  String portfolioQuotaLabel(int used, int max) {
    return 'الإطلالات المنشورة: $used من $max';
  }

  @override
  String get portfolioQuotaExceeded =>
      'وصلتِ للحد الأقصى للإطلالات المنشورة في خطتكِ الحالية. تبقى الأعمال المنشورة كما هي.';

  @override
  String get portfolioUploadImageCta => 'رفع صورة جديدة';

  @override
  String get portfolioUploadVideoCta => 'رفع فيديو';

  @override
  String get portfolioUploadSuccess => 'تم رفع الإطلالة وحفظها كمسودة.';

  @override
  String get portfolioUploadFailed =>
      'تعذّر رفع الصورة. يمكنكِ إعادة المحاولة بنفس الطلب.';

  @override
  String get portfolioRetryUploadCta => 'إعادة المحاولة';

  @override
  String get portfolioFilterAll => 'الكل';

  @override
  String get portfolioFilterDraft => 'مسودة';

  @override
  String get portfolioFilterPublished => 'منشورة';

  @override
  String get portfolioFilterHidden => 'مخفية';

  @override
  String get portfolioEmptyState => 'لا توجد إطلالات في هذا التصنيف حالياً.';

  @override
  String get portfolioUntitled => 'إطلالة بدون عنوان';

  @override
  String get portfolioEditCta => 'تعديل';

  @override
  String get portfolioPreviewAsClient => 'معاينة كعميلة';

  @override
  String get portfolioPublishCta => 'نشر الإطلالة';

  @override
  String get portfolioHideCta => 'إخفاء';

  @override
  String get portfolioItemTitleLabel => 'عنوان الإطلالة';

  @override
  String get portfolioItemCaptionLabel => 'وصف مختصر';

  @override
  String get portfolioNoCategory => 'بدون تصنيف';

  @override
  String get portfolioLinkServicesLabel => 'ربط بخدمات الفروع';

  @override
  String get portfolioSavedToast => 'تم حفظ تعديلات الإطلالة بنجاح.';

  @override
  String get portfolioPublishedToast => 'تم نشر الإطلالة بنجاح.';

  @override
  String get portfolioHiddenToast => 'تم إخفاء الإطلالة.';

  @override
  String get portfolioRightsTitle => 'إقرار الحقوق والموافقة';

  @override
  String get portfolioRightsFallbackBody =>
      'أقر بأنني أملك حقوق استخدام الصورة وحصلت على موافقة جميع الأشخاص الظاهرين فيها.';

  @override
  String get portfolioRightsDocMissing =>
      'تعذّر تحميل مستند إقرار الحقوق المنشور حالياً.';

  @override
  String get portfolioRightsSubjectsConsent =>
      'أؤكد الحصول على موافقة جميع الأشخاص الظاهرين في الصورة.';

  @override
  String get portfolioRightsPhotographerConsent =>
      'أؤكد امتلاك حقوق النشر من المصوّر/الجهة المنتجة.';

  @override
  String get planStatusTitle => 'الخطة والمنح الترويجية';

  @override
  String get planCurrentSourceLabel => 'مصدر الباقة الحالية';

  @override
  String get planSourceFree => 'الباقة المجانية';

  @override
  String get planSourceGrant => 'منحة ترويجية مفعّلة';

  @override
  String get planSourceTrial => 'فترة تجريبية';

  @override
  String get planSourcePaid => 'اشتراك مدفوع';

  @override
  String planDaysRemaining(int days) {
    return 'متبقي $days يوم';
  }

  @override
  String get planExpiredGrantTitle => 'انتهت المنحة الترويجية السابقة';

  @override
  String get planExpiredGrantBody =>
      'تبقى بياناتك وأعمالك المنشورة محفوظة كما هي. تُوقَف فقط الإجراءات الجديدة التي تتجاوز حدود الباقة المجانية، ولا تُخصم أي رسوم تلقائياً.';

  @override
  String get planLimitsTitle => 'الحدود والاستخدام الحالي';

  @override
  String get planLimitPortfolio => 'الإطلالات المنشورة';

  @override
  String get planLimitBranches => 'الفروع';

  @override
  String get planLimitManagers => 'المديرون';

  @override
  String get planLimitCastings => 'الكاستينغ المنشور هذا الشهر';

  @override
  String get planLimitInsights => 'مستوى التحليلات';

  @override
  String get planInsightsBasic => 'أساسية';

  @override
  String get planInsightsExtended => 'ممتدة (90 يوماً)';

  @override
  String get planPostExpiryTitle => 'ماذا يحدث بعد انتهاء أي منحة؟';

  @override
  String get planPostExpiryBody =>
      'تبقى بياناتك وحجوزاتك وأعمالك كما هي، وتُمنع فقط الإجراءات الجديدة التي تتجاوز الحد المجاني، ولا تُخصم أي رسوم تلقائياً.';

  @override
  String get planSubscriptionsDisabledNote =>
      'الاشتراكات المدفوعة غير مفعّلة حالياً في هذا الإصدار. لا توجد أي أسعار نهائية أو عمليات شراء داخل التطبيق.';

  @override
  String get homeNotificationsLabel => 'الإشعارات';

  @override
  String get homeGuestBannerTitle => 'تصفّحي بحرية بدون تسجيل دخول';

  @override
  String get homeGuestBannerBody =>
      'اكتشفي الإطلالات والخبراء، وسجّلي دخولك فقط عند إتمام الحجز.';

  @override
  String get homeSignInCta => 'تسجيل الدخول';

  @override
  String get homeAllAreas => 'كل المناطق';

  @override
  String get homeRebookTitle => 'إعادة الحجز';

  @override
  String homeRebookBody(String code) {
    return 'حجزك السابق $code';
  }

  @override
  String get homeRebookCta => 'احجزي مجدداً';

  @override
  String get homeCategoriesTitle => 'التصنيفات';

  @override
  String get homeCategoriesEmpty => 'لا توجد تصنيفات متاحة حالياً.';

  @override
  String get homeCollectionsTitle => 'مجموعات مختارة';

  @override
  String get homeTrendingLooksTitle => 'أحدث الإطلالات';

  @override
  String get homeTrendingLooksEmpty =>
      'لا توجد إطلالات منشورة في هذه المنطقة حالياً.';

  @override
  String get homeLookFallbackTitle => 'إطلالة';

  @override
  String get homeArtistsTitle => 'خبيرات التجميل';

  @override
  String get homeArtistsEmpty =>
      'لا توجد خبيرات تجميل متاحات في هذه المنطقة حالياً.';

  @override
  String get homeCentersTitle => 'مراكز التجميل';

  @override
  String get homeCentersEmpty =>
      'لا توجد مراكز تجميل متاحة في هذه المنطقة حالياً.';

  @override
  String get exploreTitle => 'استكشفي';

  @override
  String get exploreFilterButton => 'تصفية النتائج';

  @override
  String get exploreSearchHint => 'ابحثي عن إطلالة أو خبيرة أو مركز';

  @override
  String get exploreTabLooks => 'الإطلالات';

  @override
  String get exploreTabBrands => 'العلامات';

  @override
  String get exploreAllCategories => 'الكل';

  @override
  String get exploreEmptyMessage => 'لا توجد نتائج مطابقة للبحث الحالي.';

  @override
  String get exploreResetFilters => 'إعادة ضبط الفلاتر';

  @override
  String exploreVerifiedRating(String average, int count) {
    return 'تقييم موثّق: $average ($count تقييم)';
  }

  @override
  String get exploreInsufficientRatings => 'لا توجد تقييمات كافية بعد';

  @override
  String get exploreLoadMore => 'المزيد';

  @override
  String get exploreFilterTitle => 'تصفية النتائج';

  @override
  String get exploreFilterAvailabilityNote =>
      'يُتحقّق من التوافر الدقيق أثناء خطوة الحجز.';

  @override
  String get exploreLocationModeLabel => 'مكان تقديم الخدمة';

  @override
  String get exploreAllLocations => 'الكل';

  @override
  String get exploreLocationInBranch => 'داخل الفرع';

  @override
  String get exploreLocationHome => 'زيارة منزلية';

  @override
  String get explorePriceMinLabel => 'الحد الأدنى للسعر';

  @override
  String get explorePriceMaxLabel => 'الحد الأقصى للسعر';

  @override
  String get exploreApplyFilters => 'تطبيق الفلاتر';

  @override
  String get lookDetailTitle => 'تفاصيل الإطلالة';

  @override
  String get lookDetailSaveLabel => 'حفظ الإطلالة';

  @override
  String get lookDetailShareLabel => 'مشاركة الإطلالة';

  @override
  String get lookDetailReportLabel => 'إبلاغ عن المحتوى';

  @override
  String get lookDetailBranchLabel => 'اختاري الفرع المتاح';

  @override
  String get lookDetailOtherWorksTitle => 'أعمال أخرى للعلامة';

  @override
  String get brandProfileTitle => 'ملف العلامة';

  @override
  String get brandProfileSaveLabel => 'حفظ العلامة';

  @override
  String get brandProfileShareLabel => 'مشاركة رابط العلامة';

  @override
  String get brandProfileTabServices => 'الخدمات';

  @override
  String get brandProfileTabWorks => 'الأعمال';

  @override
  String get brandProfileTabReviews => 'التقييمات';

  @override
  String get brandProfileTabBranches => 'الفروع';

  @override
  String get brandProfileUnavailable => 'غير متاح حاليًا';

  @override
  String get brandProfileWhatsappCta => 'تواصل عبر واتساب';

  @override
  String brandProfileWhatsappPrefill(String brandName) {
    return 'مرحباً، أرغب في الاستفسار عن خدمات $brandName.';
  }

  @override
  String get brandProfilePriceDiffersByBranch => 'السعر يختلف حسب الفرع';

  @override
  String get brandProfileNoServices =>
      'لا توجد خدمات متاحة في هذا الفرع حالياً.';

  @override
  String get brandProfileDepositRequired => 'يتطلب عربوناً';

  @override
  String get brandProfileApprovalRequired => 'يتطلب موافقة';

  @override
  String get brandProfileNoWorks => 'لا توجد أعمال منشورة حالياً.';

  @override
  String get brandProfileHomeCoverageTitle => 'مناطق التغطية المنزلية';

  @override
  String get bookingWizardTitle => 'حجز موعد';

  @override
  String get bookingSuccessTitle => 'تم إرسال طلب الحجز بنجاح';

  @override
  String bookingSuccessStatus(String status) {
    return 'حالة الحجز الحالية: $status';
  }

  @override
  String get bookingPaymentOutsideApp => 'الدفع يتم خارج التطبيق';

  @override
  String get bookingViewDetailsCta => 'عرض تفاصيل الحجز';

  @override
  String get bookingDecreaseQty => 'تقليل العدد';

  @override
  String get bookingIncreaseQty => 'زيادة العدد';

  @override
  String get bookingAddressLabel => 'العنوان التفصيلي';

  @override
  String get bookingAddressPrivacyNote =>
      'لا يظهر عنوانك التفصيلي للبراند إلا بعد تأكيد الحجز.';

  @override
  String get bookingModeParallel => 'متوازي';

  @override
  String get bookingModeSequential => 'متتابع';

  @override
  String get bookingLoadSlotsCta => 'عرض الأوقات المتاحة';

  @override
  String get bookingNoSlotsAvailable => 'لا توجد أوقات متاحة في هذا اليوم.';

  @override
  String get bookingSequentialAltBadge =>
      'خطة متتابعة بديلة — يرجى مراجعة الأوقات قبل المتابعة.';

  @override
  String get bookingAcceptSequentialAlt =>
      'أوافق على تنفيذ الخدمات بشكل متتابع في هذا الموعد.';

  @override
  String get bookingSubtotalLabel => 'المجموع الفرعي';

  @override
  String get bookingTravelFeeLabel => 'رسوم الانتقال';

  @override
  String get bookingTotalLabel => 'الإجمالي';

  @override
  String get bookingDepositLabel => 'العربون المطلوب';

  @override
  String get bookingApprovalNote => 'سيتم تأكيد الحجز بعد موافقة البراند.';

  @override
  String get bookingDepositInstructionsAfterApproval =>
      'تظهر تعليمات تحويل العربون بعد موافقة العلامة على طلب الحجز.';

  @override
  String bookingSuccessReference(String bookingId) {
    return 'رقم الحجز: $bookingId';
  }

  @override
  String get bookingDraftSaveFailedNotice =>
      'تعذّر حفظ الاختيارات مؤقتاً على الجهاز؛ يمكنكِ المتابعة بعد تسجيل الدخول.';

  @override
  String get bookingNotesLabel => 'ملاحظات إضافية';

  @override
  String get bookingAcceptNewPriceCta => 'قبول السعر الجديد';

  @override
  String get bookingSubmitCta => 'تأكيد طلب الحجز';

  @override
  String get bookingDraftExpired =>
      'انتهت صلاحية المسودة السابقة. يرجى إعادة اختيار الموعد.';

  @override
  String get bookingSlotTaken =>
      'الموعد المختار لم يعد متاحاً. اختاري وقتاً بديلاً.';

  @override
  String get bookingPriceChanged =>
      'تغيّر السعر منذ اختيارك الموعد. راجعي السعر الجديد للمتابعة.';

  @override
  String get bookingOfflineBlocked =>
      'لا يمكن إرسال الحجز أثناء انقطاع الاتصال. أعيدي المحاولة عند توفر الإنترنت.';

  @override
  String get clientBookingsTitle => 'حجوزاتي';

  @override
  String get clientBookingsTabUpcoming => 'القادمة';

  @override
  String get clientBookingsTabPast => 'السابقة';

  @override
  String get clientBookingsGuestPrompt => 'سجّلي دخولك لعرض حجوزاتك ومتابعتها.';

  @override
  String get clientBookingsEmpty => 'لا توجد حجوزات في هذا القسم حالياً.';

  @override
  String get clientBookingDetailTitle => 'تفاصيل الحجز';

  @override
  String get clientBookingDepositTitle => 'حالة العربون';

  @override
  String get clientBookingMarkDepositSentCta => 'أرسلت العربون';

  @override
  String get clientBookingAckRefundCta => 'تأكيد استلام الاسترداد';

  @override
  String get clientBookingDepositReferenceLabel => 'رقم مرجع التحويل (اختياري)';

  @override
  String get clientBookingDepositMarkedToast =>
      'تم تسجيل إبلاغك بإرسال العربون.';

  @override
  String get clientBookingRescheduleCta => 'إعادة جدولة';

  @override
  String get clientBookingRescheduleKeepOriginalNote =>
      'يُحتفظ بالموعد الأصلي حتى تأكيد الجديد.';

  @override
  String get clientBookingRescheduleFailedKept =>
      'تعذّر تغيير الموعد. تم الاحتفاظ بموعدك الأصلي.';

  @override
  String get clientBookingCancelCta => 'إلغاء الحجز';

  @override
  String get clientBookingCancelConfirmBody =>
      'هل أنت متأكدة من إلغاء هذا الحجز وفق السياسة المطبقة؟';

  @override
  String get clientBookingAckCompletionCta => 'تأكيد إتمام الخدمة';

  @override
  String get clientBookingReviewCta => 'إضافة تقييم';

  @override
  String get clientBookingDisputeCta => 'الإبلاغ عن مشكلة';

  @override
  String get savesTitle => 'المحفوظات';

  @override
  String get savesTabProfessionals => 'المحترفات والمراكز';

  @override
  String get savesGuestPrompt => 'سجّلي دخولك لعرض المحفوظات الخاصة بك.';

  @override
  String get savesEmpty => 'لا توجد عناصر محفوظة حالياً.';

  @override
  String get savesUnavailableItem => 'لم يعد متاحًا';

  @override
  String get savesRemoveCta => 'إزالة';

  @override
  String get savesRecentlyViewedTitle => 'شاهدتِه مؤخراً (على هذا الجهاز فقط)';

  @override
  String get rebookCurrentPricesBanner =>
      'الأسعار والتوافر وفق التحديث الحالي. لا تُنسخ حالة العربون السابقة.';

  @override
  String rebookRemovedServicesWarning(String services) {
    return 'خدمات لم تعد متاحة: $services';
  }

  @override
  String get reviewSheetTitle => 'تقييم الخدمة';

  @override
  String get reviewBodyLabel => 'اكتبي رأيك (اختياري)';

  @override
  String get reviewSubmitCta => 'إرسال التقييم';

  @override
  String get reviewMaxLengthError => 'يجب ألا يتجاوز التقييم ١٠٠٠ حرف.';

  @override
  String get reviewSubmittedToast => 'تم إرسال تقييمك بنجاح.';

  @override
  String get reviewReportTitle => 'الإبلاغ عن تقييم';

  @override
  String get reviewReportNoteLabel => 'تفاصيل إضافية (اختياري)';

  @override
  String get reviewReportSubmitCta => 'إرسال البلاغ';

  @override
  String get reviewReportedToast => 'تم إرسال البلاغ لفريق السلامة.';

  @override
  String get todayTitle => 'اليوم';

  @override
  String get todayAllBranches => 'كل الفروع';

  @override
  String get todayGrantExpiringBanner =>
      'تنتهي المنحة الترويجية خلال أقل من ١٤ يوماً. راجعي تفاصيل الخطة.';

  @override
  String todayBookingsHeroCount(int count) {
    return '$count حجز اليوم';
  }

  @override
  String get todayQuickManualBooking => 'إضافة حجز خارجي';

  @override
  String get todayQuickBlockTime => 'حظر وقت';

  @override
  String get todayQuickShareLink => 'مشاركة رابط البراند';

  @override
  String get todayCountersTitle => 'عدد الحجوزات حسب المصدر';

  @override
  String get todayOriginMarketplace => 'السوق';

  @override
  String get todayOriginShareLink => 'رابط البراند';

  @override
  String get todayOriginManual => 'خارجي';

  @override
  String get todayNeedsActionTitle => 'يحتاج إجراء اليوم';

  @override
  String get todayNoActionsEmpty => 'لا توجد إجراءات مطلوبة اليوم.';

  @override
  String get todayActionApproval => 'بانتظار الموافقة';

  @override
  String get todayActionDeposit => 'بانتظار تأكيد العربون';

  @override
  String get todayActionHoldExpiring => 'مهلة العربون قاربت على الانتهاء';

  @override
  String get calendarTitle => 'التقويم الموحّد';

  @override
  String get calendarDay => 'يوم';

  @override
  String get calendarWeek => 'أسبوع';

  @override
  String get calendarEmpty => 'لا توجد مواعيد أو فترات حظر في هذه الفترة.';

  @override
  String get manualBookingTitle => 'إضافة حجز خارجي';

  @override
  String get manualBookingCreatedTitle => 'تم تسجيل الحجز الخارجي';

  @override
  String get manualBookingNoCommissionNotice =>
      'هذا الحجز الخارجي لا ينشئ حساب عميلة أو تقييماً أو عمولة.';

  @override
  String get manualBookingCustomerNameLabel => 'اسم العميلة';

  @override
  String get manualBookingPhoneOptionalLabel => 'رقم الهاتف (اختياري)';

  @override
  String get manualBookingChannelLabel => 'قناة الحجز';

  @override
  String get manualBookingDepositVerifiedLabel =>
      'تم استلام العربون مسبقاً (تحقق يدوي)';

  @override
  String get manualBookingDepositPermissionNote =>
      'يتطلب تسجيل استلام العربون صلاحية DEPOSITS_VERIFY؛ سيُحفظ كمنتظر للعربون.';

  @override
  String get manualBookingSubmitCta => 'حفظ الحجز الخارجي';

  @override
  String get businessBookingsTitle => 'حجوزات البراند';

  @override
  String get bookingAdminConfirmCta => 'تأكيد الحجز';

  @override
  String get bookingAdminRejectCta => 'رفض الطلب';

  @override
  String get bookingAdminVerifyDepositCta => 'تأكيد استلام العربون يدوياً';

  @override
  String get bookingAdminDepositFailedCta => 'تسجيل تعذّر العربون';

  @override
  String get bookingAdminMarkRefundPendingCta => 'بدء استرداد العربون';

  @override
  String get bookingAdminMarkRefundedCta => 'تأكيد إرسال الاسترداد';

  @override
  String get bookingAdminCompleteCta => 'إتمام الخدمة';

  @override
  String get bookingAdminNoShowCta => 'تسجيل عدم حضور';

  @override
  String get crmTitle => 'العملاء (CRM)';

  @override
  String get crmPurposeNotice =>
      'تُستخدم بيانات العميلة لإدارة حجوزاتها لدى البراند فقط';

  @override
  String get crmSearchHint => 'ابحثي بالاسم';

  @override
  String get crmAddCustomerCta => 'إضافة عميلة يدوياً';

  @override
  String get crmEmpty => 'لا توجد عميلات مسجّلات بعد.';

  @override
  String get crmErasedLabel => 'عميلة محذوفة';

  @override
  String get crmBookForCustomerCta => 'حجز لهذه العميلة';

  @override
  String get crmEraseCta => 'حذف البيانات';

  @override
  String get crmEraseConfirmBody =>
      'سيتم إخفاء اسم العميلة وحذف رقم هاتفها مع الاحتفاظ بسجل الحجوزات باسم عميلة محذوفة.';

  @override
  String get reviewsManageTitle => 'إدارة التقييمات';

  @override
  String get reviewsManageReplyCta => 'رد على التقييم';

  @override
  String get insightsTitle => 'تحليلات البراند';

  @override
  String get insightsNoGuaranteedEarnings =>
      'هذه الأرقام للمتابعة فقط ولا تضمن أرباحاً محددة.';

  @override
  String get insights30d => '30 يوماً';

  @override
  String get insights90d => '90 يوماً';

  @override
  String get insightsExternalLabel => 'خارج المنصة';

  @override
  String get insightsConfirmed => 'مؤكدة';

  @override
  String get insightsCompleted => 'مكتملة';

  @override
  String get insightsCancelled => 'ملغاة';

  @override
  String get insightsNoShow => 'عدم حضور';

  @override
  String get insightsPending => 'بانتظار الموافقة';

  @override
  String get insightsReturningPct => 'نسبة العميلات العائدات';

  @override
  String get insightsOccupancyPct => 'نسبة الإشغال';

  @override
  String get activityLogTitle => 'سجل نشاط البراند';

  @override
  String get activityLogEmpty => 'لا توجد أنشطة مسجّلة حتى الآن.';

  @override
  String get businessMoreBookings => 'حجوزات البراند';

  @override
  String get businessMoreCrm => 'العملاء (CRM)';

  @override
  String get businessMoreReviews => 'إدارة التقييمات';

  @override
  String get businessMoreInsights => 'تحليلات البراند';

  @override
  String get businessMoreActivity => 'سجل النشاط';

  @override
  String get collabHubTitle => 'التعاونات';

  @override
  String get collabHubTrustGateTitle => 'الوصول المهني والتعاونات';

  @override
  String get collabHubPublishNotTrust =>
      'نشر البراند لا يمنح الوصول المهني تلقائيًا';

  @override
  String get collabHubRequestAccessCta => 'طلب الوصول المهني';

  @override
  String get collabHubRequestSentToast => 'تم إرسال طلب الوصول المهني بنجاح.';

  @override
  String get collabHubPendingReviewTitle => 'طلبك قيد المراجعة';

  @override
  String get collabHubPendingReviewBody =>
      'يقوم فريق السلامة بمراجعة بيانات البراند. لا يمكنك تفعيل الوصول المهني يدوياً.';

  @override
  String get collabHubRestrictedTitle => 'الوصول المهني مقيّد';

  @override
  String get collabHubRestrictedBody =>
      'تم تقييد أو إلغاء الوصول المهني لهذا البراند. يمكنك تقديم اعتراض من مركز السلامة.';

  @override
  String get collabHubAppealCta => 'تقديم اعتراض';

  @override
  String get collabHubChecklistTitle => 'قائمة التحقق التلقائي';

  @override
  String get collabHubChecklistPass => 'مستوفى';

  @override
  String get collabHubChecklistFail => 'غير مستوفى';

  @override
  String get collabHubNoChecksYet =>
      'لم تُجرَ فحوصات تلقائية بعد. أرسلي طلب الوصول المهني لبدء التقييم.';

  @override
  String get collabHubSectionCastings => 'الكاستينغ';

  @override
  String get collabHubSectionDirectory => 'دليل الموديلز';

  @override
  String get collabHubSectionApplications => 'الطلبات والدعوات';

  @override
  String get collabHubSectionSessions => 'الجلسات والاتفاقات';

  @override
  String get todayCollabSummaryTitle => 'التعاونات';

  @override
  String get todayCollabPendingApps => 'طلبات معلّقة';

  @override
  String get todayCollabAwaitingSign => 'بانتظار التوقيع';

  @override
  String get todayCollabDeliverablesDue => 'تسليمات مستحقة';

  @override
  String get todayCollabUpcomingSessions => 'جلسات قادمة';

  @override
  String get directoryTitle => 'دليل الموديلز';

  @override
  String get directoryFiltersTitle => 'تصفية الدليل';

  @override
  String get directoryOpenCallOnly => 'مفتوحة للتعاون فقط';

  @override
  String get directoryWorkTypeHint => 'نوع العمل (مثال: عرائس، تصوير)';

  @override
  String get directoryCompAll => 'الكل';

  @override
  String get directoryCompPaid => 'مدفوع';

  @override
  String get directoryCompTfp => 'TFP';

  @override
  String get directoryCompNegotiable => 'قابل للتفاوض';

  @override
  String get directoryEmpty => 'لا توجد نتائج مطابقة في دليل الموديلز حالياً.';

  @override
  String get directoryQuotaTitle => 'وصلتِ للحد اليومي لعرض الدليل';

  @override
  String get directoryQuotaBody =>
      'يمكنكِ معاودة البحث والمشاهدة بعد إعادة تعيين الحد اليومي.';

  @override
  String directoryQuotaResetAt(String time) {
    return 'موعد إعادة التعيين: $time';
  }

  @override
  String get directoryEligibleReady => 'جاهزة للتأكيد';

  @override
  String get directoryEligiblePending => 'قيد المراجعة';

  @override
  String get directoryOpenCallBadge => 'مفتوحة للتعاون';

  @override
  String get directoryProfileTitle => 'ملف الموديل';

  @override
  String get directoryInviteCta => 'دعوة لكاستينج';

  @override
  String get directoryInviteCreateNewCta => 'إنشاء كاستينج بدعوة خاصة';

  @override
  String get directoryInviteNoCastings =>
      'لا توجد كاستينغ نشطة حالياً. يمكنك إنشاء كاستينج بدعوة خاصة.';

  @override
  String get directoryInviteSentToast => 'تم إرسال الدعوة بنجاح.';

  @override
  String get directoryPortfolioTitle => 'معرض الأعمال';

  @override
  String get directoryPortfolioEmpty => 'لا توجد صور مضافة في المعرض حالياً.';

  @override
  String get directoryOpenCallTitle => 'إعلان الاستعداد للتعاون';

  @override
  String get directoryRatingTitle => 'تقييم التعاونات';

  @override
  String directoryRatingValue(String average, int count) {
    return '$average ($count تقييم)';
  }

  @override
  String get directoryBlockCta => 'حظر';

  @override
  String get directoryReportCta => 'إبلاغ';

  @override
  String get directoryCapReached => 'تم الوصول للحد الأقصى لصفحات الدليل.';

  @override
  String get castingsTitle => 'الكاستينغ';

  @override
  String get castingsCreateCta => 'إنشاء كاستينغ';

  @override
  String get castingsEditTitle => 'تعديل الكاستينغ';

  @override
  String get castingsEmpty => 'لا توجد كاستينغ مسجّلة بعد.';

  @override
  String get castingsFilledBadge => 'اكتمل العدد';

  @override
  String get castingsPendingReviewNote =>
      'يظهر هذا الكاستينغ للبراند فقط حتى إتمام مراجعة الكاستينغ الأول من فريق السلامة.';

  @override
  String get castingsChangesRequestedTitle => 'مطلوب تعديلات من فريق السلامة';

  @override
  String get castingsRejectedTitle => 'تم رفض نشر الكاستينغ';

  @override
  String get castingsQuotaExceeded =>
      'وصلتِ للحد الشهري لنشر الكاستينغ في خطتك الحالية.';

  @override
  String get castingsStepIdea => 'الفكرة والوصف';

  @override
  String get castingsStepVenue => 'المكان والوقت';

  @override
  String get castingsStepTerms => 'الموديلز والمقابل';

  @override
  String get castingsTitleLabel => 'عنوان الكاستينغ';

  @override
  String get castingsDescriptionLabel => 'وصف الكاستينغ';

  @override
  String get castingsWorkTypeLabel => 'نوع العمل';

  @override
  String get castingsVenueTypeLabel => 'نوع المكان المهني';

  @override
  String get castingsVenueStudio => 'استوديو';

  @override
  String get castingsVenueSalon => 'مقر الصالون';

  @override
  String get castingsVenueProfessional => 'مكان مهني مرخّص';

  @override
  String get castingsVenueNameLabel => 'اسم المكان';

  @override
  String get castingsVenueAddressLabel => 'العنوان التفصيلي للمكان';

  @override
  String get castingsBranchLabel => 'الفرع';

  @override
  String get castingsAreaLabel => 'المنطقة';

  @override
  String get castingsStartsAtLabel => 'تاريخ ووقت البدء';

  @override
  String get castingsEndsAtLabel => 'تاريخ ووقت الانتهاء';

  @override
  String get castingsSlotsLabel => 'عدد الموديلز المطلوب';

  @override
  String get castingsCompSummaryLabel => 'ملخص المقابل';

  @override
  String get castingsVisibilityLabel => 'نطاق الظهور';

  @override
  String get castingsVisibilityPublic => 'مفتوح للموديلز المؤهلات';

  @override
  String get castingsVisibilityInviteOnly => 'بدعوة خاصة فقط';

  @override
  String get castingsSaveDraftCta => 'حفظ كمسودة';

  @override
  String get castingsPublishCta => 'نشر الكاستينغ';

  @override
  String get castingsSubmitReviewCta => 'إرسال للمراجعة';

  @override
  String get castingsCloseCta => 'إغلاق باب التقديم';

  @override
  String get castingsCancelCta => 'إلغاء الكاستينغ';

  @override
  String get castingsCancelConfirmTitle => 'إلغاء الكاستينغ';

  @override
  String get castingsCancelConfirmBody =>
      'سيؤدي إلغاء الكاستينغ إلى إغلاق جميع الطلبات والدعوات المفتوحة المرتبطة به.';

  @override
  String get castingsViewAppsCta => 'الطلبات';

  @override
  String get castingsSavedToast => 'تم حفظ مسودة الكاستينغ.';

  @override
  String get castingsPublishedToast => 'تم إرسال الكاستينغ بنجاح.';

  @override
  String get castingsClosedToast => 'تم إغلاق الكاستينغ.';

  @override
  String get castingsCancelledToast => 'تم إلغاء الكاستينغ.';

  @override
  String get termsEditorTitle => 'تحرير بنود التعاون';

  @override
  String termsVersionBadge(int version) {
    return 'الإصدار $version';
  }

  @override
  String get termsNewVersionWarning =>
      'سيؤدي تعديل البنود إلى إنشاء نسخة جديدة تتطلب موافقة الطرفين مجددًا.';

  @override
  String get termsCompAmountLabel => 'المبلغ (بالجنيه المصري)';

  @override
  String get termsDeliverablesTitle => 'التسليمات المتفق عليها';

  @override
  String get termsAddDeliverableCta => 'إضافة تسليم';

  @override
  String get termsDeliverableTypeLabel => 'نوع التسليم (مثال: صور معدّلة)';

  @override
  String get termsDeliverableQtyLabel => 'العدد';

  @override
  String get termsDeliverableOwedByBrand => 'على البراند';

  @override
  String get termsDeliverableOwedByModel => 'على الموديل';

  @override
  String get termsBrandRespLabel => 'مسؤوليات البراند (سطر لكل بند)';

  @override
  String get termsModelRespLabel => 'مسؤوليات الموديل (سطر لكل بند)';

  @override
  String get termsRightsTitle => 'مصفوفة حقوق استخدام الصور';

  @override
  String get termsRightPortfolio => 'معرض الأعمال (Portfolio)';

  @override
  String get termsRightSocial => 'وسائل التواصل الاجتماعي';

  @override
  String get termsRightPaidAds => 'الإعلانات المدفوعة';

  @override
  String get termsRightPaidAdsHint =>
      'مغلقة افتراضياً لحماية حقوق الطرفين. فعّليها فقط عند الاتفاق الصريح.';

  @override
  String get termsRightCommercial => 'استخدامات تجارية أخرى';

  @override
  String get termsRightCommercialHint =>
      'مغلقة افتراضياً لحماية حقوق الطرفين. فعّليها فقط عند الاتفاق الصريح.';

  @override
  String get termsSendOfferCta => 'إرسال العرض';

  @override
  String get termsValidationError =>
      'يرجى التأكد من صحة التوقيت والمبلغ والبنود.';

  @override
  String get applicationsTitle => 'الطلبات والدعوات';

  @override
  String get applicationsEmpty => 'لا توجد طلبات أو دعوات حالياً.';

  @override
  String get applicationsShortlistCta => 'قائمة مختصرة';

  @override
  String get applicationsDeclineCta => 'رفض';

  @override
  String get applicationsOfferCta => 'إرسال عرض';

  @override
  String get applicationsUpdatedToast => 'تم تحديث حالة الطلب.';

  @override
  String get applicationsOfferSentToast => 'تم إرسال عرض البنود بنجاح.';

  @override
  String get sessionsTitle => 'الجلسات والاتفاقات';

  @override
  String get sessionsEmpty => 'لا توجد جلسات تعاون حالياً.';

  @override
  String get sessionDetailTitle => 'تفاصيل الجلسة';

  @override
  String sessionOccupancyLabel(int occupied, int total) {
    return 'المقاعد المشغولة (تشمل المشاركات محل النزاع): $occupied من $total';
  }

  @override
  String get sessionCompleteCta => 'إتمام الجلسة';

  @override
  String get sessionCancelCta => 'إلغاء الجلسة';

  @override
  String get sessionAmendNote =>
      'تبقى البنود الحالية سارية حتى موافقة جميع الأطراف المتأثرة.';

  @override
  String get sessionModelCardTitle => 'اتفاق الموديل';

  @override
  String get agreementDetailTitle => 'تفاصيل الاتفاق';

  @override
  String get agreementVersionTimelineTitle => 'سجل الإصدارات والفروقات';

  @override
  String get agreementDiffTitle => 'التغييرات عن الإصدار السابق';

  @override
  String get agreementConfirmCta => 'تأكيد الاتفاق';

  @override
  String get agreementApproveCta => 'الموافقة على البنود';

  @override
  String get agreementSignerRequiredNote =>
      'يتطلب تأكيد الاتفاق صلاحية التوقيع (SIGN_COLLABORATION) ورقم هاتف موثّق.';

  @override
  String get agreementEligibilityPending => 'الأهلية قيد المراجعة';

  @override
  String get agreementPaymentManualNotice =>
      'إقرار يدوي — لا يمثل تحققًا بنكيًا';

  @override
  String get agreementPaymentHiddenNote =>
      'المبالغ المالية متاحة فقط لصاحب صلاحية COLLAB_FINANCE_ACK.';

  @override
  String get agreementPaymentMarkSent => 'تسجيل الدفع يدوياً';

  @override
  String get agreementPaymentConfirmReceived => 'تأكيد الاستلام يدوياً';

  @override
  String get agreementPaymentDispute => 'نزاع على الدفع';

  @override
  String get agreementDeliverablesTitle => 'التسليمات';

  @override
  String get agreementSubmitLinkCta => 'إرسال رابط التسليم (HTTPS)';

  @override
  String get agreementReceiveDeliverableCta => 'تأكيد الاستلام';

  @override
  String get agreementRevisionCta => 'طلب تعديل';

  @override
  String get agreementWaiveCta => 'إعفاء';

  @override
  String get agreementPhoneShareTitle => 'مشاركة رقم الهاتف';

  @override
  String get agreementPhoneGrantCta => 'منح موافقة مشاركة الرقم';

  @override
  String get agreementPhoneRevokeCta => 'سحب موافقة مشاركة الرقم';

  @override
  String get agreementPhoneRevealCta => 'إظهار وسيلة التواصل';

  @override
  String get agreementDisputesTitle => 'النزاعات';

  @override
  String get agreementOpenDisputeCta => 'فتح نزاع';

  @override
  String get agreementReviewTitle => 'تقييم التعاون';

  @override
  String get agreementReviewFrozen =>
      'التقييمات مجمّدة حالياً لوجود نزاع مفتوح.';

  @override
  String get agreementReviewWaiting =>
      'التقييم الأعمى قيد الانتظار حتى نشر تقييم الطرف الآخر أو انتهاء المهلة.';

  @override
  String get agreementCancelCta => 'إلغاء الاتفاق';

  @override
  String get agreementCancelReleaseNote =>
      'يتم تحرير الموارد المشتركة فقط عند عدم بقاء اتفاق مؤكد أو متنازع عليه.';

  @override
  String get agreementReasonHint => 'اذكري السبب بوضوح';

  @override
  String get agreementConfirmCastingFull =>
      'اكتمل عدد المقاعد المتاحة في هذا الكاستينغ.';

  @override
  String get agreementConfirmSlotUnavailable =>
      'الموعد أو المورد لم يعد متاحاً.';

  @override
  String get agreementConfirmBlocked =>
      'تعذّر تأكيد الاتفاق حالياً. يرجى مراجعة حالة التحقق والأهلية.';

  @override
  String get agreementRebookCta => 'دعوة لتعاون متكرر';

  @override
  String get agreementActionDoneToast => 'تم تنفيذ الإجراء بنجاح.';

  @override
  String get rebookCollabTitle => 'دعوة لتعاون متكرر';

  @override
  String get rebookCollabBanner =>
      'اتفاق جديد — موافقات وحقوق جديدة، لا يُرحَّل أي توقيع سابق.';

  @override
  String get rebookCollabVerificationNote =>
      'سيُطلب التحقق عند التأكيد إن لزم.';

  @override
  String get rebookCollabRightsOffNote =>
      'تبدأ جميع حقوق استخدام الصور مغلقة حتى إعادة الموافقة عليها.';

  @override
  String get rebookCollabSendCta => 'إرسال دعوة التعاون الجديد';

  @override
  String get rebookCollabSentToast =>
      'تم إنشاء مسودة دعوة التعاون الجديد بنجاح.';

  @override
  String get modelOnboardingTitle => 'إنشاء ملف موديل';

  @override
  String get modelOnboardingNameLabel => 'الاسم المعروض';

  @override
  String get modelOnboardingDobLabel => 'تاريخ الميلاد';

  @override
  String get modelOnboardingPickDob => 'اختيار تاريخ الميلاد';

  @override
  String get modelOnboardingAdultDecl => 'أقرّ بأن عمري ١٨ عاماً أو أكثر.';

  @override
  String get modelOnboardingTermsDecl =>
      'أوافق على شروط التعاون وسياسة الخصوصية.';

  @override
  String get modelOnboardingEmailOptional => 'البريد الإلكتروني (اختياري)';

  @override
  String get modelOnboardingPhotoLabel => 'صورة الملف الشخصي';

  @override
  String get modelOnboardingPickPhotoCta => 'اختيار صورة شخصية';

  @override
  String get modelOnboardingPhotoReady => 'تم تجهيز الصورة ورفعها بنجاح.';

  @override
  String get modelOnboardingNoSelfieNote =>
      'لا يُطلب سيلفي أو مستند هوية في هذه الخطوة.';

  @override
  String get modelOnboardingSubmitCta => 'إتمام التسجيل';

  @override
  String get modelOnboardingUnder18Title =>
      'التسجيل غير متاح لمن هنّ دون ١٨ عاماً';

  @override
  String get modelOnboardingUnder18Body =>
      'هذه التجربة مخصصة للبالغات ١٨ عاماً فأكثر فقط وفق السياسات المعتمدة.';

  @override
  String get modelOnboardingDoneTitle => 'تم إنشاء ملف الموديل';

  @override
  String get modelOnboardingPhoneBadge => 'تم توثيق الرقم';

  @override
  String get modelOnboardingPhotoPendingBadge => 'توثيق الصورة قيد الانتظار';

  @override
  String get modelOnboardingEligibilitySummary =>
      'يمكنكِ التقديم على الفرص الآن مجاناً؛ تأكيد الاتفاقات يتطلب استيفاء الأهلية وتوثيق الصورة لاحقاً.';

  @override
  String get modelOnboardingContinueCta => 'استكشاف الفرص';

  @override
  String get modelOppsTitle => 'فرص التعاون';

  @override
  String get modelOppsEmpty => 'لا توجد فرص تعاون متاحة حالياً.';

  @override
  String get modelOppsDetailTitle => 'تفاصيل الفرصة';

  @override
  String get modelOppsFreeApplyNote => 'التقديم مجاني ولا يحجز وقتكِ.';

  @override
  String get modelOppsApplyCta => 'قدّمي الآن';

  @override
  String get modelOppsAlreadyApplied => 'تم التقديم مسبقاً';

  @override
  String get modelOppsApplyNoteLabel => 'ملاحظة اختيارية (حتى 300 حرف)';

  @override
  String get modelOppsApplySentToast => 'تم إرسال طلبك بنجاح.';

  @override
  String modelOppsSlotsLeft(int count) {
    return 'متبقي $count مقعد';
  }

  @override
  String get modelAppsTitle => 'طلباتي ودعواتي';

  @override
  String get modelAppsTabApplied => 'الطلبات';

  @override
  String get modelAppsTabInvited => 'الدعوات';

  @override
  String get modelAppsEmpty => 'لا توجد عناصر في هذا القسم حالياً.';

  @override
  String get modelAppsWithdrawCta => 'سحب الطلب';

  @override
  String get modelAppsDeclineCta => 'رفض الدعوة';

  @override
  String get modelAppsAcceptOfferCta => 'قبول العرض';

  @override
  String get modelAppsCounterCta => 'عرض مضاد';

  @override
  String get modelAppsPendingProposal =>
      'بانتظار إرسال البنود من الموقّع المصرَّح له لدى البراند.';

  @override
  String get modelAppsTermsChanged =>
      'تم تعديل البنود — راجعي الفروقات قبل الموافقة مجدداً.';

  @override
  String get modelCollabsTitle => 'تعاوناتي';

  @override
  String get modelCollabsEmpty => 'لا توجد اتفاقات تعاون مسجّلة بعد.';

  @override
  String get modelCollabsBusySlotsTitle => 'جدولي المحجوز';

  @override
  String get modelCollabsIsolationBanner =>
      'تظهر لكِ هنا بنودكِ وأجركِ ووقتكِ الخاص فقط.';

  @override
  String get modelCollabsVerifyCta => 'بدء توثيق الصورة';

  @override
  String get modelCollabsEligibilityPending =>
      'أهليتكِ قيد المراجعة بانتظار اعتماد السياسة القانونية. لا يمكن تأكيد اتفاقات جديدة الآن.';

  @override
  String get modelCollabsAdditionalEvidence =>
      'مطلوب مستندات إضافية — لا يوجد رفع ملفات في هذا الإصدار؛ يرجى التواصل مع الدعم.';

  @override
  String get modelCollabsPhotoVerifiedLabel => 'تم توثيق الصورة فقط';

  @override
  String get verificationTitle => 'توثيق الصورة';

  @override
  String get verificationConsentTitle => 'كيف يعمل التوثيق الحي؟';

  @override
  String get verificationConsentBody =>
      'تُطابق لقطة حية قصيرة مع صورة ملفكِ الشخصي لدى مزوّد التحقق المعتمد فقط. لا تُعرض اللقطة لأي براند أو مستخدمة أخرى، وتُحفظ وفق سياسة الاحتفاظ المعتمدة.';

  @override
  String get verificationConsentCheckbox =>
      'أوافق على بدء جلسة مطابقة الصورة الحية.';

  @override
  String get verificationStartCta => 'بدء جلسة التوثيق';

  @override
  String get verificationCameraHint =>
      'ضعي وجهك داخل الإطار البيضاوي في إضاءة واضحة.';

  @override
  String get verificationCameraCaptureCta => 'إرسال اللقطة للفحص';

  @override
  String get verificationProcessingTitle => 'جاري التحقق من الخادم…';

  @override
  String get verificationProcessingBody =>
      'تُحدَّد النتيجة من الخادم فقط. يرجى الانتظار قليلاً.';

  @override
  String get verificationSuccessTitle => 'تم توثيق الصورة بنجاح';

  @override
  String get verificationSuccessCaveat =>
      'تم توثيق الصورة فقط — لا يمثل ذلك تحققاً من العمر أو الهوية القانونية.';

  @override
  String get verificationFailedTitle => 'تعذّرت مطابقة الصورة';

  @override
  String get verificationFailedBody =>
      'تأكدي من الإضاءة الجيدة وثبات الكاميرا ثم أعيدي المحاولة وفق الحد المسموح.';

  @override
  String get verificationRetryCta => 'إعادة المحاولة';

  @override
  String get verificationExpiredTitle => 'انتهت صلاحية التوثيق السابق';

  @override
  String get verificationExpiredBody =>
      'يرجى إعادة التحقق قبل تأكيد الاتفاق الجديد.';

  @override
  String get verificationProviderPending =>
      'مزوّد التحقق الحي قيد الاعتماد النهائي لهذا الإصدار (OD-02).';

  @override
  String get modelProfileTitle => 'ملفي المهني';

  @override
  String get modelProfileBioLabel => 'نبذة مهنية';

  @override
  String get modelProfileWorkTypesLabel => 'مجالات العمل (افصلي بفاصلة)';

  @override
  String get modelProfileDirectoryVisible =>
      'الظهور للمحترفين الموثّقين في الدليل';

  @override
  String get modelProfileShareLinkCta => 'مشاركة رابط الملف';

  @override
  String get modelProfileShareLinkCopied => 'تم إنشاء رابط الملف المقيّد.';

  @override
  String get modelProfileOpenCallCta => 'إعلان الاستعداد للتعاون';

  @override
  String get modelProfileVerifyEarlyCta => 'توثيق الصورة مبكراً (اختياري)';

  @override
  String get modelProfileAccountSettingsCta => 'إعدادات الحساب';

  @override
  String get modelProfileBadgesTitle => 'الشارات والحالة';

  @override
  String get modelProfileSavedToast => 'تم حفظ تعديلات الملف بنجاح.';

  @override
  String get modelPortfolioTitle => 'معرضي الخاص';

  @override
  String get modelPortfolioPrivacyBanner =>
      'مرئي لكِ وللمحترفين المصرَّح لهم فقط — لا يمكن تحويل المعرض إلى عام.';

  @override
  String get modelPortfolioCollabRightsNote =>
      'صورة ناتجة عن تعاون — تخضع للحقوق الموقّعة في الاتفاق.';

  @override
  String get modelPortfolioEmpty => 'لا توجد صور في معرضكِ الخاص بعد.';

  @override
  String get modelPortfolioUploadCta => 'إضافة صورة خاصة';

  @override
  String get modelPortfolioHiddenLabel => 'مخفية';

  @override
  String get modelOpenCallTitle => 'إعلان الاستعداد للتعاون';

  @override
  String get modelOpenCallActiveSwitch => 'تفعيل الإعلان في الدليل المهني';

  @override
  String get modelOpenCallAvailabilityLabel => 'ملاحظة التوافر';

  @override
  String get modelOpenCallSavedToast => 'تم حفظ إعدادات الإعلان.';

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get notificationsMarkAllRead => 'تحديد الكل كمقروء';

  @override
  String get notificationsFilterAll => 'الكل';

  @override
  String get notificationsFilterBooking => 'الحجوزات';

  @override
  String get notificationsFilterCollab => 'التعاونات';

  @override
  String get notificationsFilterSafety => 'السلامة';

  @override
  String get notificationsEmpty => 'لا توجد إشعارات حالياً.';

  @override
  String get notificationsDisabledNote =>
      'يعمل صندوق الإشعارات داخل التطبيق حتى عند إيقاف الإشعارات الخارجية.';

  @override
  String get notificationsPermissionTitle =>
      'تفعيل تنبيهات الحجوزات والتعاونات';

  @override
  String get notificationsPermissionBody =>
      'تصلكِ التحديثات داخل صندوق الإشعارات دائماً. يمكنكِ تفعيل التنبيهات الخارجية لاحقاً من إعدادات الجهاز، ولا نضمن وصول التنبيهات الفوري عبر الشبكة.';

  @override
  String get notificationsPermissionAllow => 'متابعة';

  @override
  String get notificationsPermissionLater => 'ليس الآن';

  @override
  String get notificationsOpenSettings => 'فتح إعدادات الإشعارات';

  @override
  String get preferencesTitle => 'تفضيلات الإشعارات والخصوصية';

  @override
  String get preferencesBookingLocked => 'إشعارات الحجوزات الأساسية';

  @override
  String get preferencesSafetyLocked => 'تنبيهات السلامة والحساب';

  @override
  String get preferencesLockedNote =>
      'إشعارات إلزامية لضمان متابعة حجوزاتكِ وسلامة حسابكِ ولا يمكن إيقافها.';

  @override
  String get preferencesCollabToggle => 'إشعارات التعاونات التشغيلية';

  @override
  String get preferencesRebookToggle => 'تذكيرات إعادة الحجز';

  @override
  String get preferencesMarketingToggle => 'العروض والرسائل التسويقية';

  @override
  String get preferencesMarketingNotSentNote =>
      'لا تُرسل أي رسائل تسويقية في الإصدار الحالي حتى لو تم تفعيل هذا الخيار.';

  @override
  String get preferencesQuietHoursTitle =>
      'ساعات الهدوء (للتنبيهات غير الإلزامية)';

  @override
  String get preferencesQuietHoursEnabled =>
      'تفعيل ساعات الهدوء (22:00 – 08:00)';

  @override
  String get preferencesWeeklyCapLabel =>
      'الحد الأسبوعي للرسائل التسويقية (محفوظ للإصدار القادم)';

  @override
  String get preferencesAnalyticsToggle => 'السماح بتحليلات الاستخدام المجهّلة';

  @override
  String get preferencesPrivacyDocUnavailable =>
      'تعذّر تحميل سياسة الخصوصية المنشورة حالياً. لا يمكن تفعيل موافقة جديدة قبل توفر النص.';

  @override
  String get preferencesSavedToast => 'تم حفظ تفضيلاتكِ بنجاح.';

  @override
  String get safetyCenterTitle => 'مركز السلامة';

  @override
  String get safetyRulesTitle => 'قواعد السلامة والخصوصية';

  @override
  String get safetyRulesBody =>
      'لا نطلب صور هوية أو بيانات حساسة خارج الضرورة. تُراجع البلاغات بسرية، ولا يُكشف عن هوية المبلِّغة للطرف الآخر.';

  @override
  String get safetyBadgeLegendTitle => 'دليل الشارات';

  @override
  String get safetyBlocksLink => 'الحسابات المحظورة';

  @override
  String get safetyReportsLink => 'بلاغاتي';

  @override
  String get safetyAppealsLink => 'القرارات والاعتراضات';

  @override
  String get safetyReportTitle => 'إبلاغ عن محتوى أو سلوك';

  @override
  String get safetyReportReasonLabel => 'سبب البلاغ';

  @override
  String get safetyReportNoteLabel => 'تفاصيل إضافية (اختياري، حتى 500 حرف)';

  @override
  String get safetyReportSubmitCta => 'إرسال البلاغ';

  @override
  String get safetyReportSentToast =>
      'تم استلام بلاغكِ وسيتم مراجعته من فريق السلامة.';

  @override
  String get safetyBlocksTitle => 'الحسابات المحظورة';

  @override
  String get safetyBlocksEmpty => 'لا توجد حسابات محظورة حالياً.';

  @override
  String get safetyUnblockCta => 'إلغاء الحظر';

  @override
  String get safetyBlockConfirmTitle => 'حظر الحساب';

  @override
  String get safetyBlockConfirmBody =>
      'لن يتمكن أي طرف من رؤية محتوى الآخر أو إرسال طلبات جديدة بينكما.';

  @override
  String get safetyBlockedToast => 'تم الحظر بنجاح.';

  @override
  String get safetyUnblockedToast => 'تم إلغاء الحظر.';

  @override
  String get safetyReportsTitle => 'بلاغاتي';

  @override
  String get safetyReportsEmpty => 'لم ترسلي أي بلاغات بعد.';

  @override
  String get safetyAppealsTitle => 'القرارات والاعتراضات';

  @override
  String get safetyAppealsEmpty => 'لا توجد قرارات إشراف على حسابكِ حالياً.';

  @override
  String get safetyAppealCta => 'تقديم اعتراض';

  @override
  String get safetyAppealNoteLabel => 'وضّحي سبب الاعتراض (حتى 500 حرف)';

  @override
  String get safetyAppealSentToast => 'تم إرسال اعتراضكِ للمراجعة.';

  @override
  String get homeVisitSafetyTitle => 'سلامة الزيارة المنزلية';

  @override
  String get homeVisitAddressPendingNote =>
      'لا يظهر العنوان التفصيلي قبل تأكيد الحجز. يظهر نطاق المنطقة فقط لحماية الخصوصية.';

  @override
  String get homeVisitShareTrustedCta => 'مشاركة تفاصيل الزيارة مع شخص موثوق';

  @override
  String homeVisitShareTemplate(String window, String area) {
    return 'تفاصيل زيارة منزلية: $window — المنطقة: $area';
  }

  @override
  String get homeVisitWithdrawalGuidance =>
      'في حال تعذّر الدخول أو الشعور بعدم الأمان، انسحبي فوراً لمكان عام وبلّغي فريق السلامة. لا يطلب التطبيق تتبع موقعكِ الجغرافي.';

  @override
  String get homeVisitReportShortcutCta => 'إبلاغ عن سلامة الزيارة المنزلية';

  @override
  String get homeVisitLegalDocCta => 'إرشادات سلامة الزيارة المنزلية';

  @override
  String get recoveryTitle => 'استرداد ملكية البراند';

  @override
  String get recoveryIntro =>
      'في حال فقدتِ الوصول لرقم هاتفكِ السابق، أرسلي طلباً موثّقاً بالرقم الجديد مع مراجع إثبات نصية (لا يوجد رفع ملفات في هذا الإصدار). يُراجع الطلب من مراجعَين مختلفَين.';

  @override
  String get recoveryBrandSlugLabel => 'معرّف البراند (slug)';

  @override
  String get recoveryEvidenceBrandOwnership => 'مرجع إثبات ملكية البراند';

  @override
  String get recoveryEvidencePrevControl => 'مرجع يثبت التحكم السابق بالبراند';

  @override
  String get recoveryEvidenceAdditional => 'مرجع إضافي (اختياري)';

  @override
  String get recoverySubmitCta => 'إرسال طلب الاسترداد';

  @override
  String get recoverySubmittedToast => 'تم إرسال طلب استرداد الملكية بنجاح.';

  @override
  String get recoveryValidationError =>
      'تأكدي من صحة slug وكتابة مرجعَين على الأقل (3 أحرف لكل مرجع).';

  @override
  String get recoveryRequestsHeading => 'طلباتي السابقة';

  @override
  String get recoveryNoRequests => 'لا توجد طلبات استرداد سابقة.';

  @override
  String get clientBookingDepositHoldExpiredNotice =>
      'انتهت مهلة تحويل العربون لهذا الحجز. لا ترسلي أي تحويل جديد، ويمكنكِ إعادة الحجز أو متابعة حالة الطلب.';

  @override
  String get clientBookingReschedulePickDate => 'اختاري يوماً';

  @override
  String get clientBookingRescheduleNoSlots =>
      'لا توجد مواعيد متاحة في هذا اليوم. اختاري يوماً آخر.';

  @override
  String get bookingAdminLateDepositHoldExpiredNotice =>
      'انتهت مهلة الاحتفاظ بالموعد قبل تسجيل الاستلام؛ لم يُؤكَّد الحجز وتم تحديث حالته. يرجى إبلاغ العميلة بخيار إعادة الحجز أو بدء الاسترداد حسب السياسة.';
}
