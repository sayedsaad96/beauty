// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ar')];

  /// No description provided for @appTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيوتي'**
  String get appTitle;

  /// Temporary Latin wordmark from the Figma prototype; decorative and never read aloud.
  ///
  /// In ar, this message translates to:
  /// **'BEAUTY STUDIO'**
  String get wordmark;

  /// No description provided for @designStatusUnknown.
  ///
  /// In ar, this message translates to:
  /// **'الحالة غير معروفة'**
  String get designStatusUnknown;

  /// No description provided for @designCastingFilled.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل العدد'**
  String get designCastingFilled;

  /// No description provided for @designTrustPhone.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف مؤكد'**
  String get designTrustPhone;

  /// No description provided for @designTrustPhoneBody.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد رقم الهاتف لهذا الحساب.'**
  String get designTrustPhoneBody;

  /// No description provided for @designTrustPhoto.
  ///
  /// In ar, this message translates to:
  /// **'الصورة موثقة'**
  String get designTrustPhoto;

  /// No description provided for @designTrustPhotoBody.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت مطابقة الصورة لهذا الحساب.'**
  String get designTrustPhotoBody;

  /// No description provided for @designTrustPending.
  ///
  /// In ar, this message translates to:
  /// **'الصورة قيد المراجعة'**
  String get designTrustPending;

  /// No description provided for @designTrustPendingBody.
  ///
  /// In ar, this message translates to:
  /// **'طلب مطابقة الصورة قيد المراجعة.'**
  String get designTrustPendingBody;

  /// No description provided for @designTrustProfessional.
  ///
  /// In ar, this message translates to:
  /// **'وصول مهني'**
  String get designTrustProfessional;

  /// No description provided for @designTrustProfessionalBody.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحساب مؤهل للوصول إلى الأدوات المهنية.'**
  String get designTrustProfessionalBody;

  /// No description provided for @designLoading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحميل'**
  String get designLoading;

  /// No description provided for @designEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج'**
  String get designEmpty;

  /// No description provided for @designError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحميل'**
  String get designError;

  /// No description provided for @designErrorMessage.
  ///
  /// In ar, this message translates to:
  /// **'حدَث خطأ أثناء تحميل البيانات.'**
  String get designErrorMessage;

  /// No description provided for @designRetry.
  ///
  /// In ar, this message translates to:
  /// **'حاولي مرة أخرى'**
  String get designRetry;

  /// No description provided for @designOffline.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال بالإنترنت غير متاح'**
  String get designOffline;

  /// No description provided for @designAuthExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت جلسة الدخول'**
  String get designAuthExpired;

  /// No description provided for @designSignIn.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get designSignIn;

  /// No description provided for @designForbidden.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية الوصول'**
  String get designForbidden;

  /// No description provided for @designNotFound.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى غير متاح'**
  String get designNotFound;

  /// No description provided for @designNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'هذا الإجراء غير متاح لكِ'**
  String get designNotAllowed;

  /// No description provided for @designSignInRequired.
  ///
  /// In ar, this message translates to:
  /// **'سجّلي الدخول للمتابعة'**
  String get designSignInRequired;

  /// No description provided for @designCatalog.
  ///
  /// In ar, this message translates to:
  /// **'كتالوج المكوّنات'**
  String get designCatalog;

  /// No description provided for @designActions.
  ///
  /// In ar, this message translates to:
  /// **'الأزرار'**
  String get designActions;

  /// No description provided for @designFields.
  ///
  /// In ar, this message translates to:
  /// **'حقول الإدخال'**
  String get designFields;

  /// No description provided for @designSelections.
  ///
  /// In ar, this message translates to:
  /// **'الاختيارات'**
  String get designSelections;

  /// No description provided for @designStatuses.
  ///
  /// In ar, this message translates to:
  /// **'الحالات والشارات'**
  String get designStatuses;

  /// No description provided for @designCards.
  ///
  /// In ar, this message translates to:
  /// **'البطاقات'**
  String get designCards;

  /// No description provided for @designNavigation.
  ///
  /// In ar, this message translates to:
  /// **'التنقّل والنوافذ'**
  String get designNavigation;

  /// No description provided for @designFeedback.
  ///
  /// In ar, this message translates to:
  /// **'حالات العرض والتنبيهات'**
  String get designFeedback;

  /// No description provided for @designBooking.
  ///
  /// In ar, this message translates to:
  /// **'عناصر الحجز'**
  String get designBooking;

  /// No description provided for @designDetails.
  ///
  /// In ar, this message translates to:
  /// **'التنسيق والعناصر البصرية'**
  String get designDetails;

  /// No description provided for @designDemoTitle.
  ///
  /// In ar, this message translates to:
  /// **'موعد العناية'**
  String get designDemoTitle;

  /// No description provided for @designDemoDescription.
  ///
  /// In ar, this message translates to:
  /// **'اختاري الفرع والموعد المناسب لكِ.'**
  String get designDemoDescription;

  /// No description provided for @designSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get designSave;

  /// No description provided for @designCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get designCancel;

  /// No description provided for @designBack.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get designBack;

  /// No description provided for @designClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get designClose;

  /// No description provided for @designName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get designName;

  /// No description provided for @designNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get designNotes;

  /// No description provided for @designPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الموبايل'**
  String get designPhone;

  /// No description provided for @designOtp.
  ///
  /// In ar, this message translates to:
  /// **'رمز التأكيد'**
  String get designOtp;

  /// No description provided for @designBranch.
  ///
  /// In ar, this message translates to:
  /// **'الفرع'**
  String get designBranch;

  /// No description provided for @designBranchCairo.
  ///
  /// In ar, this message translates to:
  /// **'القاهرة'**
  String get designBranchCairo;

  /// No description provided for @designBranchGiza.
  ///
  /// In ar, this message translates to:
  /// **'الجيزة'**
  String get designBranchGiza;

  /// No description provided for @designDate.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get designDate;

  /// No description provided for @designTime.
  ///
  /// In ar, this message translates to:
  /// **'الوقت'**
  String get designTime;

  /// No description provided for @designReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get designReason;

  /// No description provided for @designRequired.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحقل مطلوب'**
  String get designRequired;

  /// No description provided for @designDemoConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الحجز'**
  String get designDemoConfirm;

  /// No description provided for @designDemoService.
  ///
  /// In ar, this message translates to:
  /// **'جلسة عناية'**
  String get designDemoService;

  /// No description provided for @designDemoLook.
  ///
  /// In ar, this message translates to:
  /// **'إطلالة هادئة'**
  String get designDemoLook;

  /// No description provided for @designDemoSheet.
  ///
  /// In ar, this message translates to:
  /// **'عرض التفاصيل'**
  String get designDemoSheet;

  /// No description provided for @designDemoLightbox.
  ///
  /// In ar, this message translates to:
  /// **'تكبير الصورة'**
  String get designDemoLightbox;

  /// No description provided for @designDemoToast.
  ///
  /// In ar, this message translates to:
  /// **'إظهار التنبيه'**
  String get designDemoToast;

  /// No description provided for @designDemoSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ'**
  String get designDemoSaved;

  /// No description provided for @designHome.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get designHome;

  /// No description provided for @designExplore.
  ///
  /// In ar, this message translates to:
  /// **'استكشاف'**
  String get designExplore;

  /// No description provided for @designBookings.
  ///
  /// In ar, this message translates to:
  /// **'الحجوزات'**
  String get designBookings;

  /// No description provided for @designSaved.
  ///
  /// In ar, this message translates to:
  /// **'المحفوظات'**
  String get designSaved;

  /// No description provided for @designProfile.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get designProfile;

  /// No description provided for @designNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get designNotifications;

  /// No description provided for @designSelectionAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get designSelectionAll;

  /// No description provided for @designUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get designUnavailable;

  /// No description provided for @designDemoDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get designDemoDelete;

  /// No description provided for @designDemoMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get designDemoMore;

  /// No description provided for @designTotal.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي'**
  String get designTotal;

  /// No description provided for @bookingStatus_REQUESTED.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار موافقة البراند'**
  String get bookingStatus_REQUESTED;

  /// No description provided for @bookingStatus_AWAITING_DEPOSIT.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد العربون'**
  String get bookingStatus_AWAITING_DEPOSIT;

  /// No description provided for @bookingStatus_CONFIRMED.
  ///
  /// In ar, this message translates to:
  /// **'حجز مؤكد'**
  String get bookingStatus_CONFIRMED;

  /// No description provided for @bookingStatus_COMPLETED.
  ///
  /// In ar, this message translates to:
  /// **'موعد مكتمل'**
  String get bookingStatus_COMPLETED;

  /// No description provided for @bookingStatus_REJECTED.
  ///
  /// In ar, this message translates to:
  /// **'تم الاعتذار'**
  String get bookingStatus_REJECTED;

  /// No description provided for @bookingStatus_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'انتهت المهلة'**
  String get bookingStatus_EXPIRED;

  /// No description provided for @bookingStatus_CANCELLED_BY_CLIENT.
  ///
  /// In ar, this message translates to:
  /// **'ملغى من العميلة'**
  String get bookingStatus_CANCELLED_BY_CLIENT;

  /// No description provided for @bookingStatus_CANCELLED_BY_BUSINESS.
  ///
  /// In ar, this message translates to:
  /// **'ملغى من البراند'**
  String get bookingStatus_CANCELLED_BY_BUSINESS;

  /// No description provided for @bookingStatus_NO_SHOW.
  ///
  /// In ar, this message translates to:
  /// **'عدم حضور'**
  String get bookingStatus_NO_SHOW;

  /// No description provided for @depositStatus_NOT_REQUIRED.
  ///
  /// In ar, this message translates to:
  /// **'بدون عربون مسبق'**
  String get depositStatus_NOT_REQUIRED;

  /// No description provided for @depositStatus_REQUIRED.
  ///
  /// In ar, this message translates to:
  /// **'عربون مطلوب خارجياً'**
  String get depositStatus_REQUIRED;

  /// No description provided for @depositStatus_INSTRUCTIONS_SHOWN.
  ///
  /// In ar, this message translates to:
  /// **'تم عرض تعليمات العربون'**
  String get depositStatus_INSTRUCTIONS_SHOWN;

  /// No description provided for @depositStatus_MARKED_SENT.
  ///
  /// In ar, this message translates to:
  /// **'أشارت العميلة للإرسال (بانتظار الفحص)'**
  String get depositStatus_MARKED_SENT;

  /// No description provided for @depositStatus_VERIFIED_MANUALLY.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد استلام العربون'**
  String get depositStatus_VERIFIED_MANUALLY;

  /// No description provided for @depositStatus_FAILED_OR_DISPUTED.
  ///
  /// In ar, this message translates to:
  /// **'عربون فاشل أو محل نزاع'**
  String get depositStatus_FAILED_OR_DISPUTED;

  /// No description provided for @depositStatus_REFUND_PENDING.
  ///
  /// In ar, this message translates to:
  /// **'استرداد قيد التسوية'**
  String get depositStatus_REFUND_PENDING;

  /// No description provided for @depositStatus_REFUNDED.
  ///
  /// In ar, this message translates to:
  /// **'تم استرداد العربون'**
  String get depositStatus_REFUNDED;

  /// No description provided for @reservationKind_TEMP_HOLD.
  ///
  /// In ar, this message translates to:
  /// **'حجز مؤقت'**
  String get reservationKind_TEMP_HOLD;

  /// No description provided for @reservationKind_CONFIRMED_BOOKING.
  ///
  /// In ar, this message translates to:
  /// **'حجز مؤكد'**
  String get reservationKind_CONFIRMED_BOOKING;

  /// No description provided for @reservationKind_CONFIRMED_SESSION.
  ///
  /// In ar, this message translates to:
  /// **'جلسة مؤكدة'**
  String get reservationKind_CONFIRMED_SESSION;

  /// No description provided for @reservationStatus_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get reservationStatus_ACTIVE;

  /// No description provided for @reservationStatus_RELEASED.
  ///
  /// In ar, this message translates to:
  /// **'تم الإفراج عنه'**
  String get reservationStatus_RELEASED;

  /// No description provided for @reservationStatus_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'منتهي'**
  String get reservationStatus_EXPIRED;

  /// No description provided for @reservationStatus_CONSUMED.
  ///
  /// In ar, this message translates to:
  /// **'تم استخدامه'**
  String get reservationStatus_CONSUMED;

  /// No description provided for @bookingOrigin_MARKETPLACE_DISCOVERY.
  ///
  /// In ar, this message translates to:
  /// **'اكتشاف المنصة'**
  String get bookingOrigin_MARKETPLACE_DISCOVERY;

  /// No description provided for @bookingOrigin_BRAND_SHARE_LINK.
  ///
  /// In ar, this message translates to:
  /// **'رابط مشاركة البراند'**
  String get bookingOrigin_BRAND_SHARE_LINK;

  /// No description provided for @bookingOrigin_MANUAL_EXTERNAL.
  ///
  /// In ar, this message translates to:
  /// **'حجز خارجي (واتساب/هاتف)'**
  String get bookingOrigin_MANUAL_EXTERNAL;

  /// No description provided for @bookingOrigin_UNKNOWN.
  ///
  /// In ar, this message translates to:
  /// **'مصدر غير معروف'**
  String get bookingOrigin_UNKNOWN;

  /// No description provided for @externalChannel_WHATSAPP.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get externalChannel_WHATSAPP;

  /// No description provided for @externalChannel_PHONE.
  ///
  /// In ar, this message translates to:
  /// **'هاتف'**
  String get externalChannel_PHONE;

  /// No description provided for @externalChannel_WALK_IN.
  ///
  /// In ar, this message translates to:
  /// **'زيارة مباشرة'**
  String get externalChannel_WALK_IN;

  /// No description provided for @externalChannel_OTHER.
  ///
  /// In ar, this message translates to:
  /// **'قناة أخرى'**
  String get externalChannel_OTHER;

  /// No description provided for @customerRelationship_NEW.
  ///
  /// In ar, this message translates to:
  /// **'عميلة جديدة'**
  String get customerRelationship_NEW;

  /// No description provided for @customerRelationship_RETURNING.
  ///
  /// In ar, this message translates to:
  /// **'عميلة عائدة'**
  String get customerRelationship_RETURNING;

  /// No description provided for @customerRelationship_UNKNOWN.
  ///
  /// In ar, this message translates to:
  /// **'غير معروف'**
  String get customerRelationship_UNKNOWN;

  /// No description provided for @executionMode_SEQUENTIAL.
  ///
  /// In ar, this message translates to:
  /// **'خدمات متتالية'**
  String get executionMode_SEQUENTIAL;

  /// No description provided for @executionMode_PARALLEL.
  ///
  /// In ar, this message translates to:
  /// **'خدمات متوازية'**
  String get executionMode_PARALLEL;

  /// No description provided for @castingStatus_DRAFT.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get castingStatus_DRAFT;

  /// No description provided for @castingStatus_PUBLISHED.
  ///
  /// In ar, this message translates to:
  /// **'منشور'**
  String get castingStatus_PUBLISHED;

  /// No description provided for @castingStatus_CLOSED.
  ///
  /// In ar, this message translates to:
  /// **'مغلق'**
  String get castingStatus_CLOSED;

  /// No description provided for @castingStatus_CANCELLED.
  ///
  /// In ar, this message translates to:
  /// **'ملغى'**
  String get castingStatus_CANCELLED;

  /// No description provided for @applicationStatus_SUBMITTED.
  ///
  /// In ar, this message translates to:
  /// **'تم التقديم'**
  String get applicationStatus_SUBMITTED;

  /// No description provided for @applicationStatus_SHORTLISTED.
  ///
  /// In ar, this message translates to:
  /// **'في القائمة المختصرة'**
  String get applicationStatus_SHORTLISTED;

  /// No description provided for @applicationStatus_OFFERED.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال عرض'**
  String get applicationStatus_OFFERED;

  /// No description provided for @applicationStatus_COUNTER_PROPOSED.
  ///
  /// In ar, this message translates to:
  /// **'تم اقتراح تعديل العرض'**
  String get applicationStatus_COUNTER_PROPOSED;

  /// No description provided for @applicationStatus_DECLINED.
  ///
  /// In ar, this message translates to:
  /// **'تم الرفض'**
  String get applicationStatus_DECLINED;

  /// No description provided for @applicationStatus_WITHDRAWN.
  ///
  /// In ar, this message translates to:
  /// **'تم سحب الطلب'**
  String get applicationStatus_WITHDRAWN;

  /// No description provided for @applicationStatus_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'منتهي'**
  String get applicationStatus_EXPIRED;

  /// No description provided for @applicationStatus_ACCEPTED.
  ///
  /// In ar, this message translates to:
  /// **'تم القبول'**
  String get applicationStatus_ACCEPTED;

  /// No description provided for @agreementStatus_DRAFT.
  ///
  /// In ar, this message translates to:
  /// **'مسودة اتفاق'**
  String get agreementStatus_DRAFT;

  /// No description provided for @agreementStatus_AWAITING_APPROVALS.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار موافقة الطرفين'**
  String get agreementStatus_AWAITING_APPROVALS;

  /// No description provided for @agreementStatus_AWAITING_VERIFICATION.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار مطابقة الصورة الحية'**
  String get agreementStatus_AWAITING_VERIFICATION;

  /// No description provided for @agreementStatus_READY_TO_CONFIRM.
  ///
  /// In ar, this message translates to:
  /// **'جاهز للتأكيد النهائي'**
  String get agreementStatus_READY_TO_CONFIRM;

  /// No description provided for @agreementStatus_CONFIRMED.
  ///
  /// In ar, this message translates to:
  /// **'اتفاق مؤكد'**
  String get agreementStatus_CONFIRMED;

  /// No description provided for @agreementStatus_CANCELLED.
  ///
  /// In ar, this message translates to:
  /// **'اتفاق ملغى'**
  String get agreementStatus_CANCELLED;

  /// No description provided for @agreementStatus_DISPUTED.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get agreementStatus_DISPUTED;

  /// No description provided for @sessionStatus_SCHEDULED.
  ///
  /// In ar, this message translates to:
  /// **'جلسة مجدولة'**
  String get sessionStatus_SCHEDULED;

  /// No description provided for @sessionStatus_SESSION_COMPLETED.
  ///
  /// In ar, this message translates to:
  /// **'جلسة مكتملة'**
  String get sessionStatus_SESSION_COMPLETED;

  /// No description provided for @sessionStatus_CANCELLED.
  ///
  /// In ar, this message translates to:
  /// **'جلسة ملغاة'**
  String get sessionStatus_CANCELLED;

  /// No description provided for @fulfillmentStatus_OPEN.
  ///
  /// In ar, this message translates to:
  /// **'مفتوح'**
  String get fulfillmentStatus_OPEN;

  /// No description provided for @fulfillmentStatus_DELIVERY_PENDING.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار التسليم'**
  String get fulfillmentStatus_DELIVERY_PENDING;

  /// No description provided for @fulfillmentStatus_FULFILLED.
  ///
  /// In ar, this message translates to:
  /// **'تم التنفيذ'**
  String get fulfillmentStatus_FULFILLED;

  /// No description provided for @fulfillmentStatus_DISPUTED.
  ///
  /// In ar, this message translates to:
  /// **'محل نزاع'**
  String get fulfillmentStatus_DISPUTED;

  /// No description provided for @fulfillmentStatus_CLOSED_BY_RESOLUTION.
  ///
  /// In ar, this message translates to:
  /// **'مغلق بقرار'**
  String get fulfillmentStatus_CLOSED_BY_RESOLUTION;

  /// No description provided for @paymentStatus_NOT_APPLICABLE.
  ///
  /// In ar, this message translates to:
  /// **'لا ينطبق'**
  String get paymentStatus_NOT_APPLICABLE;

  /// No description provided for @paymentStatus_AWAITING_PAYMENT.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار إرسال المقابل'**
  String get paymentStatus_AWAITING_PAYMENT;

  /// No description provided for @paymentStatus_MARKED_SENT.
  ///
  /// In ar, this message translates to:
  /// **'أشار الدافع للإرسال (بانتظار المستلم)'**
  String get paymentStatus_MARKED_SENT;

  /// No description provided for @paymentStatus_RECEIVED_CONFIRMED.
  ///
  /// In ar, this message translates to:
  /// **'تم إقرار استلام المستحقات'**
  String get paymentStatus_RECEIVED_CONFIRMED;

  /// No description provided for @paymentStatus_DISPUTED.
  ///
  /// In ar, this message translates to:
  /// **'المقابل محل نزاع'**
  String get paymentStatus_DISPUTED;

  /// No description provided for @paymentStatus_REFUND_PENDING.
  ///
  /// In ar, this message translates to:
  /// **'استرداد قيد التسوية'**
  String get paymentStatus_REFUND_PENDING;

  /// No description provided for @paymentStatus_REFUNDED.
  ///
  /// In ar, this message translates to:
  /// **'تم استرداد المقابل'**
  String get paymentStatus_REFUNDED;

  /// No description provided for @deliverableStatus_AWAITING_DELIVERY.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار رفع المخرجات'**
  String get deliverableStatus_AWAITING_DELIVERY;

  /// No description provided for @deliverableStatus_LINK_SUBMITTED.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال الرابط للاستلام'**
  String get deliverableStatus_LINK_SUBMITTED;

  /// No description provided for @deliverableStatus_RECEIVED.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد استلام الصور'**
  String get deliverableStatus_RECEIVED;

  /// No description provided for @deliverableStatus_REVISION_REQUESTED.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب تعديل مخرجات'**
  String get deliverableStatus_REVISION_REQUESTED;

  /// No description provided for @deliverableStatus_DISPUTED.
  ///
  /// In ar, this message translates to:
  /// **'مخرجات محل نزاع'**
  String get deliverableStatus_DISPUTED;

  /// No description provided for @deliverableStatus_WAIVED.
  ///
  /// In ar, this message translates to:
  /// **'تم التنازل عن المخرجات'**
  String get deliverableStatus_WAIVED;

  /// No description provided for @disputeStatus_NONE.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد نزاع'**
  String get disputeStatus_NONE;

  /// No description provided for @disputeStatus_OPEN.
  ///
  /// In ar, this message translates to:
  /// **'نزاع مفتوح'**
  String get disputeStatus_OPEN;

  /// No description provided for @disputeStatus_UNDER_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'نزاع قيد المراجعة'**
  String get disputeStatus_UNDER_REVIEW;

  /// No description provided for @disputeStatus_RESOLVED.
  ///
  /// In ar, this message translates to:
  /// **'تم حل النزاع'**
  String get disputeStatus_RESOLVED;

  /// No description provided for @disputeStatus_REJECTED.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض النزاع'**
  String get disputeStatus_REJECTED;

  /// No description provided for @rightsScope_PORTFOLIO.
  ///
  /// In ar, this message translates to:
  /// **'معرض أعمال'**
  String get rightsScope_PORTFOLIO;

  /// No description provided for @rightsScope_SOCIAL_MEDIA.
  ///
  /// In ar, this message translates to:
  /// **'وسائل التواصل الاجتماعي'**
  String get rightsScope_SOCIAL_MEDIA;

  /// No description provided for @rightsScope_PAID_ADVERTISING.
  ///
  /// In ar, this message translates to:
  /// **'إعلانات مدفوعة'**
  String get rightsScope_PAID_ADVERTISING;

  /// No description provided for @rightsScope_OTHER_COMMERCIAL.
  ///
  /// In ar, this message translates to:
  /// **'استخدام تجاري آخر'**
  String get rightsScope_OTHER_COMMERCIAL;

  /// No description provided for @compensationType_PAID.
  ///
  /// In ar, this message translates to:
  /// **'مقابل مادي'**
  String get compensationType_PAID;

  /// No description provided for @compensationType_TFP.
  ///
  /// In ar, this message translates to:
  /// **'تبادل فني TFP (مقابل صور)'**
  String get compensationType_TFP;

  /// No description provided for @compensationType_NEGOTIABLE.
  ///
  /// In ar, this message translates to:
  /// **'قابل للتفاوض'**
  String get compensationType_NEGOTIABLE;

  /// No description provided for @modelEligibilityState_PENDING_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'قيد مراجعة الأهلية'**
  String get modelEligibilityState_PENDING_REVIEW;

  /// No description provided for @modelEligibilityState_ADDITIONAL_EVIDENCE_REQUIRED.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب مستند أهلية إضافي'**
  String get modelEligibilityState_ADDITIONAL_EVIDENCE_REQUIRED;

  /// No description provided for @modelEligibilityState_ELIGIBLE.
  ///
  /// In ar, this message translates to:
  /// **'مؤهلة لإبرام الاتفاق'**
  String get modelEligibilityState_ELIGIBLE;

  /// No description provided for @modelEligibilityState_INELIGIBLE.
  ///
  /// In ar, this message translates to:
  /// **'غير مستوفية لشروط التعاقد'**
  String get modelEligibilityState_INELIGIBLE;

  /// No description provided for @brandStatus_DRAFT.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get brandStatus_DRAFT;

  /// No description provided for @brandStatus_PUBLISHED.
  ///
  /// In ar, this message translates to:
  /// **'منشور'**
  String get brandStatus_PUBLISHED;

  /// No description provided for @brandStatus_PAUSED.
  ///
  /// In ar, this message translates to:
  /// **'متوقف مؤقتاً'**
  String get brandStatus_PAUSED;

  /// No description provided for @brandStatus_RESTRICTED.
  ///
  /// In ar, this message translates to:
  /// **'مقيّد'**
  String get brandStatus_RESTRICTED;

  /// No description provided for @adminStaffRole_OWNER_SUPERADMIN.
  ///
  /// In ar, this message translates to:
  /// **'المالك (مدير أعلى)'**
  String get adminStaffRole_OWNER_SUPERADMIN;

  /// No description provided for @adminStaffRole_TRUST_SAFETY.
  ///
  /// In ar, this message translates to:
  /// **'الثقة والسلامة'**
  String get adminStaffRole_TRUST_SAFETY;

  /// No description provided for @brandType_MAKEUP_ARTIST.
  ///
  /// In ar, this message translates to:
  /// **'خبيرة مكياج'**
  String get brandType_MAKEUP_ARTIST;

  /// No description provided for @brandType_BEAUTY_CENTER.
  ///
  /// In ar, this message translates to:
  /// **'بيوتي سنتر'**
  String get brandType_BEAUTY_CENTER;

  /// No description provided for @brandTrustStatus_NOT_REQUESTED.
  ///
  /// In ar, this message translates to:
  /// **'لم يُطلب بعد'**
  String get brandTrustStatus_NOT_REQUESTED;

  /// No description provided for @brandTrustStatus_AUTO_CHECKS_PENDING.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار الفحوصات التلقائية'**
  String get brandTrustStatus_AUTO_CHECKS_PENDING;

  /// No description provided for @brandTrustStatus_PENDING_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار المراجعة'**
  String get brandTrustStatus_PENDING_REVIEW;

  /// No description provided for @brandTrustStatus_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'مفعّل'**
  String get brandTrustStatus_ACTIVE;

  /// No description provided for @brandTrustStatus_RESTRICTED.
  ///
  /// In ar, this message translates to:
  /// **'مقيّد'**
  String get brandTrustStatus_RESTRICTED;

  /// No description provided for @brandTrustStatus_REVOKED.
  ///
  /// In ar, this message translates to:
  /// **'مسحوب'**
  String get brandTrustStatus_REVOKED;

  /// No description provided for @memberRole_OWNER.
  ///
  /// In ar, this message translates to:
  /// **'مالك'**
  String get memberRole_OWNER;

  /// No description provided for @memberRole_MANAGER.
  ///
  /// In ar, this message translates to:
  /// **'مدير'**
  String get memberRole_MANAGER;

  /// No description provided for @membershipStatus_INVITED.
  ///
  /// In ar, this message translates to:
  /// **'مدعو'**
  String get membershipStatus_INVITED;

  /// No description provided for @membershipStatus_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get membershipStatus_ACTIVE;

  /// No description provided for @membershipStatus_REVOKED.
  ///
  /// In ar, this message translates to:
  /// **'تم سحب العضوية'**
  String get membershipStatus_REVOKED;

  /// No description provided for @brandPermission_BOOKINGS_VIEW.
  ///
  /// In ar, this message translates to:
  /// **'عرض الحجوزات'**
  String get brandPermission_BOOKINGS_VIEW;

  /// No description provided for @brandPermission_BOOKINGS_MANAGE.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الحجوزات'**
  String get brandPermission_BOOKINGS_MANAGE;

  /// No description provided for @brandPermission_MANUAL_BOOKING_CREATE.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حجز يدوي'**
  String get brandPermission_MANUAL_BOOKING_CREATE;

  /// No description provided for @brandPermission_DEPOSITS_VERIFY.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد العربون'**
  String get brandPermission_DEPOSITS_VERIFY;

  /// No description provided for @brandPermission_SERVICES_MANAGE.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الخدمات'**
  String get brandPermission_SERVICES_MANAGE;

  /// No description provided for @brandPermission_PRICING_MANAGE.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الأسعار'**
  String get brandPermission_PRICING_MANAGE;

  /// No description provided for @brandPermission_RESOURCES_MANAGE.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الموارد'**
  String get brandPermission_RESOURCES_MANAGE;

  /// No description provided for @brandPermission_MEDIA_MANAGE.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الوسائط'**
  String get brandPermission_MEDIA_MANAGE;

  /// No description provided for @brandPermission_CRM_VIEW.
  ///
  /// In ar, this message translates to:
  /// **'عرض سجل العملاء'**
  String get brandPermission_CRM_VIEW;

  /// No description provided for @brandPermission_CRM_CONTACT_VIEW.
  ///
  /// In ar, this message translates to:
  /// **'عرض بيانات تواصل العملاء'**
  String get brandPermission_CRM_CONTACT_VIEW;

  /// No description provided for @brandPermission_REVIEWS_REPLY.
  ///
  /// In ar, this message translates to:
  /// **'الرد على التقييمات'**
  String get brandPermission_REVIEWS_REPLY;

  /// No description provided for @brandPermission_COLLAB_DIRECTORY_VIEW.
  ///
  /// In ar, this message translates to:
  /// **'عرض دليل الموديل'**
  String get brandPermission_COLLAB_DIRECTORY_VIEW;

  /// No description provided for @brandPermission_COLLAB_CASTING_WRITE.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء وإدارة الكاستينغ'**
  String get brandPermission_COLLAB_CASTING_WRITE;

  /// No description provided for @brandPermission_SIGN_COLLABORATION.
  ///
  /// In ar, this message translates to:
  /// **'توقيع اتفاقيات التعاون'**
  String get brandPermission_SIGN_COLLABORATION;

  /// No description provided for @brandPermission_COLLAB_FINANCE_ACK.
  ///
  /// In ar, this message translates to:
  /// **'إقرار مستحقات التعاون'**
  String get brandPermission_COLLAB_FINANCE_ACK;

  /// No description provided for @brandPermission_COLLAB_CONTACT_VIEW.
  ///
  /// In ar, this message translates to:
  /// **'عرض بيانات تواصل الموديل'**
  String get brandPermission_COLLAB_CONTACT_VIEW;

  /// No description provided for @resourceType_PERSON.
  ///
  /// In ar, this message translates to:
  /// **'فرد'**
  String get resourceType_PERSON;

  /// No description provided for @resourceType_ROOM.
  ///
  /// In ar, this message translates to:
  /// **'غرفة'**
  String get resourceType_ROOM;

  /// No description provided for @resourceType_CHAIR.
  ///
  /// In ar, this message translates to:
  /// **'كرسي'**
  String get resourceType_CHAIR;

  /// No description provided for @resourceType_STUDIO.
  ///
  /// In ar, this message translates to:
  /// **'استوديو'**
  String get resourceType_STUDIO;

  /// No description provided for @resourceType_STATION.
  ///
  /// In ar, this message translates to:
  /// **'محطة عمل'**
  String get resourceType_STATION;

  /// No description provided for @resourceType_AGGREGATE.
  ///
  /// In ar, this message translates to:
  /// **'مجموعة موارد'**
  String get resourceType_AGGREGATE;

  /// No description provided for @locationMode_IN_BRANCH.
  ///
  /// In ar, this message translates to:
  /// **'في الفرع'**
  String get locationMode_IN_BRANCH;

  /// No description provided for @locationMode_CLIENT_HOME.
  ///
  /// In ar, this message translates to:
  /// **'منزل العميلة'**
  String get locationMode_CLIENT_HOME;

  /// No description provided for @depositMode_NONE.
  ///
  /// In ar, this message translates to:
  /// **'بدون عربون'**
  String get depositMode_NONE;

  /// No description provided for @depositMode_FIXED.
  ///
  /// In ar, this message translates to:
  /// **'عربون ثابت'**
  String get depositMode_FIXED;

  /// No description provided for @depositMode_PERCENT.
  ///
  /// In ar, this message translates to:
  /// **'عربون بنسبة مئوية'**
  String get depositMode_PERCENT;

  /// No description provided for @holdPolicy_NONE.
  ///
  /// In ar, this message translates to:
  /// **'بدون حجز مؤقت'**
  String get holdPolicy_NONE;

  /// No description provided for @holdPolicy_HOLD_ON_DEPOSIT.
  ///
  /// In ar, this message translates to:
  /// **'حجز مؤقت حتى العربون'**
  String get holdPolicy_HOLD_ON_DEPOSIT;

  /// No description provided for @castingVisibility_PUBLIC_PROFESSIONAL.
  ///
  /// In ar, this message translates to:
  /// **'عام للمحترفات'**
  String get castingVisibility_PUBLIC_PROFESSIONAL;

  /// No description provided for @castingVisibility_INVITE_ONLY.
  ///
  /// In ar, this message translates to:
  /// **'بالدعوة فقط'**
  String get castingVisibility_INVITE_ONLY;

  /// No description provided for @castingReviewState_NOT_REQUIRED.
  ///
  /// In ar, this message translates to:
  /// **'لا تتطلب مراجعة'**
  String get castingReviewState_NOT_REQUIRED;

  /// No description provided for @castingReviewState_PENDING.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار المراجعة'**
  String get castingReviewState_PENDING;

  /// No description provided for @castingReviewState_CHANGES_REQUESTED.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب تعديلات'**
  String get castingReviewState_CHANGES_REQUESTED;

  /// No description provided for @castingReviewState_APPROVED.
  ///
  /// In ar, this message translates to:
  /// **'تمت الموافقة'**
  String get castingReviewState_APPROVED;

  /// No description provided for @castingReviewState_REJECTED.
  ///
  /// In ar, this message translates to:
  /// **'تم الرفض'**
  String get castingReviewState_REJECTED;

  /// No description provided for @venueType_STUDIO.
  ///
  /// In ar, this message translates to:
  /// **'استوديو'**
  String get venueType_STUDIO;

  /// No description provided for @venueType_SALON_PREMISES.
  ///
  /// In ar, this message translates to:
  /// **'صالون'**
  String get venueType_SALON_PREMISES;

  /// No description provided for @venueType_PROFESSIONAL_VENUE.
  ///
  /// In ar, this message translates to:
  /// **'مكان مهني'**
  String get venueType_PROFESSIONAL_VENUE;

  /// No description provided for @applicationOrigin_APPLIED.
  ///
  /// In ar, this message translates to:
  /// **'تقديم'**
  String get applicationOrigin_APPLIED;

  /// No description provided for @applicationOrigin_INVITED.
  ///
  /// In ar, this message translates to:
  /// **'دعوة'**
  String get applicationOrigin_INVITED;

  /// No description provided for @verificationResult_PENDING.
  ///
  /// In ar, this message translates to:
  /// **'قيد الانتظار'**
  String get verificationResult_PENDING;

  /// No description provided for @verificationResult_PASSED.
  ///
  /// In ar, this message translates to:
  /// **'نجح التحقق'**
  String get verificationResult_PASSED;

  /// No description provided for @verificationResult_FAILED.
  ///
  /// In ar, this message translates to:
  /// **'فشل التحقق'**
  String get verificationResult_FAILED;

  /// No description provided for @verificationResult_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحيته'**
  String get verificationResult_EXPIRED;

  /// No description provided for @verificationResult_CANCELLED.
  ///
  /// In ar, this message translates to:
  /// **'تم الإلغاء'**
  String get verificationResult_CANCELLED;

  /// No description provided for @verificationMethod_LIVENESS_FACE_MATCH.
  ///
  /// In ar, this message translates to:
  /// **'مطابقة الصورة الحية'**
  String get verificationMethod_LIVENESS_FACE_MATCH;

  /// No description provided for @verificationMethod_APPROVED_ALTERNATIVE.
  ///
  /// In ar, this message translates to:
  /// **'طريقة بديلة معتمدة'**
  String get verificationMethod_APPROVED_ALTERNATIVE;

  /// No description provided for @moderationCategory_FIRST_CASTING_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة أول كاستينغ'**
  String get moderationCategory_FIRST_CASTING_REVIEW;

  /// No description provided for @moderationCategory_BRAND_TRUST_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة توثيق البراند'**
  String get moderationCategory_BRAND_TRUST_REVIEW;

  /// No description provided for @moderationCategory_REPORT.
  ///
  /// In ar, this message translates to:
  /// **'بلاغ'**
  String get moderationCategory_REPORT;

  /// No description provided for @moderationCategory_RIGHTS.
  ///
  /// In ar, this message translates to:
  /// **'حقوق المحتوى'**
  String get moderationCategory_RIGHTS;

  /// No description provided for @moderationCategory_IMPERSONATION.
  ///
  /// In ar, this message translates to:
  /// **'انتحال صفة'**
  String get moderationCategory_IMPERSONATION;

  /// No description provided for @moderationCategory_PRIVACY.
  ///
  /// In ar, this message translates to:
  /// **'خصوصية'**
  String get moderationCategory_PRIVACY;

  /// No description provided for @moderationCategory_HOME_VISIT_SAFETY.
  ///
  /// In ar, this message translates to:
  /// **'سلامة الزيارة المنزلية'**
  String get moderationCategory_HOME_VISIT_SAFETY;

  /// No description provided for @moderationCategory_APPEAL.
  ///
  /// In ar, this message translates to:
  /// **'اعتراض'**
  String get moderationCategory_APPEAL;

  /// No description provided for @moderationCategory_OWNERSHIP_RECOVERY.
  ///
  /// In ar, this message translates to:
  /// **'استعادة ملكية الحساب'**
  String get moderationCategory_OWNERSHIP_RECOVERY;

  /// No description provided for @moderationCaseStatus_OPEN.
  ///
  /// In ar, this message translates to:
  /// **'مفتوح'**
  String get moderationCaseStatus_OPEN;

  /// No description provided for @moderationCaseStatus_IN_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get moderationCaseStatus_IN_REVIEW;

  /// No description provided for @moderationCaseStatus_CHANGES_REQUESTED.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب تعديلات'**
  String get moderationCaseStatus_CHANGES_REQUESTED;

  /// No description provided for @moderationCaseStatus_PENDING_SECOND_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار المراجعة الثانية'**
  String get moderationCaseStatus_PENDING_SECOND_REVIEW;

  /// No description provided for @moderationCaseStatus_DECIDED.
  ///
  /// In ar, this message translates to:
  /// **'تم البت'**
  String get moderationCaseStatus_DECIDED;

  /// No description provided for @moderationCaseStatus_CLOSED.
  ///
  /// In ar, this message translates to:
  /// **'مغلق'**
  String get moderationCaseStatus_CLOSED;

  /// No description provided for @reportStatus_SUBMITTED.
  ///
  /// In ar, this message translates to:
  /// **'تم الإرسال'**
  String get reportStatus_SUBMITTED;

  /// No description provided for @reportStatus_LINKED_TO_CASE.
  ///
  /// In ar, this message translates to:
  /// **'مرتبط بملف قائم'**
  String get reportStatus_LINKED_TO_CASE;

  /// No description provided for @reportStatus_CLOSED.
  ///
  /// In ar, this message translates to:
  /// **'مغلق'**
  String get reportStatus_CLOSED;

  /// No description provided for @severity_CRITICAL.
  ///
  /// In ar, this message translates to:
  /// **'حرج'**
  String get severity_CRITICAL;

  /// No description provided for @severity_HIGH.
  ///
  /// In ar, this message translates to:
  /// **'عالٍ'**
  String get severity_HIGH;

  /// No description provided for @severity_MEDIUM.
  ///
  /// In ar, this message translates to:
  /// **'متوسط'**
  String get severity_MEDIUM;

  /// No description provided for @severity_NORMAL.
  ///
  /// In ar, this message translates to:
  /// **'عادي'**
  String get severity_NORMAL;

  /// No description provided for @portfolioPublishStatus_DRAFT.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get portfolioPublishStatus_DRAFT;

  /// No description provided for @portfolioPublishStatus_PUBLISHED.
  ///
  /// In ar, this message translates to:
  /// **'منشور'**
  String get portfolioPublishStatus_PUBLISHED;

  /// No description provided for @portfolioPublishStatus_HIDDEN.
  ///
  /// In ar, this message translates to:
  /// **'مخفي'**
  String get portfolioPublishStatus_HIDDEN;

  /// No description provided for @portfolioPublishStatus_REMOVED_BY_MODERATION.
  ///
  /// In ar, this message translates to:
  /// **'أزيل بقرار الإشراف'**
  String get portfolioPublishStatus_REMOVED_BY_MODERATION;

  /// No description provided for @mediaStatus_UPLOADING.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ الرفع'**
  String get mediaStatus_UPLOADING;

  /// No description provided for @mediaStatus_READY.
  ///
  /// In ar, this message translates to:
  /// **'جاهز'**
  String get mediaStatus_READY;

  /// No description provided for @mediaStatus_REJECTED.
  ///
  /// In ar, this message translates to:
  /// **'مرفوض'**
  String get mediaStatus_REJECTED;

  /// No description provided for @mediaStatus_DELETED.
  ///
  /// In ar, this message translates to:
  /// **'محذوف'**
  String get mediaStatus_DELETED;

  /// No description provided for @serviceReviewStatus_PUBLISHED.
  ///
  /// In ar, this message translates to:
  /// **'منشور'**
  String get serviceReviewStatus_PUBLISHED;

  /// No description provided for @serviceReviewStatus_HIDDEN_BY_MODERATION.
  ///
  /// In ar, this message translates to:
  /// **'أخفاه الإشراف'**
  String get serviceReviewStatus_HIDDEN_BY_MODERATION;

  /// No description provided for @collabReviewStatus_SUBMITTED_HIDDEN.
  ///
  /// In ar, this message translates to:
  /// **'مرسل وغير ظاهر'**
  String get collabReviewStatus_SUBMITTED_HIDDEN;

  /// No description provided for @collabReviewStatus_PUBLISHED.
  ///
  /// In ar, this message translates to:
  /// **'منشور'**
  String get collabReviewStatus_PUBLISHED;

  /// No description provided for @collabReviewStatus_FROZEN_BY_DISPUTE.
  ///
  /// In ar, this message translates to:
  /// **'مجمّد بسبب نزاع'**
  String get collabReviewStatus_FROZEN_BY_DISPUTE;

  /// No description provided for @collabReviewStatus_HIDDEN_BY_MODERATION.
  ///
  /// In ar, this message translates to:
  /// **'أخفاه الإشراف'**
  String get collabReviewStatus_HIDDEN_BY_MODERATION;

  /// No description provided for @grantStatus_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'منحة مجانية نشطة'**
  String get grantStatus_ACTIVE;

  /// No description provided for @grantStatus_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'منتهية • السجلات محفوظة بالكامل'**
  String get grantStatus_EXPIRED;

  /// No description provided for @grantStatus_REVOKED.
  ///
  /// In ar, this message translates to:
  /// **'مسحوبة بقرار إداري موثق'**
  String get grantStatus_REVOKED;

  /// No description provided for @inviteStatus_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'نشطة'**
  String get inviteStatus_ACTIVE;

  /// No description provided for @inviteStatus_EXHAUSTED.
  ///
  /// In ar, this message translates to:
  /// **'استُنفدت'**
  String get inviteStatus_EXHAUSTED;

  /// No description provided for @inviteStatus_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'منتهية'**
  String get inviteStatus_EXPIRED;

  /// No description provided for @inviteStatus_REVOKED.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاؤها'**
  String get inviteStatus_REVOKED;

  /// No description provided for @subscriptionState_FREE.
  ///
  /// In ar, this message translates to:
  /// **'الباقة الأساسية المجانية'**
  String get subscriptionState_FREE;

  /// No description provided for @subscriptionState_TRIAL_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'فترة تجريبية مجانية نشطة'**
  String get subscriptionState_TRIAL_ACTIVE;

  /// No description provided for @subscriptionState_TRIAL_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'انتهت التجربة • السجلات محفوظة'**
  String get subscriptionState_TRIAL_EXPIRED;

  /// No description provided for @subscriptionState_PAID_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'باقة Pro مدفوعة نشطة'**
  String get subscriptionState_PAID_ACTIVE;

  /// No description provided for @subscriptionState_PAID_CANCEL_SCHEDULED.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التجديد مجدول'**
  String get subscriptionState_PAID_CANCEL_SCHEDULED;

  /// No description provided for @subscriptionState_PAID_EXPIRED.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الباقة المدفوعة'**
  String get subscriptionState_PAID_EXPIRED;

  /// No description provided for @benefitBundleStatus_DRAFT.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get benefitBundleStatus_DRAFT;

  /// No description provided for @benefitBundleStatus_APPROVED.
  ///
  /// In ar, this message translates to:
  /// **'معتمد'**
  String get benefitBundleStatus_APPROVED;

  /// No description provided for @benefitBundleStatus_RETIRED.
  ///
  /// In ar, this message translates to:
  /// **'موقف'**
  String get benefitBundleStatus_RETIRED;

  /// No description provided for @cmsStatus_DRAFT.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get cmsStatus_DRAFT;

  /// No description provided for @cmsStatus_PUBLISHED.
  ///
  /// In ar, this message translates to:
  /// **'منشور'**
  String get cmsStatus_PUBLISHED;

  /// No description provided for @cmsStatus_ARCHIVED.
  ///
  /// In ar, this message translates to:
  /// **'مؤرشف'**
  String get cmsStatus_ARCHIVED;

  /// No description provided for @cmsStatus_IN_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get cmsStatus_IN_REVIEW;

  /// No description provided for @cmsStatus_SCHEDULED.
  ///
  /// In ar, this message translates to:
  /// **'مجدول'**
  String get cmsStatus_SCHEDULED;

  /// No description provided for @accountStatus_ACTIVE.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get accountStatus_ACTIVE;

  /// No description provided for @accountStatus_RESTRICTED.
  ///
  /// In ar, this message translates to:
  /// **'مقيّد'**
  String get accountStatus_RESTRICTED;

  /// No description provided for @accountStatus_SUSPENDED.
  ///
  /// In ar, this message translates to:
  /// **'معلّق'**
  String get accountStatus_SUSPENDED;

  /// No description provided for @accountStatus_DELETION_PENDING.
  ///
  /// In ar, this message translates to:
  /// **'حذف قيد التنفيذ'**
  String get accountStatus_DELETION_PENDING;

  /// No description provided for @restrictionScope_ACCOUNT.
  ///
  /// In ar, this message translates to:
  /// **'الحساب بالكامل'**
  String get restrictionScope_ACCOUNT;

  /// No description provided for @restrictionScope_BOOKING_CREATE.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء الحجوزات'**
  String get restrictionScope_BOOKING_CREATE;

  /// No description provided for @restrictionScope_MODEL_DIRECTORY.
  ///
  /// In ar, this message translates to:
  /// **'دليل الموديل'**
  String get restrictionScope_MODEL_DIRECTORY;

  /// No description provided for @restrictionScope_CASTING_PUBLISH.
  ///
  /// In ar, this message translates to:
  /// **'نشر الكاستينغ'**
  String get restrictionScope_CASTING_PUBLISH;

  /// No description provided for @restrictionScope_CONTENT_PUBLISH.
  ///
  /// In ar, this message translates to:
  /// **'نشر المحتوى'**
  String get restrictionScope_CONTENT_PUBLISH;

  /// No description provided for @restrictionScope_COLLAB_CONFIRM.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد التعاونات'**
  String get restrictionScope_COLLAB_CONFIRM;

  /// No description provided for @notificationCategory_BOOKING.
  ///
  /// In ar, this message translates to:
  /// **'الحجوزات'**
  String get notificationCategory_BOOKING;

  /// No description provided for @notificationCategory_COLLABORATION.
  ///
  /// In ar, this message translates to:
  /// **'التعاونات'**
  String get notificationCategory_COLLABORATION;

  /// No description provided for @notificationCategory_VERIFICATION.
  ///
  /// In ar, this message translates to:
  /// **'التحقق'**
  String get notificationCategory_VERIFICATION;

  /// No description provided for @notificationCategory_REVIEW.
  ///
  /// In ar, this message translates to:
  /// **'التقييمات'**
  String get notificationCategory_REVIEW;

  /// No description provided for @notificationCategory_SAFETY.
  ///
  /// In ar, this message translates to:
  /// **'السلامة'**
  String get notificationCategory_SAFETY;

  /// No description provided for @notificationCategory_ACCOUNT.
  ///
  /// In ar, this message translates to:
  /// **'الحساب'**
  String get notificationCategory_ACCOUNT;

  /// No description provided for @notificationCategory_MARKETING.
  ///
  /// In ar, this message translates to:
  /// **'العروض'**
  String get notificationCategory_MARKETING;

  /// No description provided for @legalDocType_TERMS.
  ///
  /// In ar, this message translates to:
  /// **'شروط الاستخدام'**
  String get legalDocType_TERMS;

  /// No description provided for @legalDocType_PRIVACY.
  ///
  /// In ar, this message translates to:
  /// **'سياسة الخصوصية'**
  String get legalDocType_PRIVACY;

  /// No description provided for @legalDocType_CONTENT_POLICY.
  ///
  /// In ar, this message translates to:
  /// **'سياسة المحتوى'**
  String get legalDocType_CONTENT_POLICY;

  /// No description provided for @legalDocType_COLLABORATION_TERMS.
  ///
  /// In ar, this message translates to:
  /// **'شروط التعاون'**
  String get legalDocType_COLLABORATION_TERMS;

  /// No description provided for @legalDocType_HOME_VISIT_SAFETY.
  ///
  /// In ar, this message translates to:
  /// **'إرشادات الزيارة المنزلية'**
  String get legalDocType_HOME_VISIT_SAFETY;

  /// No description provided for @legalDocType_RIGHTS_DECLARATION.
  ///
  /// In ar, this message translates to:
  /// **'إقرار الحقوق'**
  String get legalDocType_RIGHTS_DECLARATION;

  /// No description provided for @consentType_TERMS.
  ///
  /// In ar, this message translates to:
  /// **'الموافقة على شروط الاستخدام'**
  String get consentType_TERMS;

  /// No description provided for @consentType_PRIVACY.
  ///
  /// In ar, this message translates to:
  /// **'الموافقة على سياسة الخصوصية'**
  String get consentType_PRIVACY;

  /// No description provided for @consentType_ADULT_DECLARATION.
  ///
  /// In ar, this message translates to:
  /// **'إقرار بلوغ السن القانونية'**
  String get consentType_ADULT_DECLARATION;

  /// No description provided for @consentType_MARKETING.
  ///
  /// In ar, this message translates to:
  /// **'استقبال العروض التسويقية'**
  String get consentType_MARKETING;

  /// No description provided for @consentType_ANALYTICS.
  ///
  /// In ar, this message translates to:
  /// **'المشاركة في تحسين التجربة (تحليلات)'**
  String get consentType_ANALYTICS;

  /// No description provided for @consentType_RIGHTS_DECLARATION.
  ///
  /// In ar, this message translates to:
  /// **'إقرار حقوق المحتوى'**
  String get consentType_RIGHTS_DECLARATION;

  /// No description provided for @attributionConfidence_HIGH.
  ///
  /// In ar, this message translates to:
  /// **'مؤكد'**
  String get attributionConfidence_HIGH;

  /// No description provided for @attributionConfidence_MEDIUM.
  ///
  /// In ar, this message translates to:
  /// **'مرجّح'**
  String get attributionConfidence_MEDIUM;

  /// No description provided for @attributionConfidence_LOW.
  ///
  /// In ar, this message translates to:
  /// **'ضعيف'**
  String get attributionConfidence_LOW;

  /// No description provided for @attributionConfidence_NONE.
  ///
  /// In ar, this message translates to:
  /// **'غير منسوب'**
  String get attributionConfidence_NONE;

  /// No description provided for @splashRegionTag.
  ///
  /// In ar, this message translates to:
  /// **'القاهرة • الإسكندرية'**
  String get splashRegionTag;

  /// No description provided for @splashHeadline.
  ///
  /// In ar, this message translates to:
  /// **'حيث يلتقي جمالكِ بلمسة المحترفين'**
  String get splashHeadline;

  /// No description provided for @splashSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إطلالات حقيقية، مواعيد بلا ارتباك، وتعاونات فنية موثّقة — في تطبيق واحد.'**
  String get splashSubtitle;

  /// No description provided for @splashStartCta.
  ///
  /// In ar, this message translates to:
  /// **'ابدئي الرحلة'**
  String get splashStartCta;

  /// No description provided for @welcomeBadge.
  ///
  /// In ar, this message translates to:
  /// **'عرائس • سهرات • تصوير • تعاونات'**
  String get welcomeBadge;

  /// No description provided for @welcomeHeadline.
  ///
  /// In ar, this message translates to:
  /// **'جمالكِ يبدأ من هنا، وإبداعكِ يُرى باحتراف'**
  String get welcomeHeadline;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتشفي إطلالات حقيقية لأمهر الخبيرات والمراكز، أو أديري أعمالكِ وجلسات التصوير في تجربة واحدة راقية.'**
  String get welcomeSubtitle;

  /// No description provided for @welcomeBrowseGuest.
  ///
  /// In ar, this message translates to:
  /// **'استكشفي الخدمات كضيفة بدون تسجيل'**
  String get welcomeBrowseGuest;

  /// No description provided for @welcomeSignInOrCreate.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول أو إنشاء حساب'**
  String get welcomeSignInOrCreate;

  /// No description provided for @welcomeSingleAccountNote.
  ///
  /// In ar, this message translates to:
  /// **'حساب واحد لكل أدواركِ، مع خصوصية وصلاحيات منفصلة تماماً.'**
  String get welcomeSingleAccountNote;

  /// No description provided for @authPhoneScreenTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول برقم الهاتف'**
  String get authPhoneScreenTitle;

  /// No description provided for @authPhoneHeading.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي رقم الموبايل المصري'**
  String get authPhoneHeading;

  /// No description provided for @authPhoneDescription.
  ///
  /// In ar, this message translates to:
  /// **'نرسل رمز تحقق لمرة واحدة عبر رسالة نصية لتأمين حسابكِ بدون كلمات مرور.'**
  String get authPhoneDescription;

  /// No description provided for @authPhoneFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get authPhoneFieldLabel;

  /// No description provided for @authPhoneFieldHelper.
  ///
  /// In ar, this message translates to:
  /// **'مثال: 01012345678'**
  String get authPhoneFieldHelper;

  /// No description provided for @authSendOtpCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رمز التحقق'**
  String get authSendOtpCta;

  /// No description provided for @authReturnContextBanner.
  ///
  /// In ar, this message translates to:
  /// **'بعد تأكيد رقم هاتفكِ سنعيدكِ تلقائياً لمتابعة ما كنتِ تقومين به.'**
  String get authReturnContextBanner;

  /// No description provided for @authOtpScreenTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد رمز التحقق'**
  String get authOtpScreenTitle;

  /// No description provided for @authOtpHeading.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي رمز التحقق المكوّن من ٦ أرقام'**
  String get authOtpHeading;

  /// No description provided for @authOtpSentTo.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال الرمز إلى الرقم'**
  String get authOtpSentTo;

  /// No description provided for @authOtpFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'رمز التحقق'**
  String get authOtpFieldLabel;

  /// No description provided for @authOtpVerifyCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الرمز والمتابعة'**
  String get authOtpVerifyCta;

  /// No description provided for @authOtpChangePhone.
  ///
  /// In ar, this message translates to:
  /// **'تعديل رقم الهاتف'**
  String get authOtpChangePhone;

  /// No description provided for @authOtpResend.
  ///
  /// In ar, this message translates to:
  /// **'إعادة إرسال الرمز'**
  String get authOtpResend;

  /// No description provided for @authOtpResendIn.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الإرسال خلال {seconds} ثانية'**
  String authOtpResendIn(String seconds);

  /// No description provided for @authOtpLockoutTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم تقييد المحاولات مؤقتاً'**
  String get authOtpLockoutTitle;

  /// No description provided for @authOtpErrorInvalidNumber.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي رقم موبايل مصري صحيح (يبدأ بـ 010 أو 011 أو 012 أو 015).'**
  String get authOtpErrorInvalidNumber;

  /// No description provided for @authOtpErrorSendFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال رمز التحقق الآن. حاولي مرة أخرى بعد قليل.'**
  String get authOtpErrorSendFailed;

  /// No description provided for @authOtpErrorWrongCode.
  ///
  /// In ar, this message translates to:
  /// **'رمز التحقق غير صحيح. تأكدي من الأرقام الستة وحاولي مجدداً.'**
  String get authOtpErrorWrongCode;

  /// No description provided for @authOtpErrorCodeIncomplete.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي رمز التحقق المكوّن من ٦ أرقام.'**
  String get authOtpErrorCodeIncomplete;

  /// No description provided for @authOtpErrorExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحية رمز التحقق. اطلبي رمزاً جديداً للمتابعة.'**
  String get authOtpErrorExpired;

  /// No description provided for @authOtpErrorRateLimited.
  ///
  /// In ar, this message translates to:
  /// **'تجاوزتِ الحد المسموح للمحاولات. يرجى الانتظار قليلاً قبل إعادة المحاولة.'**
  String get authOtpErrorRateLimited;

  /// No description provided for @authOtpErrorNetwork.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الاتصال بالإنترنت. تحققي من الشبكة وحاولي مرة أخرى.'**
  String get authOtpErrorNetwork;

  /// No description provided for @authOtpErrorUnknown.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع أثناء التحقق. حاولي مرة أخرى.'**
  String get authOtpErrorUnknown;

  /// No description provided for @onboardingProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'إكمال بياناتكِ'**
  String get onboardingProfileTitle;

  /// No description provided for @onboardingProfileHeading.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بكِ في بيوتي'**
  String get onboardingProfileHeading;

  /// No description provided for @onboardingProfileSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نكتفي باسمكِ وموافقتكِ على الشروط الآن لتسهيل الحجز، ويمكنكِ استكمال باقي تفضيلاتكِ لاحقاً.'**
  String get onboardingProfileSubtitle;

  /// No description provided for @onboardingNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الكامل'**
  String get onboardingNameLabel;

  /// No description provided for @onboardingNameHelper.
  ///
  /// In ar, this message translates to:
  /// **'من حرفين إلى ٦٠ حرفاً'**
  String get onboardingNameHelper;

  /// No description provided for @onboardingNameInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي اسماً صحيحاً بين حرفين و٦٠ حرفاً.'**
  String get onboardingNameInvalid;

  /// No description provided for @onboardingAcceptConsentsLabel.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على شروط الاستخدام وسياسة الخصوصية'**
  String get onboardingAcceptConsentsLabel;

  /// No description provided for @onboardingAcceptConsentsRequired.
  ///
  /// In ar, this message translates to:
  /// **'يجب الموافقة على شروط الاستخدام وسياسة الخصوصية للمتابعة.'**
  String get onboardingAcceptConsentsRequired;

  /// No description provided for @onboardingReadTerms.
  ///
  /// In ar, this message translates to:
  /// **'قراءة شروط الاستخدام'**
  String get onboardingReadTerms;

  /// No description provided for @onboardingReadPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'قراءة سياسة الخصوصية'**
  String get onboardingReadPrivacy;

  /// No description provided for @onboardingSaveAndContinue.
  ///
  /// In ar, this message translates to:
  /// **'حفظ ومتابعة'**
  String get onboardingSaveAndContinue;

  /// No description provided for @onboardingConsentsOutdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث النصوص القانونية. يرجى مراجعة الإصدار الجديد ثم المحاولة مرة أخرى.'**
  String get onboardingConsentsOutdated;

  /// No description provided for @onboardingLegalDocsUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل النصوص القانونية المنشورة الآن. حاولي إعادة التحميل.'**
  String get onboardingLegalDocsUnavailable;

  /// No description provided for @onboardingSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ بياناتكِ الآن. حاولي مرة أخرى.'**
  String get onboardingSaveFailed;

  /// No description provided for @legalDocumentVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version}'**
  String legalDocumentVersion(String version);

  /// No description provided for @legalDocumentPublishedAt.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ النشر: {date}'**
  String legalDocumentPublishedAt(String date);

  /// No description provided for @legalDocumentEmpty.
  ///
  /// In ar, this message translates to:
  /// **'النص القانوني غير متاح حالياً.'**
  String get legalDocumentEmpty;

  /// No description provided for @authSignOut.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get authSignOut;

  /// No description provided for @authSignOutConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج؟'**
  String get authSignOutConfirmTitle;

  /// No description provided for @authSignOutConfirmMessage.
  ///
  /// In ar, this message translates to:
  /// **'يمكنكِ العودة في أي وقت باستخدام رقم هاتفكِ.'**
  String get authSignOutConfirmMessage;

  /// No description provided for @navClientHome.
  ///
  /// In ar, this message translates to:
  /// **'اكتشفي'**
  String get navClientHome;

  /// No description provided for @navClientExplore.
  ///
  /// In ar, this message translates to:
  /// **'بحث'**
  String get navClientExplore;

  /// No description provided for @navClientBookings.
  ///
  /// In ar, this message translates to:
  /// **'حجوزاتي'**
  String get navClientBookings;

  /// No description provided for @navClientSaves.
  ///
  /// In ar, this message translates to:
  /// **'المحفوظات'**
  String get navClientSaves;

  /// No description provided for @navClientAccount.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get navClientAccount;

  /// No description provided for @navBusinessOverview.
  ///
  /// In ar, this message translates to:
  /// **'نظرة عامة'**
  String get navBusinessOverview;

  /// No description provided for @navBusinessCalendar.
  ///
  /// In ar, this message translates to:
  /// **'التقويم'**
  String get navBusinessCalendar;

  /// No description provided for @navBusinessPortfolio.
  ///
  /// In ar, this message translates to:
  /// **'المعرض'**
  String get navBusinessPortfolio;

  /// No description provided for @navBusinessBranches.
  ///
  /// In ar, this message translates to:
  /// **'الفروع'**
  String get navBusinessBranches;

  /// No description provided for @navBusinessCollabs.
  ///
  /// In ar, this message translates to:
  /// **'التعاونات'**
  String get navBusinessCollabs;

  /// No description provided for @navBusinessMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get navBusinessMore;

  /// No description provided for @navModelOpportunities.
  ///
  /// In ar, this message translates to:
  /// **'الفرص'**
  String get navModelOpportunities;

  /// No description provided for @navModelApplications.
  ///
  /// In ar, this message translates to:
  /// **'طلباتي'**
  String get navModelApplications;

  /// No description provided for @navModelPortfolio.
  ///
  /// In ar, this message translates to:
  /// **'أعمالي'**
  String get navModelPortfolio;

  /// No description provided for @navModelCollabs.
  ///
  /// In ar, this message translates to:
  /// **'تعاوناتي'**
  String get navModelCollabs;

  /// No description provided for @navModelProfile.
  ///
  /// In ar, this message translates to:
  /// **'ملفي'**
  String get navModelProfile;

  /// No description provided for @roleExperienceGuest.
  ///
  /// In ar, this message translates to:
  /// **'زائرة'**
  String get roleExperienceGuest;

  /// No description provided for @roleExperienceClient.
  ///
  /// In ar, this message translates to:
  /// **'عميلة'**
  String get roleExperienceClient;

  /// No description provided for @roleExperienceMakeupArtist.
  ///
  /// In ar, this message translates to:
  /// **'خبيرة مكياج'**
  String get roleExperienceMakeupArtist;

  /// No description provided for @roleExperienceBeautyCenter.
  ///
  /// In ar, this message translates to:
  /// **'بيوتي سنتر'**
  String get roleExperienceBeautyCenter;

  /// No description provided for @roleExperienceModel.
  ///
  /// In ar, this message translates to:
  /// **'موديل'**
  String get roleExperienceModel;

  /// No description provided for @roleSwitcherTitle.
  ///
  /// In ar, this message translates to:
  /// **'تبديل التجربة المصرح بها'**
  String get roleSwitcherTitle;

  /// No description provided for @roleSwitcherSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'حساب واحد بهوية موحدة مع عزل كامل للبيانات والصلاحيات.'**
  String get roleSwitcherSubtitle;

  /// No description provided for @roleSwitcherCurrentLabel.
  ///
  /// In ar, this message translates to:
  /// **'التجربة الحالية'**
  String get roleSwitcherCurrentLabel;

  /// No description provided for @roleSwitcherClientDesc.
  ///
  /// In ar, this message translates to:
  /// **'تصفح الإطلالات وحجز خدمات التجميل.'**
  String get roleSwitcherClientDesc;

  /// No description provided for @roleSwitcherBusinessDesc.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الخدمات والمواعيد وفريق العمل للبراند.'**
  String get roleSwitcherBusinessDesc;

  /// No description provided for @roleSwitcherModelDesc.
  ///
  /// In ar, this message translates to:
  /// **'استعراض فرص التعاون وإدارة الاتفاقات والأعمال.'**
  String get roleSwitcherModelDesc;

  /// No description provided for @roleSwitcherAddSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة دور مهني'**
  String get roleSwitcherAddSectionTitle;

  /// No description provided for @roleSwitcherAddBrand.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء ملف براند (خبيرة مكياج أو بيوتي سنتر)'**
  String get roleSwitcherAddBrand;

  /// No description provided for @roleSwitcherAddModel.
  ///
  /// In ar, this message translates to:
  /// **'التسجيل كموديل (للبالغين فقط)'**
  String get roleSwitcherAddModel;

  /// No description provided for @accountHubTitle.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get accountHubTitle;

  /// No description provided for @accountHubGuestTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصفح كزائرة'**
  String get accountHubGuestTitle;

  /// No description provided for @accountHubGuestSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'يمكنكِ التصفح بحرية، ويُطلب تسجيل الدخول عند الحجز أو الحفظ فقط.'**
  String get accountHubGuestSubtitle;

  /// No description provided for @accountHubSignInCta.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول برقم الهاتف'**
  String get accountHubSignInCta;

  /// No description provided for @accountHubSwitchRoleCta.
  ///
  /// In ar, this message translates to:
  /// **'تبديل التجربة'**
  String get accountHubSwitchRoleCta;

  /// No description provided for @accountHubNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get accountHubNotifications;

  /// No description provided for @accountHubSafety.
  ///
  /// In ar, this message translates to:
  /// **'الأمان والبلاغات'**
  String get accountHubSafety;

  /// No description provided for @accountHubPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية والتفضيلات'**
  String get accountHubPrivacy;

  /// No description provided for @accountHubLegalTerms.
  ///
  /// In ar, this message translates to:
  /// **'شروط الاستخدام'**
  String get accountHubLegalTerms;

  /// No description provided for @accountHubLegalPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'سياسة الخصوصية'**
  String get accountHubLegalPrivacy;

  /// No description provided for @accountHubHelp.
  ///
  /// In ar, this message translates to:
  /// **'المساعدة والدعم'**
  String get accountHubHelp;

  /// No description provided for @accountHubSignedOut.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الخروج بنجاح.'**
  String get accountHubSignedOut;

  /// No description provided for @restrictedRouteTitle.
  ///
  /// In ar, this message translates to:
  /// **'وصول مقيّد'**
  String get restrictedRouteTitle;

  /// No description provided for @restrictedModelForClientBody.
  ///
  /// In ar, this message translates to:
  /// **'ملفات الموديلز وفرص التعاون مخصصة للمهنيين المصرح لهم فقط، ولا يتم عرض أي بيانات للعميلات أو الزائرات.'**
  String get restrictedModelForClientBody;

  /// No description provided for @restrictedUntrustedBrandBody.
  ///
  /// In ar, this message translates to:
  /// **'الوصول إلى دليل الموديلز والتعاونات يتطلب استكمال متطلبات الثقة المهنية للبراند أولاً.'**
  String get restrictedUntrustedBrandBody;

  /// No description provided for @restrictedBranchBody.
  ///
  /// In ar, this message translates to:
  /// **'هذا القسم خارج نطاق الفروع المصرح بها لحسابكِ.'**
  String get restrictedBranchBody;

  /// No description provided for @restrictedBackHome.
  ///
  /// In ar, this message translates to:
  /// **'العودة للرئيسية'**
  String get restrictedBackHome;

  /// No description provided for @placeholderFeatureSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'هذا القسم قيد البناء وسيتوفر في المرحلة القادمة.'**
  String get placeholderFeatureSubtitle;

  /// No description provided for @onboardingBrandPlaceholderTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء ملف البراند'**
  String get onboardingBrandPlaceholderTitle;

  /// No description provided for @onboardingModelPlaceholderTitle.
  ///
  /// In ar, this message translates to:
  /// **'التسجيل كموديل'**
  String get onboardingModelPlaceholderTitle;

  /// No description provided for @accountEditProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الملف الشخصي'**
  String get accountEditProfileTitle;

  /// No description provided for @accountEditProfileSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'حدّثي اسمكِ الظاهر في الحجوزات والتعاملات.'**
  String get accountEditProfileSubtitle;

  /// No description provided for @accountEditProfileSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث الاسم بنجاح.'**
  String get accountEditProfileSaved;

  /// No description provided for @accountEditProfileConflict.
  ///
  /// In ar, this message translates to:
  /// **'تم تعديل الملف من جلسة أخرى. أعيدي التحميل وحاولي مجددًا.'**
  String get accountEditProfileConflict;

  /// No description provided for @accountPhoneChangeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيير رقم الهاتف'**
  String get accountPhoneChangeTitle;

  /// No description provided for @accountPhoneChangeCurrentLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرقم الحالي'**
  String get accountPhoneChangeCurrentLabel;

  /// No description provided for @accountPhoneReauthIntro.
  ///
  /// In ar, this message translates to:
  /// **'لأمان حسابكِ، تحققي أولاً من رقمكِ الحالي قبل تغييره.'**
  String get accountPhoneReauthIntro;

  /// No description provided for @accountPhoneReauthSend.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رمز التحقق للرقم الحالي'**
  String get accountPhoneReauthSend;

  /// No description provided for @accountPhoneReauthHeading.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي رمز التحقق المرسل للرقم الحالي'**
  String get accountPhoneReauthHeading;

  /// No description provided for @accountPhoneReauthConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الرقم الحالي'**
  String get accountPhoneReauthConfirm;

  /// No description provided for @accountPhoneChangeIntro.
  ///
  /// In ar, this message translates to:
  /// **'سنرسل رمز تحقق من ٦ أرقام إلى رقمكِ الجديد لتأكيد ملكيته قبل استبدال الرقم الحالي.'**
  String get accountPhoneChangeIntro;

  /// No description provided for @accountPhoneChangeNewFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم الموبايل الجديد'**
  String get accountPhoneChangeNewFieldLabel;

  /// No description provided for @accountPhoneChangeSameNumber.
  ///
  /// In ar, this message translates to:
  /// **'الرقم الجديد مطابق لرقمكِ الحالي.'**
  String get accountPhoneChangeSameNumber;

  /// No description provided for @accountPhoneChangeSendOtpCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رمز التحقق للرقم الجديد'**
  String get accountPhoneChangeSendOtpCta;

  /// No description provided for @accountPhoneChangeOtpHeading.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي رمز التحقق المرسل للرقم الجديد'**
  String get accountPhoneChangeOtpHeading;

  /// No description provided for @accountPhoneChangeConfirmCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد تغيير الرقم'**
  String get accountPhoneChangeConfirmCta;

  /// No description provided for @accountPhoneChangeSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث رقم هاتفكِ بنجاح.'**
  String get accountPhoneChangeSuccess;

  /// No description provided for @accountDeletionTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب'**
  String get accountDeletionTitle;

  /// No description provided for @accountDeletionHeading.
  ///
  /// In ar, this message translates to:
  /// **'قبل طلب حذف حسابكِ'**
  String get accountDeletionHeading;

  /// No description provided for @accountDeletionConsequence1.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إخفاء هويتكِ الشخصية وإلغاء تفعيل الحساب بعد المراجعة.'**
  String get accountDeletionConsequence1;

  /// No description provided for @accountDeletionConsequence2.
  ///
  /// In ar, this message translates to:
  /// **'تُحفظ سجلات الحجوزات والاتفاقات المكتملة وفق السياسة القانونية والتنظيمية.'**
  String get accountDeletionConsequence2;

  /// No description provided for @accountDeletionConsequence3.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن التراجع عن الطلب بعد بدء المعالجة.'**
  String get accountDeletionConsequence3;

  /// No description provided for @accountDeletionRequestCta.
  ///
  /// In ar, this message translates to:
  /// **'طلب حذف الحساب'**
  String get accountDeletionRequestCta;

  /// No description provided for @accountDeletionConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد طلب حذف الحساب'**
  String get accountDeletionConfirmTitle;

  /// No description provided for @accountDeletionConfirmMessage.
  ///
  /// In ar, this message translates to:
  /// **'هل أنتِ متأكدة من رغبتكِ في تسجيل طلب حذف الحساب؟'**
  String get accountDeletionConfirmMessage;

  /// No description provided for @accountDeletionPendingTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلب حذف الحساب قيد المعالجة'**
  String get accountDeletionPendingTitle;

  /// No description provided for @accountDeletionPendingBody.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل طلبكِ بالفعل. سيعالج فريق العمليات الطلب وفق سياسة الاحتفاظ بالبيانات.'**
  String get accountDeletionPendingBody;

  /// No description provided for @accountDeletionSubmitted.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل طلب حذف الحساب.'**
  String get accountDeletionSubmitted;

  /// No description provided for @accountExportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصدير بياناتي'**
  String get accountExportTitle;

  /// No description provided for @accountExportHeading.
  ///
  /// In ar, this message translates to:
  /// **'طلب نسخة من بيانات حسابكِ'**
  String get accountExportHeading;

  /// No description provided for @accountExportDescription.
  ///
  /// In ar, this message translates to:
  /// **'يمكنكِ طلب نسخة من بيانات حسابكِ الشخصية. في الإصدار الأول يُجهَّز الطلب يدويًا عبر فريق العمليات ويُرسل لكِ عبر قناة التواصل الموثقة.'**
  String get accountExportDescription;

  /// No description provided for @accountExportRequestCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال طلب تصدير البيانات'**
  String get accountExportRequestCta;

  /// No description provided for @accountExportSubmittedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل طلب التصدير'**
  String get accountExportSubmittedTitle;

  /// No description provided for @accountExportSubmittedBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتواصل معكِ فريق العمليات فور تجهيز نسخة بياناتكِ.'**
  String get accountExportSubmittedBody;

  /// No description provided for @accountExportUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'خدمة طلب التصدير غير مفعّلة على الخادم بعد. يمكنكِ التواصل مع الدعم للمساعدة.'**
  String get accountExportUnavailable;

  /// No description provided for @accountHelpTitle.
  ///
  /// In ar, this message translates to:
  /// **'المساعدة والدعم'**
  String get accountHelpTitle;

  /// No description provided for @accountHelpFaqHeading.
  ///
  /// In ar, this message translates to:
  /// **'الأسئلة الشائعة'**
  String get accountHelpFaqHeading;

  /// No description provided for @accountHelpFaqBookingQ.
  ///
  /// In ar, this message translates to:
  /// **'كيف أؤكد موعد الحجز والعربون؟'**
  String get accountHelpFaqBookingQ;

  /// No description provided for @accountHelpFaqBookingA.
  ///
  /// In ar, this message translates to:
  /// **'تظهر تعليمات العربون والسياسة بوضوح داخل تفاصيل الحجز، ويتم التأكيد عبر التطبيق فقط لضمان حفظ حقوق الطرفين.'**
  String get accountHelpFaqBookingA;

  /// No description provided for @accountHelpFaqPhoneQ.
  ///
  /// In ar, this message translates to:
  /// **'كيف أغيّر رقم هاتفي المسجل؟'**
  String get accountHelpFaqPhoneQ;

  /// No description provided for @accountHelpFaqPhoneA.
  ///
  /// In ar, this message translates to:
  /// **'من شاشة حسابي اختاري تغيير رقم الهاتف وأدخلي الرقم الجديد لتأكيده برمز تحقق لمرة واحدة.'**
  String get accountHelpFaqPhoneA;

  /// No description provided for @accountHelpFaqPrivacyQ.
  ///
  /// In ar, this message translates to:
  /// **'هل تظهر بيانات الموديلز للعميلات؟'**
  String get accountHelpFaqPrivacyQ;

  /// No description provided for @accountHelpFaqPrivacyA.
  ///
  /// In ar, this message translates to:
  /// **'لا؛ ملفات الموديلز وفرص التعاون معزولة تمامًا ومخصصة للجهات المهنية المصرح لها فقط.'**
  String get accountHelpFaqPrivacyA;

  /// No description provided for @accountHelpContactHeading.
  ///
  /// In ar, this message translates to:
  /// **'تواصلي مع الدعم'**
  String get accountHelpContactHeading;

  /// No description provided for @accountHelpContactNote.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد محادثة داخل التطبيق في هذا الإصدار؛ يمكنكِ مراسلتنا مباشرة عبر واتساب أو البريد الإلكتروني.'**
  String get accountHelpContactNote;

  /// No description provided for @accountHelpContactWhatsApp.
  ///
  /// In ar, this message translates to:
  /// **'تواصل عبر واتساب'**
  String get accountHelpContactWhatsApp;

  /// No description provided for @accountHelpContactEmail.
  ///
  /// In ar, this message translates to:
  /// **'مراسلة عبر البريد الإلكتروني'**
  String get accountHelpContactEmail;

  /// No description provided for @accountHelpLaunchFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح تطبيق التواصل على هذا الجهاز.'**
  String get accountHelpLaunchFailed;

  /// No description provided for @accountLegalHubTitle.
  ///
  /// In ar, this message translates to:
  /// **'الوثائق القانونية'**
  String get accountLegalHubTitle;

  /// No description provided for @accountLegalHubSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اطّلعي على أحدث الإصدارات المنشورة للوثائق والسياسات.'**
  String get accountLegalHubSubtitle;

  /// No description provided for @booking_requested.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلب الحجز.'**
  String get booking_requested;

  /// No description provided for @booking_confirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد الحجز.'**
  String get booking_confirmed;

  /// No description provided for @booking_rejected.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض طلب الحجز.'**
  String get booking_rejected;

  /// No description provided for @booking_awaiting_deposit.
  ///
  /// In ar, this message translates to:
  /// **'الحجز في انتظار العربون.'**
  String get booking_awaiting_deposit;

  /// No description provided for @booking_deposit_marked_sent.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل إرسال العربون.'**
  String get booking_deposit_marked_sent;

  /// No description provided for @booking_deposit_verified_manually.
  ///
  /// In ar, this message translates to:
  /// **'تم التحقق من العربون.'**
  String get booking_deposit_verified_manually;

  /// No description provided for @booking_deposit_failed_or_disputed.
  ///
  /// In ar, this message translates to:
  /// **'تحتاج حالة العربون إلى مراجعة.'**
  String get booking_deposit_failed_or_disputed;

  /// No description provided for @booking_refund_pending.
  ///
  /// In ar, this message translates to:
  /// **'استرداد العربون قيد المتابعة.'**
  String get booking_refund_pending;

  /// No description provided for @booking_refund_marked_sent.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل إرسال الاسترداد.'**
  String get booking_refund_marked_sent;

  /// No description provided for @booking_refund_acknowledged.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد استلام الاسترداد.'**
  String get booking_refund_acknowledged;

  /// No description provided for @booking_refund_closed_by_moderation.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق متابعة الاسترداد.'**
  String get booking_refund_closed_by_moderation;

  /// No description provided for @booking_expired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة الحجز.'**
  String get booking_expired;

  /// No description provided for @booking_rescheduled.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير موعد الحجز.'**
  String get booking_rescheduled;

  /// No description provided for @booking_cancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الحجز.'**
  String get booking_cancelled;

  /// No description provided for @booking_completed.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل الحجز.'**
  String get booking_completed;

  /// No description provided for @booking_no_show.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل عدم الحضور.'**
  String get booking_no_show;

  /// No description provided for @booking_client_ack_completion.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد إتمام الحجز.'**
  String get booking_client_ack_completion;

  /// No description provided for @booking_dispute_opened.
  ///
  /// In ar, this message translates to:
  /// **'تم فتح نزاع بخصوص الحجز.'**
  String get booking_dispute_opened;

  /// No description provided for @booking_dispute_resolved.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق نزاع الحجز.'**
  String get booking_dispute_resolved;

  /// No description provided for @booking_review_available.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك الآن تقييم الحجز.'**
  String get booking_review_available;

  /// No description provided for @casting_application_changed.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث طلب المشاركة أو الدعوة.'**
  String get casting_application_changed;

  /// No description provided for @collaboration_terms_changed.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث عرض التعاون.'**
  String get collaboration_terms_changed;

  /// No description provided for @collaboration_agreement_confirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد اتفاق التعاون.'**
  String get collaboration_agreement_confirmed;

  /// No description provided for @collaboration_agreement_cancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء اتفاق التعاون.'**
  String get collaboration_agreement_cancelled;

  /// No description provided for @collaboration_agreement_amendment_applied.
  ///
  /// In ar, this message translates to:
  /// **'تم تطبيق تعديل اتفاق التعاون.'**
  String get collaboration_agreement_amendment_applied;

  /// No description provided for @collaboration_agreement_amendment_proposed.
  ///
  /// In ar, this message translates to:
  /// **'هناك تعديل مقترح لاتفاق التعاون.'**
  String get collaboration_agreement_amendment_proposed;

  /// No description provided for @collaboration_dispute_opened.
  ///
  /// In ar, this message translates to:
  /// **'تم فتح نزاع بخصوص التعاون.'**
  String get collaboration_dispute_opened;

  /// No description provided for @collaboration_dispute_resolved.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق نزاع التعاون.'**
  String get collaboration_dispute_resolved;

  /// No description provided for @collaboration_reviews_published.
  ///
  /// In ar, this message translates to:
  /// **'تم نشر تقييمات التعاون.'**
  String get collaboration_reviews_published;

  /// No description provided for @collaboration_payment_changed.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث حالة الدفع في التعاون.'**
  String get collaboration_payment_changed;

  /// No description provided for @collaboration_deliverable_changed.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث حالة التسليم في التعاون.'**
  String get collaboration_deliverable_changed;

  /// No description provided for @collaboration_review_available.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك الآن تقييم التعاون.'**
  String get collaboration_review_available;

  /// No description provided for @collaboration_session_cancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء جلسة التعاون.'**
  String get collaboration_session_cancelled;

  /// No description provided for @collaboration_session_completed.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت جلسة التعاون.'**
  String get collaboration_session_completed;

  /// No description provided for @collaboration_session_amendment_applied.
  ///
  /// In ar, this message translates to:
  /// **'تم تطبيق تعديل موعد الجلسة.'**
  String get collaboration_session_amendment_applied;

  /// No description provided for @collaboration_session_amendment_proposed.
  ///
  /// In ar, this message translates to:
  /// **'هناك تعديل مقترح لموعد الجلسة.'**
  String get collaboration_session_amendment_proposed;

  /// No description provided for @verification_succeeded.
  ///
  /// In ar, this message translates to:
  /// **'تم التحقق من الحساب.'**
  String get verification_succeeded;

  /// No description provided for @verification_failed.
  ///
  /// In ar, this message translates to:
  /// **'هناك تحديث لنتيجة التحقق.'**
  String get verification_failed;

  /// No description provided for @notification_push_title.
  ///
  /// In ar, this message translates to:
  /// **'بيوتي'**
  String get notification_push_title;

  /// No description provided for @notification_push_body.
  ///
  /// In ar, this message translates to:
  /// **'لديك تحديث جديد في بيوتي.'**
  String get notification_push_body;

  /// No description provided for @brand_ownership_recovery_completed.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت مراجعة استرداد ملكية البراند.'**
  String get brand_ownership_recovery_completed;

  /// No description provided for @booking_reminder.
  ///
  /// In ar, this message translates to:
  /// **'اقترب موعد الحجز.'**
  String get booking_reminder;

  /// No description provided for @booking_deposit_hold_expiring.
  ///
  /// In ar, this message translates to:
  /// **'مهلة دفع العربون قاربت على الانتهاء.'**
  String get booking_deposit_hold_expiring;

  /// No description provided for @collaboration_session_reminder.
  ///
  /// In ar, this message translates to:
  /// **'اقترب موعد جلسة التعاون.'**
  String get collaboration_session_reminder;

  /// No description provided for @collaboration_deliverable_due.
  ///
  /// In ar, this message translates to:
  /// **'اقترب موعد تسليم التعاون.'**
  String get collaboration_deliverable_due;

  /// No description provided for @safety_case_decided.
  ///
  /// In ar, this message translates to:
  /// **'اتّخذ فريق السلامة قرارًا بشأن الحالة.'**
  String get safety_case_decided;

  /// No description provided for @collaboration_verification_required.
  ///
  /// In ar, this message translates to:
  /// **'يلزم التحقق من الهوية قبل تأكيد التعاون.'**
  String get collaboration_verification_required;

  /// No description provided for @collaboration_approvals_complete.
  ///
  /// In ar, this message translates to:
  /// **'تمت الموافقة على شروط التعاون.'**
  String get collaboration_approvals_complete;

  /// No description provided for @casting_invitation_received.
  ///
  /// In ar, this message translates to:
  /// **'لديك دعوة جديدة للمشاركة.'**
  String get casting_invitation_received;

  /// No description provided for @safety_account_restriction_lifted.
  ///
  /// In ar, this message translates to:
  /// **'تم رفع التقييد عن حسابك.'**
  String get safety_account_restriction_lifted;

  /// No description provided for @founderCodeTitle.
  ///
  /// In ar, this message translates to:
  /// **'هل لديكِ كود مؤسس؟'**
  String get founderCodeTitle;

  /// No description provided for @founderCodeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي الكود المكوّن من ٣٢ حرفاً ورقماً لحجز مقعدكِ. المطالبة بالكود لا تمنح مزايا Pro تلقائياً؛ تُفعّل المنحة بشكل مستقل بعد مراجعة التفعيل.'**
  String get founderCodeSubtitle;

  /// No description provided for @founderCodeFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'كود المؤسس'**
  String get founderCodeFieldLabel;

  /// No description provided for @founderCodeInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي كود مؤسس صحيحاً مكوّناً من ٣٢ رمزاً (0-9 و A-F).'**
  String get founderCodeInvalid;

  /// No description provided for @founderCodeClaimCta.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الكود'**
  String get founderCodeClaimCta;

  /// No description provided for @founderCodeClaimSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل مطالبتكِ بنجاح. لا تُمنح باقة Pro تلقائياً قبل التفعيل والمراجعة.'**
  String get founderCodeClaimSuccess;

  /// No description provided for @founderCodeClaimFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تفعيل الكود. تحققي من صلاحيته أو انتهاء مقاعده.'**
  String get founderCodeClaimFailed;

  /// No description provided for @brandOnboardingTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء علامتكِ التجارية'**
  String get brandOnboardingTitle;

  /// No description provided for @brandOnboardingStepType.
  ///
  /// In ar, this message translates to:
  /// **'نوع النشاط'**
  String get brandOnboardingStepType;

  /// No description provided for @brandOnboardingStepIdentity.
  ///
  /// In ar, this message translates to:
  /// **'الهوية والرابط'**
  String get brandOnboardingStepIdentity;

  /// No description provided for @brandOnboardingStepMedia.
  ///
  /// In ar, this message translates to:
  /// **'الشعار والغلاف'**
  String get brandOnboardingStepMedia;

  /// No description provided for @brandOnboardingStepContact.
  ///
  /// In ar, this message translates to:
  /// **'رقم واتساب'**
  String get brandOnboardingStepContact;

  /// No description provided for @brandOnboardingStepLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع أو الفرع الأول'**
  String get brandOnboardingStepLocation;

  /// No description provided for @brandOnboardingStepService.
  ///
  /// In ar, this message translates to:
  /// **'أول خدمة'**
  String get brandOnboardingStepService;

  /// No description provided for @brandOnboardingStepPolicy.
  ///
  /// In ar, this message translates to:
  /// **'السياسات'**
  String get brandOnboardingStepPolicy;

  /// No description provided for @brandOnboardingStepReview.
  ///
  /// In ar, this message translates to:
  /// **'المراجعة والنشر'**
  String get brandOnboardingStepReview;

  /// No description provided for @brandOnboardingNext.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get brandOnboardingNext;

  /// No description provided for @brandOnboardingPrevious.
  ///
  /// In ar, this message translates to:
  /// **'السابق'**
  String get brandOnboardingPrevious;

  /// No description provided for @brandOnboardingTypeMuaTitle.
  ///
  /// In ar, this message translates to:
  /// **'خبيرة تجميل (Makeup Artist)'**
  String get brandOnboardingTypeMuaTitle;

  /// No description provided for @brandOnboardingTypeMuaDesc.
  ///
  /// In ar, this message translates to:
  /// **'عمل فردي مع مورد شخصي يُنشأ تلقائياً باسمكِ.'**
  String get brandOnboardingTypeMuaDesc;

  /// No description provided for @brandOnboardingTypeCenterTitle.
  ///
  /// In ar, this message translates to:
  /// **'مركز تجميل (Beauty Center)'**
  String get brandOnboardingTypeCenterTitle;

  /// No description provided for @brandOnboardingTypeCenterDesc.
  ///
  /// In ar, this message translates to:
  /// **'إدارة فرع أو أكثر مع موارد كراسٍ وغرف قابلة للتعديل.'**
  String get brandOnboardingTypeCenterDesc;

  /// No description provided for @brandOnboardingNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم البراند'**
  String get brandOnboardingNameLabel;

  /// No description provided for @brandOnboardingSlugLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرابط المخصّص (Slug)'**
  String get brandOnboardingSlugLabel;

  /// No description provided for @brandOnboardingSlugHelper.
  ///
  /// In ar, this message translates to:
  /// **'أحرف إنجليزية صغيرة وأرقام وشرطة (٣–٤٠ رمزاً).'**
  String get brandOnboardingSlugHelper;

  /// No description provided for @brandOnboardingDescriptionLabel.
  ///
  /// In ar, this message translates to:
  /// **'نبذة عن البراند'**
  String get brandOnboardingDescriptionLabel;

  /// No description provided for @brandOnboardingDraftSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ المسودة على الخادم ويمكنكِ المتابعة في أي وقت.'**
  String get brandOnboardingDraftSaved;

  /// No description provided for @brandOnboardingResumeBanner.
  ///
  /// In ar, this message translates to:
  /// **'لديكِ مسودة براند محفوظة؛ يمكنكِ استكمال الخطوات المتبقية.'**
  String get brandOnboardingResumeBanner;

  /// No description provided for @brandOnboardingLogoLabel.
  ///
  /// In ar, this message translates to:
  /// **'شعار البراند'**
  String get brandOnboardingLogoLabel;

  /// No description provided for @brandOnboardingCoverLabel.
  ///
  /// In ar, this message translates to:
  /// **'صورة الغلاف'**
  String get brandOnboardingCoverLabel;

  /// No description provided for @brandOnboardingPickImage.
  ///
  /// In ar, this message translates to:
  /// **'اختيار وضغط الصورة'**
  String get brandOnboardingPickImage;

  /// No description provided for @brandOnboardingMediaHint.
  ///
  /// In ar, this message translates to:
  /// **'يُضغط الملف تلقائياً (الحد الأقصى 2048px للنسخة الكاملة و480px للمصغرة) مع حذف بيانات الموقع الجغرافي (EXIF).'**
  String get brandOnboardingMediaHint;

  /// No description provided for @brandOnboardingImageReady.
  ///
  /// In ar, this message translates to:
  /// **'تم تجهيز الصورة وضغطها بدون بيانات موقع.'**
  String get brandOnboardingImageReady;

  /// No description provided for @brandOnboardingWhatsappLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم واتساب للأعمال'**
  String get brandOnboardingWhatsappLabel;

  /// No description provided for @brandOnboardingBranchNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الفرع الأول'**
  String get brandOnboardingBranchNameLabel;

  /// No description provided for @brandOnboardingAreaLabel.
  ///
  /// In ar, this message translates to:
  /// **'المنطقة'**
  String get brandOnboardingAreaLabel;

  /// No description provided for @brandOnboardingAddressLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان التفصيلي'**
  String get brandOnboardingAddressLabel;

  /// No description provided for @brandOnboardingAcceptsHome.
  ///
  /// In ar, this message translates to:
  /// **'قبول الزيارات المنزلية'**
  String get brandOnboardingAcceptsHome;

  /// No description provided for @brandOnboardingServiceNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الخدمة الأولى'**
  String get brandOnboardingServiceNameLabel;

  /// No description provided for @brandOnboardingCategoryLabel.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف'**
  String get brandOnboardingCategoryLabel;

  /// No description provided for @brandOnboardingPriceLabel.
  ///
  /// In ar, this message translates to:
  /// **'السعر (ج.م)'**
  String get brandOnboardingPriceLabel;

  /// No description provided for @brandOnboardingDurationLabel.
  ///
  /// In ar, this message translates to:
  /// **'المدة (بالدقائق)'**
  String get brandOnboardingDurationLabel;

  /// No description provided for @brandOnboardingDepositModeLabel.
  ///
  /// In ar, this message translates to:
  /// **'سياسة العربون'**
  String get brandOnboardingDepositModeLabel;

  /// No description provided for @brandOnboardingDepositNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون عربون'**
  String get brandOnboardingDepositNone;

  /// No description provided for @brandOnboardingDepositFixed.
  ///
  /// In ar, this message translates to:
  /// **'مبلغ ثابت'**
  String get brandOnboardingDepositFixed;

  /// No description provided for @brandOnboardingDepositPercent.
  ///
  /// In ar, this message translates to:
  /// **'نسبة مئوية'**
  String get brandOnboardingDepositPercent;

  /// No description provided for @brandOnboardingDepositValueLabel.
  ///
  /// In ar, this message translates to:
  /// **'قيمة العربون'**
  String get brandOnboardingDepositValueLabel;

  /// No description provided for @brandOnboardingRequiresApproval.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب تأكيداً يدوياً قبل تثبيت الحجز'**
  String get brandOnboardingRequiresApproval;

  /// No description provided for @brandOnboardingAutoResourceMua.
  ///
  /// In ar, this message translates to:
  /// **'سيُنشأ مورد شخصي (PERSON) مرتبط بكِ تلقائياً.'**
  String get brandOnboardingAutoResourceMua;

  /// No description provided for @brandOnboardingAutoResourceCenter.
  ///
  /// In ar, this message translates to:
  /// **'سيُنشأ مورد كرسي (CHAIR) افتراضي للفرع، ويمكنكِ تعديله لاحقاً.'**
  String get brandOnboardingAutoResourceCenter;

  /// No description provided for @brandOnboardingPolicyCancelLabel.
  ///
  /// In ar, this message translates to:
  /// **'ساعات الإلغاء المجاني'**
  String get brandOnboardingPolicyCancelLabel;

  /// No description provided for @brandOnboardingPolicyRescheduleLabel.
  ///
  /// In ar, this message translates to:
  /// **'ساعات إعادة الجدولة المجانية'**
  String get brandOnboardingPolicyRescheduleLabel;

  /// No description provided for @brandOnboardingPolicyInstructionsLabel.
  ///
  /// In ar, this message translates to:
  /// **'تعليمات دفع العربون (اختياري)'**
  String get brandOnboardingPolicyInstructionsLabel;

  /// No description provided for @brandOnboardingTrustNotice.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة مهمة: نشر البراند يتيح استقبال حجوزات العميلات، لكنه لا يفتح دليل الموديلز أو الكاستينغ تلقائياً (يتطلب بوابة الثقة المهنية).'**
  String get brandOnboardingTrustNotice;

  /// No description provided for @brandOnboardingPublishCta.
  ///
  /// In ar, this message translates to:
  /// **'نشر البراند الآن'**
  String get brandOnboardingPublishCta;

  /// No description provided for @brandOnboardingPublishedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم نشر علامتكِ التجارية بنجاح'**
  String get brandOnboardingPublishedTitle;

  /// No description provided for @brandOnboardingPublishedSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أصبح براندكِ ظاهراً للعميلات الآن. يمكنكِ إضافة حجز خارجي أو مشاركة رابط صفحتكِ.'**
  String get brandOnboardingPublishedSubtitle;

  /// No description provided for @brandOnboardingAddManualBooking.
  ///
  /// In ar, this message translates to:
  /// **'إضافة حجز خارجي الآن'**
  String get brandOnboardingAddManualBooking;

  /// No description provided for @brandOnboardingShareLinkCta.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رابط البراند'**
  String get brandOnboardingShareLinkCta;

  /// No description provided for @brandOnboardingBackToHome.
  ///
  /// In ar, this message translates to:
  /// **'الانتقال إلى لوحة الأعمال'**
  String get brandOnboardingBackToHome;

  /// No description provided for @brandOnboardingFixStepError.
  ///
  /// In ar, this message translates to:
  /// **'يرجى مراجعة الخطوة المحددة وإكمال الحقول المطلوبة قبل النشر.'**
  String get brandOnboardingFixStepError;

  /// No description provided for @brandOnboardingSlugInvalid.
  ///
  /// In ar, this message translates to:
  /// **'استخدمي ٣–٤٠ حرفاً إنجليزياً صغيراً أو رقماً أو شرطة (-).'**
  String get brandOnboardingSlugInvalid;

  /// No description provided for @brandOnboardingNameInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي اسم براند بين حرفين و١٠٠ حرف.'**
  String get brandOnboardingNameInvalid;

  /// No description provided for @brandOnboardingRequiredField.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحقل مطلوب.'**
  String get brandOnboardingRequiredField;

  /// No description provided for @brandOnboardingInvalidPrice.
  ///
  /// In ar, this message translates to:
  /// **'أدخلي سعراً صحيحاً أكبر من أو يساوي صفراً.'**
  String get brandOnboardingInvalidPrice;

  /// No description provided for @brandOnboardingInvalidDuration.
  ///
  /// In ar, this message translates to:
  /// **'المدة يجب أن تكون بين ٥ و٦٠٠ دقيقة.'**
  String get brandOnboardingInvalidDuration;

  /// No description provided for @businessMoreTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزيد وإدارة البراند'**
  String get businessMoreTitle;

  /// No description provided for @businessMoreSettings.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات البراند والسياسات'**
  String get businessMoreSettings;

  /// No description provided for @businessMoreCatalog.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات والتسعير'**
  String get businessMoreCatalog;

  /// No description provided for @businessMoreBranches.
  ///
  /// In ar, this message translates to:
  /// **'الفروع وموقع العمل'**
  String get businessMoreBranches;

  /// No description provided for @businessMoreResources.
  ///
  /// In ar, this message translates to:
  /// **'الموارد وحظر الأوقات'**
  String get businessMoreResources;

  /// No description provided for @businessMoreTeam.
  ///
  /// In ar, this message translates to:
  /// **'الفريق والصلاحيات'**
  String get businessMoreTeam;

  /// No description provided for @businessMorePortfolio.
  ///
  /// In ar, this message translates to:
  /// **'معرض الأعمال'**
  String get businessMorePortfolio;

  /// No description provided for @businessMorePlan.
  ///
  /// In ar, this message translates to:
  /// **'الخطة والمنح الترويجية'**
  String get businessMorePlan;

  /// No description provided for @businessMoreShareLink.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رابط البراند'**
  String get businessMoreShareLink;

  /// No description provided for @businessMoreAccount.
  ///
  /// In ar, this message translates to:
  /// **'حسابي وتبديل الدور'**
  String get businessMoreAccount;

  /// No description provided for @businessMoreTrustCard.
  ///
  /// In ar, this message translates to:
  /// **'حالة الثقة المهنية'**
  String get businessMoreTrustCard;

  /// No description provided for @businessMoreTrustRequest.
  ///
  /// In ar, this message translates to:
  /// **'طلب الوصول المهني'**
  String get businessMoreTrustRequest;

  /// No description provided for @brandSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات البراند والسياسات'**
  String get brandSettingsTitle;

  /// No description provided for @brandSettingsSlugReadOnly.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تعديل الرابط المخصّص (Slug) بعد نشر البراند حفاظاً على الروابط المشاركة.'**
  String get brandSettingsSlugReadOnly;

  /// No description provided for @brandSettingsSaveIdentity.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الهوية'**
  String get brandSettingsSaveIdentity;

  /// No description provided for @brandSettingsPublishState.
  ///
  /// In ar, this message translates to:
  /// **'حالة النشر'**
  String get brandSettingsPublishState;

  /// No description provided for @brandSettingsPauseCta.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف البراند مؤقتاً'**
  String get brandSettingsPauseCta;

  /// No description provided for @brandSettingsResumeCta.
  ///
  /// In ar, this message translates to:
  /// **'إعادة نشر البراند'**
  String get brandSettingsResumeCta;

  /// No description provided for @brandSettingsPolicySection.
  ///
  /// In ar, this message translates to:
  /// **'السياسة النشطة'**
  String get brandSettingsPolicySection;

  /// No description provided for @brandSettingsPublishPolicy.
  ///
  /// In ar, this message translates to:
  /// **'نشر إصدار سياسة جديد'**
  String get brandSettingsPublishPolicy;

  /// No description provided for @brandSettingsSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ إعدادات البراند بنجاح.'**
  String get brandSettingsSavedToast;

  /// No description provided for @shareLinkTitle.
  ///
  /// In ar, this message translates to:
  /// **'رابط مشاركة البراند'**
  String get shareLinkTitle;

  /// No description provided for @shareLinkDescription.
  ///
  /// In ar, this message translates to:
  /// **'شاركي رابط صفحتكِ العامة مباشرة مع العميلات عبر واتساب أو وسائل التواصل.'**
  String get shareLinkDescription;

  /// No description provided for @shareLinkCopyCta.
  ///
  /// In ar, this message translates to:
  /// **'نسخ الرابط'**
  String get shareLinkCopyCta;

  /// No description provided for @shareLinkCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ الرابط.'**
  String get shareLinkCopied;

  /// No description provided for @shareLinkShareCta.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الرابط'**
  String get shareLinkShareCta;

  /// No description provided for @shareLinkRotateCta.
  ///
  /// In ar, this message translates to:
  /// **'تجديد الرابط'**
  String get shareLinkRotateCta;

  /// No description provided for @shareLinkRotateNote.
  ///
  /// In ar, this message translates to:
  /// **'تجديد الرابط يلغي الرابط السابق ويصدر رابطاً جديداً فوراً.'**
  String get shareLinkRotateNote;

  /// No description provided for @branchesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفروع وموقع العمل'**
  String get branchesTitle;

  /// No description provided for @branchesMuaTitle.
  ///
  /// In ar, this message translates to:
  /// **'موقع العمل الأساسي'**
  String get branchesMuaTitle;

  /// No description provided for @branchesAddCta.
  ///
  /// In ar, this message translates to:
  /// **'إضافة فرع جديد'**
  String get branchesAddCta;

  /// No description provided for @branchesTimezoneNote.
  ///
  /// In ar, this message translates to:
  /// **'التوقيت المعتمد للعرض والحجز: القاهرة (Africa/Cairo)'**
  String get branchesTimezoneNote;

  /// No description provided for @branchesQuotaExceeded.
  ///
  /// In ar, this message translates to:
  /// **'وصلتِ للحد الأقصى للفروع في خطتكِ الحالية. تبقى الفروع القائمة كما هي بدون أي حذف.'**
  String get branchesQuotaExceeded;

  /// No description provided for @branchesHoursSection.
  ///
  /// In ar, this message translates to:
  /// **'ساعات العمل الأسبوعية'**
  String get branchesHoursSection;

  /// No description provided for @branchesAddInterval.
  ///
  /// In ar, this message translates to:
  /// **'إضافة فترة عمل'**
  String get branchesAddInterval;

  /// No description provided for @branchesHoursOverlapError.
  ///
  /// In ar, this message translates to:
  /// **'يوجد تداخل بين فترتي عمل في نفس اليوم. عدّلي الأوقات قبل الحفظ.'**
  String get branchesHoursOverlapError;

  /// No description provided for @branchesCoverageSection.
  ///
  /// In ar, this message translates to:
  /// **'مناطق التغطية للزيارة المنزلية'**
  String get branchesCoverageSection;

  /// No description provided for @branchesAddCoverage.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منطقة تغطية'**
  String get branchesAddCoverage;

  /// No description provided for @branchesTravelFeeLabel.
  ///
  /// In ar, this message translates to:
  /// **'رسوم الانتقال (ج.م)'**
  String get branchesTravelFeeLabel;

  /// No description provided for @branchesTravelBufferLabel.
  ///
  /// In ar, this message translates to:
  /// **'وقت الانتقال (دقيقة)'**
  String get branchesTravelBufferLabel;

  /// No description provided for @branchesSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ بيانات الفرع بنجاح.'**
  String get branchesSavedToast;

  /// No description provided for @catalogTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات والتسعير'**
  String get catalogTitle;

  /// No description provided for @catalogAddService.
  ///
  /// In ar, this message translates to:
  /// **'إضافة خدمة'**
  String get catalogAddService;

  /// No description provided for @catalogPriceEditNotice.
  ///
  /// In ar, this message translates to:
  /// **'التعديلات على السعر أو المدة لا تؤثر على الحجوزات القائمة.'**
  String get catalogPriceEditNotice;

  /// No description provided for @catalogMissingResourceRuleError.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تفعيل الخدمة في هذا الفرع بدون قاعدة مورد واحدة على الأقل.'**
  String get catalogMissingResourceRuleError;

  /// No description provided for @catalogResourceTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع المورد المطلوب'**
  String get catalogResourceTypeLabel;

  /// No description provided for @catalogPrepBufferLabel.
  ///
  /// In ar, this message translates to:
  /// **'وقت تجهيز قبل الخدمة (د)'**
  String get catalogPrepBufferLabel;

  /// No description provided for @catalogCleanupBufferLabel.
  ///
  /// In ar, this message translates to:
  /// **'وقت تنظيف بعد الخدمة (د)'**
  String get catalogCleanupBufferLabel;

  /// No description provided for @catalogMaxQuantityLabel.
  ///
  /// In ar, this message translates to:
  /// **'أقصى عدد في الحجز'**
  String get catalogMaxQuantityLabel;

  /// No description provided for @catalogHoldPolicyLabel.
  ///
  /// In ar, this message translates to:
  /// **'سياسة الحجز المؤقت'**
  String get catalogHoldPolicyLabel;

  /// No description provided for @catalogActiveLabel.
  ///
  /// In ar, this message translates to:
  /// **'مفعّلة في هذا الفرع'**
  String get catalogActiveLabel;

  /// No description provided for @catalogSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ إعدادات الخدمة بنجاح.'**
  String get catalogSavedToast;

  /// No description provided for @resourcesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الموارد وحظر الأوقات'**
  String get resourcesTitle;

  /// No description provided for @resourcesDescription.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الكراسي والغرف والأماكن المتاحة للحجز وفترات الإغلاق (لا تُستخدم هذه الشاشة لإدارة ورديات الموظفين).'**
  String get resourcesDescription;

  /// No description provided for @resourcesAddCta.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مورد'**
  String get resourcesAddCta;

  /// No description provided for @resourcesNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المورد'**
  String get resourcesNameLabel;

  /// No description provided for @resourcesCapacityLabel.
  ///
  /// In ar, this message translates to:
  /// **'السعة (وحدات)'**
  String get resourcesCapacityLabel;

  /// No description provided for @resourcesConflictBanner.
  ///
  /// In ar, this message translates to:
  /// **'توجد حجوزات مؤكدة متعارضة مع التعديل أو فترة الحظر؛ لا تُلغى تلقائياً ويجب مراجعتها يدوياً.'**
  String get resourcesConflictBanner;

  /// No description provided for @timeBlocksSection.
  ///
  /// In ar, this message translates to:
  /// **'فترات حظر الأوقات'**
  String get timeBlocksSection;

  /// No description provided for @timeBlocksAddCta.
  ///
  /// In ar, this message translates to:
  /// **'إضافة فترة حظر'**
  String get timeBlocksAddCta;

  /// No description provided for @timeBlocksRemoveCta.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الحظر'**
  String get timeBlocksRemoveCta;

  /// No description provided for @timeBlocksBranchWide.
  ///
  /// In ar, this message translates to:
  /// **'على مستوى الفرع بالكامل'**
  String get timeBlocksBranchWide;

  /// No description provided for @resourcesSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ المورد بنجاح.'**
  String get resourcesSavedToast;

  /// No description provided for @teamTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفريق والصلاحيات'**
  String get teamTitle;

  /// No description provided for @teamInviteCta.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء رابط دعوة مدير'**
  String get teamInviteCta;

  /// No description provided for @teamInviteNote.
  ///
  /// In ar, this message translates to:
  /// **'تتم مشاركة رابط الدعوة يدوياً عبر واتساب أو قائمة المشاركة ولا تُرسل رسائل نصية تلقائية.'**
  String get teamInviteNote;

  /// No description provided for @teamInviteReadyTitle.
  ///
  /// In ar, this message translates to:
  /// **'رابط الدعوة جاهز للمشاركة'**
  String get teamInviteReadyTitle;

  /// No description provided for @teamInviteShareCta.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رابط الدعوة'**
  String get teamInviteShareCta;

  /// No description provided for @teamInviteCopyCta.
  ///
  /// In ar, this message translates to:
  /// **'نسخ الرابط'**
  String get teamInviteCopyCta;

  /// No description provided for @teamInviteCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ رابط الدعوة.'**
  String get teamInviteCopied;

  /// No description provided for @teamQuotaExceeded.
  ///
  /// In ar, this message translates to:
  /// **'وصلتِ للحد الأقصى للمديرين في خطتكِ الحالية. تبقى الصلاحيات الحالية كما هي.'**
  String get teamQuotaExceeded;

  /// No description provided for @teamEmptyState.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد أعضاء فريق مضافون بعد.'**
  String get teamEmptyState;

  /// No description provided for @teamRoleOwner.
  ///
  /// In ar, this message translates to:
  /// **'مالك'**
  String get teamRoleOwner;

  /// No description provided for @teamRoleManager.
  ///
  /// In ar, this message translates to:
  /// **'مدير'**
  String get teamRoleManager;

  /// No description provided for @teamStatusActive.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get teamStatusActive;

  /// No description provided for @teamStatusInvited.
  ///
  /// In ar, this message translates to:
  /// **'مدعو (بانتظار القبول)'**
  String get teamStatusInvited;

  /// No description provided for @teamStatusRevoked.
  ///
  /// In ar, this message translates to:
  /// **'ملغى'**
  String get teamStatusRevoked;

  /// No description provided for @teamManagePermissions.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الصلاحيات'**
  String get teamManagePermissions;

  /// No description provided for @teamRevokeCta.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء العضوية'**
  String get teamRevokeCta;

  /// No description provided for @teamRevokeConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء عضوية المدير'**
  String get teamRevokeConfirmTitle;

  /// No description provided for @teamRevokeConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إيقاف وصول هذا العضو فوراً لجميع الفروع.'**
  String get teamRevokeConfirmBody;

  /// No description provided for @teamPermissionsSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الصلاحيات بنجاح.'**
  String get teamPermissionsSaved;

  /// No description provided for @teamRevokedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء العضوية بنجاح.'**
  String get teamRevokedToast;

  /// No description provided for @teamBranchLabel.
  ///
  /// In ar, this message translates to:
  /// **'الفرع'**
  String get teamBranchLabel;

  /// No description provided for @teamGroupBookings.
  ///
  /// In ar, this message translates to:
  /// **'الحجوزات'**
  String get teamGroupBookings;

  /// No description provided for @teamGroupDeposits.
  ///
  /// In ar, this message translates to:
  /// **'العربون'**
  String get teamGroupDeposits;

  /// No description provided for @teamGroupServices.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات'**
  String get teamGroupServices;

  /// No description provided for @teamGroupPricing.
  ///
  /// In ar, this message translates to:
  /// **'التسعير'**
  String get teamGroupPricing;

  /// No description provided for @teamGroupResources.
  ///
  /// In ar, this message translates to:
  /// **'الموارد'**
  String get teamGroupResources;

  /// No description provided for @teamGroupMedia.
  ///
  /// In ar, this message translates to:
  /// **'المعرض والوسائط'**
  String get teamGroupMedia;

  /// No description provided for @teamGroupCrm.
  ///
  /// In ar, this message translates to:
  /// **'العملاء'**
  String get teamGroupCrm;

  /// No description provided for @teamGroupReviews.
  ///
  /// In ar, this message translates to:
  /// **'التقييمات'**
  String get teamGroupReviews;

  /// No description provided for @teamGroupCollabs.
  ///
  /// In ar, this message translates to:
  /// **'التعاونات'**
  String get teamGroupCollabs;

  /// No description provided for @lookPreviewBookCta.
  ///
  /// In ar, this message translates to:
  /// **'احجزي موعدك'**
  String get lookPreviewBookCta;

  /// No description provided for @lookPreviewViewServicesCta.
  ///
  /// In ar, this message translates to:
  /// **'عرض الخدمات'**
  String get lookPreviewViewServicesCta;

  /// No description provided for @lookPreviewDurationMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String lookPreviewDurationMinutes(int minutes);

  /// No description provided for @portfolioManageTitle.
  ///
  /// In ar, this message translates to:
  /// **'معرض الأعمال'**
  String get portfolioManageTitle;

  /// No description provided for @portfolioQuotaLabel.
  ///
  /// In ar, this message translates to:
  /// **'الإطلالات المنشورة: {used} من {max}'**
  String portfolioQuotaLabel(int used, int max);

  /// No description provided for @portfolioQuotaExceeded.
  ///
  /// In ar, this message translates to:
  /// **'وصلتِ للحد الأقصى للإطلالات المنشورة في خطتكِ الحالية. تبقى الأعمال المنشورة كما هي.'**
  String get portfolioQuotaExceeded;

  /// No description provided for @portfolioUploadImageCta.
  ///
  /// In ar, this message translates to:
  /// **'رفع صورة جديدة'**
  String get portfolioUploadImageCta;

  /// No description provided for @portfolioUploadVideoCta.
  ///
  /// In ar, this message translates to:
  /// **'رفع فيديو'**
  String get portfolioUploadVideoCta;

  /// No description provided for @portfolioUploadSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم رفع الإطلالة وحفظها كمسودة.'**
  String get portfolioUploadSuccess;

  /// No description provided for @portfolioUploadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر رفع الصورة. يمكنكِ إعادة المحاولة بنفس الطلب.'**
  String get portfolioUploadFailed;

  /// No description provided for @portfolioRetryUploadCta.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get portfolioRetryUploadCta;

  /// No description provided for @portfolioFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get portfolioFilterAll;

  /// No description provided for @portfolioFilterDraft.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get portfolioFilterDraft;

  /// No description provided for @portfolioFilterPublished.
  ///
  /// In ar, this message translates to:
  /// **'منشورة'**
  String get portfolioFilterPublished;

  /// No description provided for @portfolioFilterHidden.
  ///
  /// In ar, this message translates to:
  /// **'مخفية'**
  String get portfolioFilterHidden;

  /// No description provided for @portfolioEmptyState.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إطلالات في هذا التصنيف حالياً.'**
  String get portfolioEmptyState;

  /// No description provided for @portfolioUntitled.
  ///
  /// In ar, this message translates to:
  /// **'إطلالة بدون عنوان'**
  String get portfolioUntitled;

  /// No description provided for @portfolioEditCta.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get portfolioEditCta;

  /// No description provided for @portfolioPreviewAsClient.
  ///
  /// In ar, this message translates to:
  /// **'معاينة كعميلة'**
  String get portfolioPreviewAsClient;

  /// No description provided for @portfolioPublishCta.
  ///
  /// In ar, this message translates to:
  /// **'نشر الإطلالة'**
  String get portfolioPublishCta;

  /// No description provided for @portfolioHideCta.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء'**
  String get portfolioHideCta;

  /// No description provided for @portfolioItemTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'عنوان الإطلالة'**
  String get portfolioItemTitleLabel;

  /// No description provided for @portfolioItemCaptionLabel.
  ///
  /// In ar, this message translates to:
  /// **'وصف مختصر'**
  String get portfolioItemCaptionLabel;

  /// No description provided for @portfolioNoCategory.
  ///
  /// In ar, this message translates to:
  /// **'بدون تصنيف'**
  String get portfolioNoCategory;

  /// No description provided for @portfolioLinkServicesLabel.
  ///
  /// In ar, this message translates to:
  /// **'ربط بخدمات الفروع'**
  String get portfolioLinkServicesLabel;

  /// No description provided for @portfolioSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ تعديلات الإطلالة بنجاح.'**
  String get portfolioSavedToast;

  /// No description provided for @portfolioPublishedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم نشر الإطلالة بنجاح.'**
  String get portfolioPublishedToast;

  /// No description provided for @portfolioHiddenToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إخفاء الإطلالة.'**
  String get portfolioHiddenToast;

  /// No description provided for @portfolioRightsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إقرار الحقوق والموافقة'**
  String get portfolioRightsTitle;

  /// No description provided for @portfolioRightsFallbackBody.
  ///
  /// In ar, this message translates to:
  /// **'أقر بأنني أملك حقوق استخدام الصورة وحصلت على موافقة جميع الأشخاص الظاهرين فيها.'**
  String get portfolioRightsFallbackBody;

  /// No description provided for @portfolioRightsDocMissing.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل مستند إقرار الحقوق المنشور حالياً.'**
  String get portfolioRightsDocMissing;

  /// No description provided for @portfolioRightsSubjectsConsent.
  ///
  /// In ar, this message translates to:
  /// **'أؤكد الحصول على موافقة جميع الأشخاص الظاهرين في الصورة.'**
  String get portfolioRightsSubjectsConsent;

  /// No description provided for @portfolioRightsPhotographerConsent.
  ///
  /// In ar, this message translates to:
  /// **'أؤكد امتلاك حقوق النشر من المصوّر/الجهة المنتجة.'**
  String get portfolioRightsPhotographerConsent;

  /// No description provided for @planStatusTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخطة والمنح الترويجية'**
  String get planStatusTitle;

  /// No description provided for @planCurrentSourceLabel.
  ///
  /// In ar, this message translates to:
  /// **'مصدر الباقة الحالية'**
  String get planCurrentSourceLabel;

  /// No description provided for @planSourceFree.
  ///
  /// In ar, this message translates to:
  /// **'الباقة المجانية'**
  String get planSourceFree;

  /// No description provided for @planSourceGrant.
  ///
  /// In ar, this message translates to:
  /// **'منحة ترويجية مفعّلة'**
  String get planSourceGrant;

  /// No description provided for @planSourceTrial.
  ///
  /// In ar, this message translates to:
  /// **'فترة تجريبية'**
  String get planSourceTrial;

  /// No description provided for @planSourcePaid.
  ///
  /// In ar, this message translates to:
  /// **'اشتراك مدفوع'**
  String get planSourcePaid;

  /// No description provided for @planDaysRemaining.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {days} يوم'**
  String planDaysRemaining(int days);

  /// No description provided for @planExpiredGrantTitle.
  ///
  /// In ar, this message translates to:
  /// **'انتهت المنحة الترويجية السابقة'**
  String get planExpiredGrantTitle;

  /// No description provided for @planExpiredGrantBody.
  ///
  /// In ar, this message translates to:
  /// **'تبقى بياناتك وأعمالك المنشورة محفوظة كما هي. تُوقَف فقط الإجراءات الجديدة التي تتجاوز حدود الباقة المجانية، ولا تُخصم أي رسوم تلقائياً.'**
  String get planExpiredGrantBody;

  /// No description provided for @planLimitsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحدود والاستخدام الحالي'**
  String get planLimitsTitle;

  /// No description provided for @planLimitPortfolio.
  ///
  /// In ar, this message translates to:
  /// **'الإطلالات المنشورة'**
  String get planLimitPortfolio;

  /// No description provided for @planLimitBranches.
  ///
  /// In ar, this message translates to:
  /// **'الفروع'**
  String get planLimitBranches;

  /// No description provided for @planLimitManagers.
  ///
  /// In ar, this message translates to:
  /// **'المديرون'**
  String get planLimitManagers;

  /// No description provided for @planLimitCastings.
  ///
  /// In ar, this message translates to:
  /// **'الكاستينغ المنشور هذا الشهر'**
  String get planLimitCastings;

  /// No description provided for @planLimitInsights.
  ///
  /// In ar, this message translates to:
  /// **'مستوى التحليلات'**
  String get planLimitInsights;

  /// No description provided for @planInsightsBasic.
  ///
  /// In ar, this message translates to:
  /// **'أساسية'**
  String get planInsightsBasic;

  /// No description provided for @planInsightsExtended.
  ///
  /// In ar, this message translates to:
  /// **'ممتدة (90 يوماً)'**
  String get planInsightsExtended;

  /// No description provided for @planPostExpiryTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماذا يحدث بعد انتهاء أي منحة؟'**
  String get planPostExpiryTitle;

  /// No description provided for @planPostExpiryBody.
  ///
  /// In ar, this message translates to:
  /// **'تبقى بياناتك وحجوزاتك وأعمالك كما هي، وتُمنع فقط الإجراءات الجديدة التي تتجاوز الحد المجاني، ولا تُخصم أي رسوم تلقائياً.'**
  String get planPostExpiryBody;

  /// No description provided for @planSubscriptionsDisabledNote.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات المدفوعة غير مفعّلة حالياً في هذا الإصدار. لا توجد أي أسعار نهائية أو عمليات شراء داخل التطبيق.'**
  String get planSubscriptionsDisabledNote;

  /// No description provided for @homeNotificationsLabel.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get homeNotificationsLabel;

  /// No description provided for @homeGuestBannerTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصفّحي بحرية بدون تسجيل دخول'**
  String get homeGuestBannerTitle;

  /// No description provided for @homeGuestBannerBody.
  ///
  /// In ar, this message translates to:
  /// **'اكتشفي الإطلالات والخبراء، وسجّلي دخولك فقط عند إتمام الحجز.'**
  String get homeGuestBannerBody;

  /// No description provided for @homeSignInCta.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get homeSignInCta;

  /// No description provided for @homeAllAreas.
  ///
  /// In ar, this message translates to:
  /// **'كل المناطق'**
  String get homeAllAreas;

  /// No description provided for @homeRebookTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الحجز'**
  String get homeRebookTitle;

  /// No description provided for @homeRebookBody.
  ///
  /// In ar, this message translates to:
  /// **'حجزك السابق {code}'**
  String homeRebookBody(String code);

  /// No description provided for @homeRebookCta.
  ///
  /// In ar, this message translates to:
  /// **'احجزي مجدداً'**
  String get homeRebookCta;

  /// No description provided for @homeCategoriesTitle.
  ///
  /// In ar, this message translates to:
  /// **'التصنيفات'**
  String get homeCategoriesTitle;

  /// No description provided for @homeCategoriesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تصنيفات متاحة حالياً.'**
  String get homeCategoriesEmpty;

  /// No description provided for @homeCollectionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'مجموعات مختارة'**
  String get homeCollectionsTitle;

  /// No description provided for @homeTrendingLooksTitle.
  ///
  /// In ar, this message translates to:
  /// **'أحدث الإطلالات'**
  String get homeTrendingLooksTitle;

  /// No description provided for @homeTrendingLooksEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إطلالات منشورة في هذه المنطقة حالياً.'**
  String get homeTrendingLooksEmpty;

  /// No description provided for @homeLookFallbackTitle.
  ///
  /// In ar, this message translates to:
  /// **'إطلالة'**
  String get homeLookFallbackTitle;

  /// No description provided for @homeArtistsTitle.
  ///
  /// In ar, this message translates to:
  /// **'خبيرات التجميل'**
  String get homeArtistsTitle;

  /// No description provided for @homeArtistsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد خبيرات تجميل متاحات في هذه المنطقة حالياً.'**
  String get homeArtistsEmpty;

  /// No description provided for @homeCentersTitle.
  ///
  /// In ar, this message translates to:
  /// **'مراكز التجميل'**
  String get homeCentersTitle;

  /// No description provided for @homeCentersEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مراكز تجميل متاحة في هذه المنطقة حالياً.'**
  String get homeCentersEmpty;

  /// No description provided for @exploreTitle.
  ///
  /// In ar, this message translates to:
  /// **'استكشفي'**
  String get exploreTitle;

  /// No description provided for @exploreFilterButton.
  ///
  /// In ar, this message translates to:
  /// **'تصفية النتائج'**
  String get exploreFilterButton;

  /// No description provided for @exploreSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحثي عن إطلالة أو خبيرة أو مركز'**
  String get exploreSearchHint;

  /// No description provided for @exploreTabLooks.
  ///
  /// In ar, this message translates to:
  /// **'الإطلالات'**
  String get exploreTabLooks;

  /// No description provided for @exploreTabBrands.
  ///
  /// In ar, this message translates to:
  /// **'العلامات'**
  String get exploreTabBrands;

  /// No description provided for @exploreAllCategories.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get exploreAllCategories;

  /// No description provided for @exploreEmptyMessage.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج مطابقة للبحث الحالي.'**
  String get exploreEmptyMessage;

  /// No description provided for @exploreResetFilters.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط الفلاتر'**
  String get exploreResetFilters;

  /// No description provided for @exploreVerifiedRating.
  ///
  /// In ar, this message translates to:
  /// **'تقييم موثّق: {average} ({count} تقييم)'**
  String exploreVerifiedRating(String average, int count);

  /// No description provided for @exploreInsufficientRatings.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تقييمات كافية بعد'**
  String get exploreInsufficientRatings;

  /// No description provided for @exploreLoadMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get exploreLoadMore;

  /// No description provided for @exploreFilterTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصفية النتائج'**
  String get exploreFilterTitle;

  /// No description provided for @exploreFilterAvailabilityNote.
  ///
  /// In ar, this message translates to:
  /// **'يُتحقّق من التوافر الدقيق أثناء خطوة الحجز.'**
  String get exploreFilterAvailabilityNote;

  /// No description provided for @exploreLocationModeLabel.
  ///
  /// In ar, this message translates to:
  /// **'مكان تقديم الخدمة'**
  String get exploreLocationModeLabel;

  /// No description provided for @exploreAllLocations.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get exploreAllLocations;

  /// No description provided for @exploreLocationInBranch.
  ///
  /// In ar, this message translates to:
  /// **'داخل الفرع'**
  String get exploreLocationInBranch;

  /// No description provided for @exploreLocationHome.
  ///
  /// In ar, this message translates to:
  /// **'زيارة منزلية'**
  String get exploreLocationHome;

  /// No description provided for @explorePriceMinLabel.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأدنى للسعر'**
  String get explorePriceMinLabel;

  /// No description provided for @explorePriceMaxLabel.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأقصى للسعر'**
  String get explorePriceMaxLabel;

  /// No description provided for @exploreApplyFilters.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق الفلاتر'**
  String get exploreApplyFilters;

  /// No description provided for @lookDetailTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الإطلالة'**
  String get lookDetailTitle;

  /// No description provided for @lookDetailSaveLabel.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الإطلالة'**
  String get lookDetailSaveLabel;

  /// No description provided for @lookDetailShareLabel.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الإطلالة'**
  String get lookDetailShareLabel;

  /// No description provided for @lookDetailReportLabel.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ عن المحتوى'**
  String get lookDetailReportLabel;

  /// No description provided for @lookDetailBranchLabel.
  ///
  /// In ar, this message translates to:
  /// **'اختاري الفرع المتاح'**
  String get lookDetailBranchLabel;

  /// No description provided for @lookDetailOtherWorksTitle.
  ///
  /// In ar, this message translates to:
  /// **'أعمال أخرى للعلامة'**
  String get lookDetailOtherWorksTitle;

  /// No description provided for @brandProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملف العلامة'**
  String get brandProfileTitle;

  /// No description provided for @brandProfileSaveLabel.
  ///
  /// In ar, this message translates to:
  /// **'حفظ العلامة'**
  String get brandProfileSaveLabel;

  /// No description provided for @brandProfileShareLabel.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رابط العلامة'**
  String get brandProfileShareLabel;

  /// No description provided for @brandProfileTabServices.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات'**
  String get brandProfileTabServices;

  /// No description provided for @brandProfileTabWorks.
  ///
  /// In ar, this message translates to:
  /// **'الأعمال'**
  String get brandProfileTabWorks;

  /// No description provided for @brandProfileTabReviews.
  ///
  /// In ar, this message translates to:
  /// **'التقييمات'**
  String get brandProfileTabReviews;

  /// No description provided for @brandProfileTabBranches.
  ///
  /// In ar, this message translates to:
  /// **'الفروع'**
  String get brandProfileTabBranches;

  /// No description provided for @brandProfileUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح حاليًا'**
  String get brandProfileUnavailable;

  /// No description provided for @brandProfileWhatsappCta.
  ///
  /// In ar, this message translates to:
  /// **'تواصل عبر واتساب'**
  String get brandProfileWhatsappCta;

  /// No description provided for @brandProfileWhatsappPrefill.
  ///
  /// In ar, this message translates to:
  /// **'مرحباً، أرغب في الاستفسار عن خدمات {brandName}.'**
  String brandProfileWhatsappPrefill(String brandName);

  /// No description provided for @brandProfilePriceDiffersByBranch.
  ///
  /// In ar, this message translates to:
  /// **'السعر يختلف حسب الفرع'**
  String get brandProfilePriceDiffersByBranch;

  /// No description provided for @brandProfileNoServices.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد خدمات متاحة في هذا الفرع حالياً.'**
  String get brandProfileNoServices;

  /// No description provided for @brandProfileDepositRequired.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب عربوناً'**
  String get brandProfileDepositRequired;

  /// No description provided for @brandProfileApprovalRequired.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب موافقة'**
  String get brandProfileApprovalRequired;

  /// No description provided for @brandProfileNoWorks.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أعمال منشورة حالياً.'**
  String get brandProfileNoWorks;

  /// No description provided for @brandProfileHomeCoverageTitle.
  ///
  /// In ar, this message translates to:
  /// **'مناطق التغطية المنزلية'**
  String get brandProfileHomeCoverageTitle;

  /// No description provided for @bookingWizardTitle.
  ///
  /// In ar, this message translates to:
  /// **'حجز موعد'**
  String get bookingWizardTitle;

  /// No description provided for @bookingSuccessTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلب الحجز بنجاح'**
  String get bookingSuccessTitle;

  /// No description provided for @bookingSuccessStatus.
  ///
  /// In ar, this message translates to:
  /// **'حالة الحجز الحالية: {status}'**
  String bookingSuccessStatus(String status);

  /// No description provided for @bookingPaymentOutsideApp.
  ///
  /// In ar, this message translates to:
  /// **'الدفع يتم خارج التطبيق'**
  String get bookingPaymentOutsideApp;

  /// No description provided for @bookingViewDetailsCta.
  ///
  /// In ar, this message translates to:
  /// **'عرض تفاصيل الحجز'**
  String get bookingViewDetailsCta;

  /// No description provided for @bookingDecreaseQty.
  ///
  /// In ar, this message translates to:
  /// **'تقليل العدد'**
  String get bookingDecreaseQty;

  /// No description provided for @bookingIncreaseQty.
  ///
  /// In ar, this message translates to:
  /// **'زيادة العدد'**
  String get bookingIncreaseQty;

  /// No description provided for @bookingAddressLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان التفصيلي'**
  String get bookingAddressLabel;

  /// No description provided for @bookingAddressPrivacyNote.
  ///
  /// In ar, this message translates to:
  /// **'لا يظهر عنوانك التفصيلي للبراند إلا بعد تأكيد الحجز.'**
  String get bookingAddressPrivacyNote;

  /// No description provided for @bookingModeParallel.
  ///
  /// In ar, this message translates to:
  /// **'متوازي'**
  String get bookingModeParallel;

  /// No description provided for @bookingModeSequential.
  ///
  /// In ar, this message translates to:
  /// **'متتابع'**
  String get bookingModeSequential;

  /// No description provided for @bookingLoadSlotsCta.
  ///
  /// In ar, this message translates to:
  /// **'عرض الأوقات المتاحة'**
  String get bookingLoadSlotsCta;

  /// No description provided for @bookingNoSlotsAvailable.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أوقات متاحة في هذا اليوم.'**
  String get bookingNoSlotsAvailable;

  /// No description provided for @bookingSequentialAltBadge.
  ///
  /// In ar, this message translates to:
  /// **'خطة متتابعة بديلة — يرجى مراجعة الأوقات قبل المتابعة.'**
  String get bookingSequentialAltBadge;

  /// No description provided for @bookingAcceptSequentialAlt.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على تنفيذ الخدمات بشكل متتابع في هذا الموعد.'**
  String get bookingAcceptSequentialAlt;

  /// No description provided for @bookingSubtotalLabel.
  ///
  /// In ar, this message translates to:
  /// **'المجموع الفرعي'**
  String get bookingSubtotalLabel;

  /// No description provided for @bookingTravelFeeLabel.
  ///
  /// In ar, this message translates to:
  /// **'رسوم الانتقال'**
  String get bookingTravelFeeLabel;

  /// No description provided for @bookingTotalLabel.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي'**
  String get bookingTotalLabel;

  /// No description provided for @bookingDepositLabel.
  ///
  /// In ar, this message translates to:
  /// **'العربون المطلوب'**
  String get bookingDepositLabel;

  /// No description provided for @bookingApprovalNote.
  ///
  /// In ar, this message translates to:
  /// **'سيتم تأكيد الحجز بعد موافقة البراند.'**
  String get bookingApprovalNote;

  /// No description provided for @bookingDepositInstructionsAfterApproval.
  ///
  /// In ar, this message translates to:
  /// **'تظهر تعليمات تحويل العربون بعد موافقة العلامة على طلب الحجز.'**
  String get bookingDepositInstructionsAfterApproval;

  /// No description provided for @bookingSuccessReference.
  ///
  /// In ar, this message translates to:
  /// **'رقم الحجز: {bookingId}'**
  String bookingSuccessReference(String bookingId);

  /// No description provided for @bookingDraftSaveFailedNotice.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الاختيارات مؤقتاً على الجهاز؛ يمكنكِ المتابعة بعد تسجيل الدخول.'**
  String get bookingDraftSaveFailedNotice;

  /// No description provided for @bookingNotesLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات إضافية'**
  String get bookingNotesLabel;

  /// No description provided for @bookingAcceptNewPriceCta.
  ///
  /// In ar, this message translates to:
  /// **'قبول السعر الجديد'**
  String get bookingAcceptNewPriceCta;

  /// No description provided for @bookingSubmitCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد طلب الحجز'**
  String get bookingSubmitCta;

  /// No description provided for @bookingDraftExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحية المسودة السابقة. يرجى إعادة اختيار الموعد.'**
  String get bookingDraftExpired;

  /// No description provided for @bookingSlotTaken.
  ///
  /// In ar, this message translates to:
  /// **'الموعد المختار لم يعد متاحاً. اختاري وقتاً بديلاً.'**
  String get bookingSlotTaken;

  /// No description provided for @bookingPriceChanged.
  ///
  /// In ar, this message translates to:
  /// **'تغيّر السعر منذ اختيارك الموعد. راجعي السعر الجديد للمتابعة.'**
  String get bookingPriceChanged;

  /// No description provided for @bookingOfflineBlocked.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن إرسال الحجز أثناء انقطاع الاتصال. أعيدي المحاولة عند توفر الإنترنت.'**
  String get bookingOfflineBlocked;

  /// No description provided for @clientBookingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'حجوزاتي'**
  String get clientBookingsTitle;

  /// No description provided for @clientBookingsTabUpcoming.
  ///
  /// In ar, this message translates to:
  /// **'القادمة'**
  String get clientBookingsTabUpcoming;

  /// No description provided for @clientBookingsTabPast.
  ///
  /// In ar, this message translates to:
  /// **'السابقة'**
  String get clientBookingsTabPast;

  /// No description provided for @clientBookingsGuestPrompt.
  ///
  /// In ar, this message translates to:
  /// **'سجّلي دخولك لعرض حجوزاتك ومتابعتها.'**
  String get clientBookingsGuestPrompt;

  /// No description provided for @clientBookingsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حجوزات في هذا القسم حالياً.'**
  String get clientBookingsEmpty;

  /// No description provided for @clientBookingDetailTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الحجز'**
  String get clientBookingDetailTitle;

  /// No description provided for @clientBookingDepositTitle.
  ///
  /// In ar, this message translates to:
  /// **'حالة العربون'**
  String get clientBookingDepositTitle;

  /// No description provided for @clientBookingMarkDepositSentCta.
  ///
  /// In ar, this message translates to:
  /// **'أرسلت العربون'**
  String get clientBookingMarkDepositSentCta;

  /// No description provided for @clientBookingAckRefundCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد استلام الاسترداد'**
  String get clientBookingAckRefundCta;

  /// No description provided for @clientBookingDepositReferenceLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم مرجع التحويل (اختياري)'**
  String get clientBookingDepositReferenceLabel;

  /// No description provided for @clientBookingDepositMarkedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل إبلاغك بإرسال العربون.'**
  String get clientBookingDepositMarkedToast;

  /// No description provided for @clientBookingRescheduleCta.
  ///
  /// In ar, this message translates to:
  /// **'إعادة جدولة'**
  String get clientBookingRescheduleCta;

  /// No description provided for @clientBookingRescheduleKeepOriginalNote.
  ///
  /// In ar, this message translates to:
  /// **'يُحتفظ بالموعد الأصلي حتى تأكيد الجديد.'**
  String get clientBookingRescheduleKeepOriginalNote;

  /// No description provided for @clientBookingRescheduleFailedKept.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تغيير الموعد. تم الاحتفاظ بموعدك الأصلي.'**
  String get clientBookingRescheduleFailedKept;

  /// No description provided for @clientBookingCancelCta.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الحجز'**
  String get clientBookingCancelCta;

  /// No description provided for @clientBookingCancelConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت متأكدة من إلغاء هذا الحجز وفق السياسة المطبقة؟'**
  String get clientBookingCancelConfirmBody;

  /// No description provided for @clientBookingAckCompletionCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد إتمام الخدمة'**
  String get clientBookingAckCompletionCta;

  /// No description provided for @clientBookingReviewCta.
  ///
  /// In ar, this message translates to:
  /// **'إضافة تقييم'**
  String get clientBookingReviewCta;

  /// No description provided for @clientBookingDisputeCta.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن مشكلة'**
  String get clientBookingDisputeCta;

  /// No description provided for @savesTitle.
  ///
  /// In ar, this message translates to:
  /// **'المحفوظات'**
  String get savesTitle;

  /// No description provided for @savesTabProfessionals.
  ///
  /// In ar, this message translates to:
  /// **'المحترفات والمراكز'**
  String get savesTabProfessionals;

  /// No description provided for @savesGuestPrompt.
  ///
  /// In ar, this message translates to:
  /// **'سجّلي دخولك لعرض المحفوظات الخاصة بك.'**
  String get savesGuestPrompt;

  /// No description provided for @savesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عناصر محفوظة حالياً.'**
  String get savesEmpty;

  /// No description provided for @savesUnavailableItem.
  ///
  /// In ar, this message translates to:
  /// **'لم يعد متاحًا'**
  String get savesUnavailableItem;

  /// No description provided for @savesRemoveCta.
  ///
  /// In ar, this message translates to:
  /// **'إزالة'**
  String get savesRemoveCta;

  /// No description provided for @savesRecentlyViewedTitle.
  ///
  /// In ar, this message translates to:
  /// **'شاهدتِه مؤخراً (على هذا الجهاز فقط)'**
  String get savesRecentlyViewedTitle;

  /// No description provided for @rebookCurrentPricesBanner.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار والتوافر وفق التحديث الحالي. لا تُنسخ حالة العربون السابقة.'**
  String get rebookCurrentPricesBanner;

  /// No description provided for @rebookRemovedServicesWarning.
  ///
  /// In ar, this message translates to:
  /// **'خدمات لم تعد متاحة: {services}'**
  String rebookRemovedServicesWarning(String services);

  /// No description provided for @reviewSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقييم الخدمة'**
  String get reviewSheetTitle;

  /// No description provided for @reviewBodyLabel.
  ///
  /// In ar, this message translates to:
  /// **'اكتبي رأيك (اختياري)'**
  String get reviewBodyLabel;

  /// No description provided for @reviewSubmitCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال التقييم'**
  String get reviewSubmitCta;

  /// No description provided for @reviewMaxLengthError.
  ///
  /// In ar, this message translates to:
  /// **'يجب ألا يتجاوز التقييم ١٠٠٠ حرف.'**
  String get reviewMaxLengthError;

  /// No description provided for @reviewSubmittedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال تقييمك بنجاح.'**
  String get reviewSubmittedToast;

  /// No description provided for @reviewReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن تقييم'**
  String get reviewReportTitle;

  /// No description provided for @reviewReportNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل إضافية (اختياري)'**
  String get reviewReportNoteLabel;

  /// No description provided for @reviewReportSubmitCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال البلاغ'**
  String get reviewReportSubmitCta;

  /// No description provided for @reviewReportedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال البلاغ لفريق السلامة.'**
  String get reviewReportedToast;

  /// No description provided for @todayTitle.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get todayTitle;

  /// No description provided for @todayAllBranches.
  ///
  /// In ar, this message translates to:
  /// **'كل الفروع'**
  String get todayAllBranches;

  /// No description provided for @todayGrantExpiringBanner.
  ///
  /// In ar, this message translates to:
  /// **'تنتهي المنحة الترويجية خلال أقل من ١٤ يوماً. راجعي تفاصيل الخطة.'**
  String get todayGrantExpiringBanner;

  /// No description provided for @todayBookingsHeroCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} حجز اليوم'**
  String todayBookingsHeroCount(int count);

  /// No description provided for @todayQuickManualBooking.
  ///
  /// In ar, this message translates to:
  /// **'إضافة حجز خارجي'**
  String get todayQuickManualBooking;

  /// No description provided for @todayQuickBlockTime.
  ///
  /// In ar, this message translates to:
  /// **'حظر وقت'**
  String get todayQuickBlockTime;

  /// No description provided for @todayQuickShareLink.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رابط البراند'**
  String get todayQuickShareLink;

  /// No description provided for @todayCountersTitle.
  ///
  /// In ar, this message translates to:
  /// **'عدد الحجوزات حسب المصدر'**
  String get todayCountersTitle;

  /// No description provided for @todayOriginMarketplace.
  ///
  /// In ar, this message translates to:
  /// **'السوق'**
  String get todayOriginMarketplace;

  /// No description provided for @todayOriginShareLink.
  ///
  /// In ar, this message translates to:
  /// **'رابط البراند'**
  String get todayOriginShareLink;

  /// No description provided for @todayOriginManual.
  ///
  /// In ar, this message translates to:
  /// **'خارجي'**
  String get todayOriginManual;

  /// No description provided for @todayNeedsActionTitle.
  ///
  /// In ar, this message translates to:
  /// **'يحتاج إجراء اليوم'**
  String get todayNeedsActionTitle;

  /// No description provided for @todayNoActionsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إجراءات مطلوبة اليوم.'**
  String get todayNoActionsEmpty;

  /// No description provided for @todayActionApproval.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار الموافقة'**
  String get todayActionApproval;

  /// No description provided for @todayActionDeposit.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد العربون'**
  String get todayActionDeposit;

  /// No description provided for @todayActionHoldExpiring.
  ///
  /// In ar, this message translates to:
  /// **'مهلة العربون قاربت على الانتهاء'**
  String get todayActionHoldExpiring;

  /// No description provided for @calendarTitle.
  ///
  /// In ar, this message translates to:
  /// **'التقويم الموحّد'**
  String get calendarTitle;

  /// No description provided for @calendarDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get calendarDay;

  /// No description provided for @calendarWeek.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع'**
  String get calendarWeek;

  /// No description provided for @calendarEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مواعيد أو فترات حظر في هذه الفترة.'**
  String get calendarEmpty;

  /// No description provided for @manualBookingTitle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة حجز خارجي'**
  String get manualBookingTitle;

  /// No description provided for @manualBookingCreatedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الحجز الخارجي'**
  String get manualBookingCreatedTitle;

  /// No description provided for @manualBookingNoCommissionNotice.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحجز الخارجي لا ينشئ حساب عميلة أو تقييماً أو عمولة.'**
  String get manualBookingNoCommissionNotice;

  /// No description provided for @manualBookingCustomerNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم العميلة'**
  String get manualBookingCustomerNameLabel;

  /// No description provided for @manualBookingPhoneOptionalLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف (اختياري)'**
  String get manualBookingPhoneOptionalLabel;

  /// No description provided for @manualBookingChannelLabel.
  ///
  /// In ar, this message translates to:
  /// **'قناة الحجز'**
  String get manualBookingChannelLabel;

  /// No description provided for @manualBookingDepositVerifiedLabel.
  ///
  /// In ar, this message translates to:
  /// **'تم استلام العربون مسبقاً (تحقق يدوي)'**
  String get manualBookingDepositVerifiedLabel;

  /// No description provided for @manualBookingDepositPermissionNote.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب تسجيل استلام العربون صلاحية DEPOSITS_VERIFY؛ سيُحفظ كمنتظر للعربون.'**
  String get manualBookingDepositPermissionNote;

  /// No description provided for @manualBookingSubmitCta.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الحجز الخارجي'**
  String get manualBookingSubmitCta;

  /// No description provided for @businessBookingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'حجوزات البراند'**
  String get businessBookingsTitle;

  /// No description provided for @bookingAdminConfirmCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الحجز'**
  String get bookingAdminConfirmCta;

  /// No description provided for @bookingAdminRejectCta.
  ///
  /// In ar, this message translates to:
  /// **'رفض الطلب'**
  String get bookingAdminRejectCta;

  /// No description provided for @bookingAdminVerifyDepositCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد استلام العربون يدوياً'**
  String get bookingAdminVerifyDepositCta;

  /// No description provided for @bookingAdminDepositFailedCta.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل تعذّر العربون'**
  String get bookingAdminDepositFailedCta;

  /// No description provided for @bookingAdminMarkRefundPendingCta.
  ///
  /// In ar, this message translates to:
  /// **'بدء استرداد العربون'**
  String get bookingAdminMarkRefundPendingCta;

  /// No description provided for @bookingAdminMarkRefundedCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد إرسال الاسترداد'**
  String get bookingAdminMarkRefundedCta;

  /// No description provided for @bookingAdminCompleteCta.
  ///
  /// In ar, this message translates to:
  /// **'إتمام الخدمة'**
  String get bookingAdminCompleteCta;

  /// No description provided for @bookingAdminNoShowCta.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل عدم حضور'**
  String get bookingAdminNoShowCta;

  /// No description provided for @crmTitle.
  ///
  /// In ar, this message translates to:
  /// **'العملاء (CRM)'**
  String get crmTitle;

  /// No description provided for @crmPurposeNotice.
  ///
  /// In ar, this message translates to:
  /// **'تُستخدم بيانات العميلة لإدارة حجوزاتها لدى البراند فقط'**
  String get crmPurposeNotice;

  /// No description provided for @crmSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحثي بالاسم'**
  String get crmSearchHint;

  /// No description provided for @crmAddCustomerCta.
  ///
  /// In ar, this message translates to:
  /// **'إضافة عميلة يدوياً'**
  String get crmAddCustomerCta;

  /// No description provided for @crmEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عميلات مسجّلات بعد.'**
  String get crmEmpty;

  /// No description provided for @crmErasedLabel.
  ///
  /// In ar, this message translates to:
  /// **'عميلة محذوفة'**
  String get crmErasedLabel;

  /// No description provided for @crmBookForCustomerCta.
  ///
  /// In ar, this message translates to:
  /// **'حجز لهذه العميلة'**
  String get crmBookForCustomerCta;

  /// No description provided for @crmEraseCta.
  ///
  /// In ar, this message translates to:
  /// **'حذف البيانات'**
  String get crmEraseCta;

  /// No description provided for @crmEraseConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إخفاء اسم العميلة وحذف رقم هاتفها مع الاحتفاظ بسجل الحجوزات باسم عميلة محذوفة.'**
  String get crmEraseConfirmBody;

  /// No description provided for @reviewsManageTitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة التقييمات'**
  String get reviewsManageTitle;

  /// No description provided for @reviewsManageReplyCta.
  ///
  /// In ar, this message translates to:
  /// **'رد على التقييم'**
  String get reviewsManageReplyCta;

  /// No description provided for @insightsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحليلات البراند'**
  String get insightsTitle;

  /// No description provided for @insightsNoGuaranteedEarnings.
  ///
  /// In ar, this message translates to:
  /// **'هذه الأرقام للمتابعة فقط ولا تضمن أرباحاً محددة.'**
  String get insightsNoGuaranteedEarnings;

  /// No description provided for @insights30d.
  ///
  /// In ar, this message translates to:
  /// **'30 يوماً'**
  String get insights30d;

  /// No description provided for @insights90d.
  ///
  /// In ar, this message translates to:
  /// **'90 يوماً'**
  String get insights90d;

  /// No description provided for @insightsExternalLabel.
  ///
  /// In ar, this message translates to:
  /// **'خارج المنصة'**
  String get insightsExternalLabel;

  /// No description provided for @insightsConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'مؤكدة'**
  String get insightsConfirmed;

  /// No description provided for @insightsCompleted.
  ///
  /// In ar, this message translates to:
  /// **'مكتملة'**
  String get insightsCompleted;

  /// No description provided for @insightsCancelled.
  ///
  /// In ar, this message translates to:
  /// **'ملغاة'**
  String get insightsCancelled;

  /// No description provided for @insightsNoShow.
  ///
  /// In ar, this message translates to:
  /// **'عدم حضور'**
  String get insightsNoShow;

  /// No description provided for @insightsPending.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار الموافقة'**
  String get insightsPending;

  /// No description provided for @insightsReturningPct.
  ///
  /// In ar, this message translates to:
  /// **'نسبة العميلات العائدات'**
  String get insightsReturningPct;

  /// No description provided for @insightsOccupancyPct.
  ///
  /// In ar, this message translates to:
  /// **'نسبة الإشغال'**
  String get insightsOccupancyPct;

  /// No description provided for @activityLogTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل نشاط البراند'**
  String get activityLogTitle;

  /// No description provided for @activityLogEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أنشطة مسجّلة حتى الآن.'**
  String get activityLogEmpty;

  /// No description provided for @businessMoreBookings.
  ///
  /// In ar, this message translates to:
  /// **'حجوزات البراند'**
  String get businessMoreBookings;

  /// No description provided for @businessMoreCrm.
  ///
  /// In ar, this message translates to:
  /// **'العملاء (CRM)'**
  String get businessMoreCrm;

  /// No description provided for @businessMoreReviews.
  ///
  /// In ar, this message translates to:
  /// **'إدارة التقييمات'**
  String get businessMoreReviews;

  /// No description provided for @businessMoreInsights.
  ///
  /// In ar, this message translates to:
  /// **'تحليلات البراند'**
  String get businessMoreInsights;

  /// No description provided for @businessMoreActivity.
  ///
  /// In ar, this message translates to:
  /// **'سجل النشاط'**
  String get businessMoreActivity;

  /// No description provided for @collabHubTitle.
  ///
  /// In ar, this message translates to:
  /// **'التعاونات'**
  String get collabHubTitle;

  /// No description provided for @collabHubTrustGateTitle.
  ///
  /// In ar, this message translates to:
  /// **'الوصول المهني والتعاونات'**
  String get collabHubTrustGateTitle;

  /// No description provided for @collabHubPublishNotTrust.
  ///
  /// In ar, this message translates to:
  /// **'نشر البراند لا يمنح الوصول المهني تلقائيًا'**
  String get collabHubPublishNotTrust;

  /// No description provided for @collabHubRequestAccessCta.
  ///
  /// In ar, this message translates to:
  /// **'طلب الوصول المهني'**
  String get collabHubRequestAccessCta;

  /// No description provided for @collabHubRequestSentToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلب الوصول المهني بنجاح.'**
  String get collabHubRequestSentToast;

  /// No description provided for @collabHubPendingReviewTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبك قيد المراجعة'**
  String get collabHubPendingReviewTitle;

  /// No description provided for @collabHubPendingReviewBody.
  ///
  /// In ar, this message translates to:
  /// **'يقوم فريق السلامة بمراجعة بيانات البراند. لا يمكنك تفعيل الوصول المهني يدوياً.'**
  String get collabHubPendingReviewBody;

  /// No description provided for @collabHubRestrictedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الوصول المهني مقيّد'**
  String get collabHubRestrictedTitle;

  /// No description provided for @collabHubRestrictedBody.
  ///
  /// In ar, this message translates to:
  /// **'تم تقييد أو إلغاء الوصول المهني لهذا البراند. يمكنك تقديم اعتراض من مركز السلامة.'**
  String get collabHubRestrictedBody;

  /// No description provided for @collabHubAppealCta.
  ///
  /// In ar, this message translates to:
  /// **'تقديم اعتراض'**
  String get collabHubAppealCta;

  /// No description provided for @collabHubChecklistTitle.
  ///
  /// In ar, this message translates to:
  /// **'قائمة التحقق التلقائي'**
  String get collabHubChecklistTitle;

  /// No description provided for @collabHubChecklistPass.
  ///
  /// In ar, this message translates to:
  /// **'مستوفى'**
  String get collabHubChecklistPass;

  /// No description provided for @collabHubChecklistFail.
  ///
  /// In ar, this message translates to:
  /// **'غير مستوفى'**
  String get collabHubChecklistFail;

  /// No description provided for @collabHubNoChecksYet.
  ///
  /// In ar, this message translates to:
  /// **'لم تُجرَ فحوصات تلقائية بعد. أرسلي طلب الوصول المهني لبدء التقييم.'**
  String get collabHubNoChecksYet;

  /// No description provided for @collabHubSectionCastings.
  ///
  /// In ar, this message translates to:
  /// **'الكاستينغ'**
  String get collabHubSectionCastings;

  /// No description provided for @collabHubSectionDirectory.
  ///
  /// In ar, this message translates to:
  /// **'دليل الموديلز'**
  String get collabHubSectionDirectory;

  /// No description provided for @collabHubSectionApplications.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات والدعوات'**
  String get collabHubSectionApplications;

  /// No description provided for @collabHubSectionSessions.
  ///
  /// In ar, this message translates to:
  /// **'الجلسات والاتفاقات'**
  String get collabHubSectionSessions;

  /// No description provided for @todayCollabSummaryTitle.
  ///
  /// In ar, this message translates to:
  /// **'التعاونات'**
  String get todayCollabSummaryTitle;

  /// No description provided for @todayCollabPendingApps.
  ///
  /// In ar, this message translates to:
  /// **'طلبات معلّقة'**
  String get todayCollabPendingApps;

  /// No description provided for @todayCollabAwaitingSign.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار التوقيع'**
  String get todayCollabAwaitingSign;

  /// No description provided for @todayCollabDeliverablesDue.
  ///
  /// In ar, this message translates to:
  /// **'تسليمات مستحقة'**
  String get todayCollabDeliverablesDue;

  /// No description provided for @todayCollabUpcomingSessions.
  ///
  /// In ar, this message translates to:
  /// **'جلسات قادمة'**
  String get todayCollabUpcomingSessions;

  /// No description provided for @directoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'دليل الموديلز'**
  String get directoryTitle;

  /// No description provided for @directoryFiltersTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصفية الدليل'**
  String get directoryFiltersTitle;

  /// No description provided for @directoryOpenCallOnly.
  ///
  /// In ar, this message translates to:
  /// **'مفتوحة للتعاون فقط'**
  String get directoryOpenCallOnly;

  /// No description provided for @directoryWorkTypeHint.
  ///
  /// In ar, this message translates to:
  /// **'نوع العمل (مثال: عرائس، تصوير)'**
  String get directoryWorkTypeHint;

  /// No description provided for @directoryCompAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get directoryCompAll;

  /// No description provided for @directoryCompPaid.
  ///
  /// In ar, this message translates to:
  /// **'مدفوع'**
  String get directoryCompPaid;

  /// No description provided for @directoryCompTfp.
  ///
  /// In ar, this message translates to:
  /// **'TFP'**
  String get directoryCompTfp;

  /// No description provided for @directoryCompNegotiable.
  ///
  /// In ar, this message translates to:
  /// **'قابل للتفاوض'**
  String get directoryCompNegotiable;

  /// No description provided for @directoryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج مطابقة في دليل الموديلز حالياً.'**
  String get directoryEmpty;

  /// No description provided for @directoryQuotaTitle.
  ///
  /// In ar, this message translates to:
  /// **'وصلتِ للحد اليومي لعرض الدليل'**
  String get directoryQuotaTitle;

  /// No description provided for @directoryQuotaBody.
  ///
  /// In ar, this message translates to:
  /// **'يمكنكِ معاودة البحث والمشاهدة بعد إعادة تعيين الحد اليومي.'**
  String get directoryQuotaBody;

  /// No description provided for @directoryQuotaResetAt.
  ///
  /// In ar, this message translates to:
  /// **'موعد إعادة التعيين: {time}'**
  String directoryQuotaResetAt(String time);

  /// No description provided for @directoryEligibleReady.
  ///
  /// In ar, this message translates to:
  /// **'جاهزة للتأكيد'**
  String get directoryEligibleReady;

  /// No description provided for @directoryEligiblePending.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get directoryEligiblePending;

  /// No description provided for @directoryOpenCallBadge.
  ///
  /// In ar, this message translates to:
  /// **'مفتوحة للتعاون'**
  String get directoryOpenCallBadge;

  /// No description provided for @directoryProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملف الموديل'**
  String get directoryProfileTitle;

  /// No description provided for @directoryInviteCta.
  ///
  /// In ar, this message translates to:
  /// **'دعوة لكاستينج'**
  String get directoryInviteCta;

  /// No description provided for @directoryInviteCreateNewCta.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء كاستينج بدعوة خاصة'**
  String get directoryInviteCreateNewCta;

  /// No description provided for @directoryInviteNoCastings.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد كاستينغ نشطة حالياً. يمكنك إنشاء كاستينج بدعوة خاصة.'**
  String get directoryInviteNoCastings;

  /// No description provided for @directoryInviteSentToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال الدعوة بنجاح.'**
  String get directoryInviteSentToast;

  /// No description provided for @directoryPortfolioTitle.
  ///
  /// In ar, this message translates to:
  /// **'معرض الأعمال'**
  String get directoryPortfolioTitle;

  /// No description provided for @directoryPortfolioEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد صور مضافة في المعرض حالياً.'**
  String get directoryPortfolioEmpty;

  /// No description provided for @directoryOpenCallTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعلان الاستعداد للتعاون'**
  String get directoryOpenCallTitle;

  /// No description provided for @directoryRatingTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقييم التعاونات'**
  String get directoryRatingTitle;

  /// No description provided for @directoryRatingValue.
  ///
  /// In ar, this message translates to:
  /// **'{average} ({count} تقييم)'**
  String directoryRatingValue(String average, int count);

  /// No description provided for @directoryBlockCta.
  ///
  /// In ar, this message translates to:
  /// **'حظر'**
  String get directoryBlockCta;

  /// No description provided for @directoryReportCta.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ'**
  String get directoryReportCta;

  /// No description provided for @directoryCapReached.
  ///
  /// In ar, this message translates to:
  /// **'تم الوصول للحد الأقصى لصفحات الدليل.'**
  String get directoryCapReached;

  /// No description provided for @castingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الكاستينغ'**
  String get castingsTitle;

  /// No description provided for @castingsCreateCta.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء كاستينغ'**
  String get castingsCreateCta;

  /// No description provided for @castingsEditTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الكاستينغ'**
  String get castingsEditTitle;

  /// No description provided for @castingsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد كاستينغ مسجّلة بعد.'**
  String get castingsEmpty;

  /// No description provided for @castingsFilledBadge.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل العدد'**
  String get castingsFilledBadge;

  /// No description provided for @castingsPendingReviewNote.
  ///
  /// In ar, this message translates to:
  /// **'يظهر هذا الكاستينغ للبراند فقط حتى إتمام مراجعة الكاستينغ الأول من فريق السلامة.'**
  String get castingsPendingReviewNote;

  /// No description provided for @castingsChangesRequestedTitle.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب تعديلات من فريق السلامة'**
  String get castingsChangesRequestedTitle;

  /// No description provided for @castingsRejectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض نشر الكاستينغ'**
  String get castingsRejectedTitle;

  /// No description provided for @castingsQuotaExceeded.
  ///
  /// In ar, this message translates to:
  /// **'وصلتِ للحد الشهري لنشر الكاستينغ في خطتك الحالية.'**
  String get castingsQuotaExceeded;

  /// No description provided for @castingsStepIdea.
  ///
  /// In ar, this message translates to:
  /// **'الفكرة والوصف'**
  String get castingsStepIdea;

  /// No description provided for @castingsStepVenue.
  ///
  /// In ar, this message translates to:
  /// **'المكان والوقت'**
  String get castingsStepVenue;

  /// No description provided for @castingsStepTerms.
  ///
  /// In ar, this message translates to:
  /// **'الموديلز والمقابل'**
  String get castingsStepTerms;

  /// No description provided for @castingsTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'عنوان الكاستينغ'**
  String get castingsTitleLabel;

  /// No description provided for @castingsDescriptionLabel.
  ///
  /// In ar, this message translates to:
  /// **'وصف الكاستينغ'**
  String get castingsDescriptionLabel;

  /// No description provided for @castingsWorkTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع العمل'**
  String get castingsWorkTypeLabel;

  /// No description provided for @castingsVenueTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع المكان المهني'**
  String get castingsVenueTypeLabel;

  /// No description provided for @castingsVenueStudio.
  ///
  /// In ar, this message translates to:
  /// **'استوديو'**
  String get castingsVenueStudio;

  /// No description provided for @castingsVenueSalon.
  ///
  /// In ar, this message translates to:
  /// **'مقر الصالون'**
  String get castingsVenueSalon;

  /// No description provided for @castingsVenueProfessional.
  ///
  /// In ar, this message translates to:
  /// **'مكان مهني مرخّص'**
  String get castingsVenueProfessional;

  /// No description provided for @castingsVenueNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المكان'**
  String get castingsVenueNameLabel;

  /// No description provided for @castingsVenueAddressLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان التفصيلي للمكان'**
  String get castingsVenueAddressLabel;

  /// No description provided for @castingsBranchLabel.
  ///
  /// In ar, this message translates to:
  /// **'الفرع'**
  String get castingsBranchLabel;

  /// No description provided for @castingsAreaLabel.
  ///
  /// In ar, this message translates to:
  /// **'المنطقة'**
  String get castingsAreaLabel;

  /// No description provided for @castingsStartsAtLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ ووقت البدء'**
  String get castingsStartsAtLabel;

  /// No description provided for @castingsEndsAtLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ ووقت الانتهاء'**
  String get castingsEndsAtLabel;

  /// No description provided for @castingsSlotsLabel.
  ///
  /// In ar, this message translates to:
  /// **'عدد الموديلز المطلوب'**
  String get castingsSlotsLabel;

  /// No description provided for @castingsCompSummaryLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملخص المقابل'**
  String get castingsCompSummaryLabel;

  /// No description provided for @castingsVisibilityLabel.
  ///
  /// In ar, this message translates to:
  /// **'نطاق الظهور'**
  String get castingsVisibilityLabel;

  /// No description provided for @castingsVisibilityPublic.
  ///
  /// In ar, this message translates to:
  /// **'مفتوح للموديلز المؤهلات'**
  String get castingsVisibilityPublic;

  /// No description provided for @castingsVisibilityInviteOnly.
  ///
  /// In ar, this message translates to:
  /// **'بدعوة خاصة فقط'**
  String get castingsVisibilityInviteOnly;

  /// No description provided for @castingsSaveDraftCta.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كمسودة'**
  String get castingsSaveDraftCta;

  /// No description provided for @castingsPublishCta.
  ///
  /// In ar, this message translates to:
  /// **'نشر الكاستينغ'**
  String get castingsPublishCta;

  /// No description provided for @castingsSubmitReviewCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال للمراجعة'**
  String get castingsSubmitReviewCta;

  /// No description provided for @castingsCloseCta.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق باب التقديم'**
  String get castingsCloseCta;

  /// No description provided for @castingsCancelCta.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الكاستينغ'**
  String get castingsCancelCta;

  /// No description provided for @castingsCancelConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الكاستينغ'**
  String get castingsCancelConfirmTitle;

  /// No description provided for @castingsCancelConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيؤدي إلغاء الكاستينغ إلى إغلاق جميع الطلبات والدعوات المفتوحة المرتبطة به.'**
  String get castingsCancelConfirmBody;

  /// No description provided for @castingsViewAppsCta.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات'**
  String get castingsViewAppsCta;

  /// No description provided for @castingsSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ مسودة الكاستينغ.'**
  String get castingsSavedToast;

  /// No description provided for @castingsPublishedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال الكاستينغ بنجاح.'**
  String get castingsPublishedToast;

  /// No description provided for @castingsClosedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق الكاستينغ.'**
  String get castingsClosedToast;

  /// No description provided for @castingsCancelledToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الكاستينغ.'**
  String get castingsCancelledToast;

  /// No description provided for @termsEditorTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحرير بنود التعاون'**
  String get termsEditorTitle;

  /// No description provided for @termsVersionBadge.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version}'**
  String termsVersionBadge(int version);

  /// No description provided for @termsNewVersionWarning.
  ///
  /// In ar, this message translates to:
  /// **'سيؤدي تعديل البنود إلى إنشاء نسخة جديدة تتطلب موافقة الطرفين مجددًا.'**
  String get termsNewVersionWarning;

  /// No description provided for @termsCompAmountLabel.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ (بالجنيه المصري)'**
  String get termsCompAmountLabel;

  /// No description provided for @termsDeliverablesTitle.
  ///
  /// In ar, this message translates to:
  /// **'التسليمات المتفق عليها'**
  String get termsDeliverablesTitle;

  /// No description provided for @termsAddDeliverableCta.
  ///
  /// In ar, this message translates to:
  /// **'إضافة تسليم'**
  String get termsAddDeliverableCta;

  /// No description provided for @termsDeliverableTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع التسليم (مثال: صور معدّلة)'**
  String get termsDeliverableTypeLabel;

  /// No description provided for @termsDeliverableQtyLabel.
  ///
  /// In ar, this message translates to:
  /// **'العدد'**
  String get termsDeliverableQtyLabel;

  /// No description provided for @termsDeliverableOwedByBrand.
  ///
  /// In ar, this message translates to:
  /// **'على البراند'**
  String get termsDeliverableOwedByBrand;

  /// No description provided for @termsDeliverableOwedByModel.
  ///
  /// In ar, this message translates to:
  /// **'على الموديل'**
  String get termsDeliverableOwedByModel;

  /// No description provided for @termsBrandRespLabel.
  ///
  /// In ar, this message translates to:
  /// **'مسؤوليات البراند (سطر لكل بند)'**
  String get termsBrandRespLabel;

  /// No description provided for @termsModelRespLabel.
  ///
  /// In ar, this message translates to:
  /// **'مسؤوليات الموديل (سطر لكل بند)'**
  String get termsModelRespLabel;

  /// No description provided for @termsRightsTitle.
  ///
  /// In ar, this message translates to:
  /// **'مصفوفة حقوق استخدام الصور'**
  String get termsRightsTitle;

  /// No description provided for @termsRightPortfolio.
  ///
  /// In ar, this message translates to:
  /// **'معرض الأعمال (Portfolio)'**
  String get termsRightPortfolio;

  /// No description provided for @termsRightSocial.
  ///
  /// In ar, this message translates to:
  /// **'وسائل التواصل الاجتماعي'**
  String get termsRightSocial;

  /// No description provided for @termsRightPaidAds.
  ///
  /// In ar, this message translates to:
  /// **'الإعلانات المدفوعة'**
  String get termsRightPaidAds;

  /// No description provided for @termsRightPaidAdsHint.
  ///
  /// In ar, this message translates to:
  /// **'مغلقة افتراضياً لحماية حقوق الطرفين. فعّليها فقط عند الاتفاق الصريح.'**
  String get termsRightPaidAdsHint;

  /// No description provided for @termsRightCommercial.
  ///
  /// In ar, this message translates to:
  /// **'استخدامات تجارية أخرى'**
  String get termsRightCommercial;

  /// No description provided for @termsRightCommercialHint.
  ///
  /// In ar, this message translates to:
  /// **'مغلقة افتراضياً لحماية حقوق الطرفين. فعّليها فقط عند الاتفاق الصريح.'**
  String get termsRightCommercialHint;

  /// No description provided for @termsSendOfferCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال العرض'**
  String get termsSendOfferCta;

  /// No description provided for @termsValidationError.
  ///
  /// In ar, this message translates to:
  /// **'يرجى التأكد من صحة التوقيت والمبلغ والبنود.'**
  String get termsValidationError;

  /// No description provided for @applicationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات والدعوات'**
  String get applicationsTitle;

  /// No description provided for @applicationsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات أو دعوات حالياً.'**
  String get applicationsEmpty;

  /// No description provided for @applicationsShortlistCta.
  ///
  /// In ar, this message translates to:
  /// **'قائمة مختصرة'**
  String get applicationsShortlistCta;

  /// No description provided for @applicationsDeclineCta.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get applicationsDeclineCta;

  /// No description provided for @applicationsOfferCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال عرض'**
  String get applicationsOfferCta;

  /// No description provided for @applicationsUpdatedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث حالة الطلب.'**
  String get applicationsUpdatedToast;

  /// No description provided for @applicationsOfferSentToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال عرض البنود بنجاح.'**
  String get applicationsOfferSentToast;

  /// No description provided for @sessionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الجلسات والاتفاقات'**
  String get sessionsTitle;

  /// No description provided for @sessionsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد جلسات تعاون حالياً.'**
  String get sessionsEmpty;

  /// No description provided for @sessionDetailTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الجلسة'**
  String get sessionDetailTitle;

  /// No description provided for @sessionOccupancyLabel.
  ///
  /// In ar, this message translates to:
  /// **'المقاعد المشغولة (تشمل المشاركات محل النزاع): {occupied} من {total}'**
  String sessionOccupancyLabel(int occupied, int total);

  /// No description provided for @sessionCompleteCta.
  ///
  /// In ar, this message translates to:
  /// **'إتمام الجلسة'**
  String get sessionCompleteCta;

  /// No description provided for @sessionCancelCta.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الجلسة'**
  String get sessionCancelCta;

  /// No description provided for @sessionAmendNote.
  ///
  /// In ar, this message translates to:
  /// **'تبقى البنود الحالية سارية حتى موافقة جميع الأطراف المتأثرة.'**
  String get sessionAmendNote;

  /// No description provided for @sessionModelCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتفاق الموديل'**
  String get sessionModelCardTitle;

  /// No description provided for @agreementDetailTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الاتفاق'**
  String get agreementDetailTitle;

  /// No description provided for @agreementVersionTimelineTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل الإصدارات والفروقات'**
  String get agreementVersionTimelineTitle;

  /// No description provided for @agreementDiffTitle.
  ///
  /// In ar, this message translates to:
  /// **'التغييرات عن الإصدار السابق'**
  String get agreementDiffTitle;

  /// No description provided for @agreementConfirmCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الاتفاق'**
  String get agreementConfirmCta;

  /// No description provided for @agreementApproveCta.
  ///
  /// In ar, this message translates to:
  /// **'الموافقة على البنود'**
  String get agreementApproveCta;

  /// No description provided for @agreementSignerRequiredNote.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب تأكيد الاتفاق صلاحية التوقيع (SIGN_COLLABORATION) ورقم هاتف موثّق.'**
  String get agreementSignerRequiredNote;

  /// No description provided for @agreementEligibilityPending.
  ///
  /// In ar, this message translates to:
  /// **'الأهلية قيد المراجعة'**
  String get agreementEligibilityPending;

  /// No description provided for @agreementPaymentManualNotice.
  ///
  /// In ar, this message translates to:
  /// **'إقرار يدوي — لا يمثل تحققًا بنكيًا'**
  String get agreementPaymentManualNotice;

  /// No description provided for @agreementPaymentHiddenNote.
  ///
  /// In ar, this message translates to:
  /// **'المبالغ المالية متاحة فقط لصاحب صلاحية COLLAB_FINANCE_ACK.'**
  String get agreementPaymentHiddenNote;

  /// No description provided for @agreementPaymentMarkSent.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدفع يدوياً'**
  String get agreementPaymentMarkSent;

  /// No description provided for @agreementPaymentConfirmReceived.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الاستلام يدوياً'**
  String get agreementPaymentConfirmReceived;

  /// No description provided for @agreementPaymentDispute.
  ///
  /// In ar, this message translates to:
  /// **'نزاع على الدفع'**
  String get agreementPaymentDispute;

  /// No description provided for @agreementDeliverablesTitle.
  ///
  /// In ar, this message translates to:
  /// **'التسليمات'**
  String get agreementDeliverablesTitle;

  /// No description provided for @agreementSubmitLinkCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رابط التسليم (HTTPS)'**
  String get agreementSubmitLinkCta;

  /// No description provided for @agreementReceiveDeliverableCta.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الاستلام'**
  String get agreementReceiveDeliverableCta;

  /// No description provided for @agreementRevisionCta.
  ///
  /// In ar, this message translates to:
  /// **'طلب تعديل'**
  String get agreementRevisionCta;

  /// No description provided for @agreementWaiveCta.
  ///
  /// In ar, this message translates to:
  /// **'إعفاء'**
  String get agreementWaiveCta;

  /// No description provided for @agreementPhoneShareTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رقم الهاتف'**
  String get agreementPhoneShareTitle;

  /// No description provided for @agreementPhoneGrantCta.
  ///
  /// In ar, this message translates to:
  /// **'منح موافقة مشاركة الرقم'**
  String get agreementPhoneGrantCta;

  /// No description provided for @agreementPhoneRevokeCta.
  ///
  /// In ar, this message translates to:
  /// **'سحب موافقة مشاركة الرقم'**
  String get agreementPhoneRevokeCta;

  /// No description provided for @agreementPhoneRevealCta.
  ///
  /// In ar, this message translates to:
  /// **'إظهار وسيلة التواصل'**
  String get agreementPhoneRevealCta;

  /// No description provided for @agreementDisputesTitle.
  ///
  /// In ar, this message translates to:
  /// **'النزاعات'**
  String get agreementDisputesTitle;

  /// No description provided for @agreementOpenDisputeCta.
  ///
  /// In ar, this message translates to:
  /// **'فتح نزاع'**
  String get agreementOpenDisputeCta;

  /// No description provided for @agreementReviewTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقييم التعاون'**
  String get agreementReviewTitle;

  /// No description provided for @agreementReviewFrozen.
  ///
  /// In ar, this message translates to:
  /// **'التقييمات مجمّدة حالياً لوجود نزاع مفتوح.'**
  String get agreementReviewFrozen;

  /// No description provided for @agreementReviewWaiting.
  ///
  /// In ar, this message translates to:
  /// **'التقييم الأعمى قيد الانتظار حتى نشر تقييم الطرف الآخر أو انتهاء المهلة.'**
  String get agreementReviewWaiting;

  /// No description provided for @agreementCancelCta.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الاتفاق'**
  String get agreementCancelCta;

  /// No description provided for @agreementCancelReleaseNote.
  ///
  /// In ar, this message translates to:
  /// **'يتم تحرير الموارد المشتركة فقط عند عدم بقاء اتفاق مؤكد أو متنازع عليه.'**
  String get agreementCancelReleaseNote;

  /// No description provided for @agreementReasonHint.
  ///
  /// In ar, this message translates to:
  /// **'اذكري السبب بوضوح'**
  String get agreementReasonHint;

  /// No description provided for @agreementConfirmCastingFull.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل عدد المقاعد المتاحة في هذا الكاستينغ.'**
  String get agreementConfirmCastingFull;

  /// No description provided for @agreementConfirmSlotUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الموعد أو المورد لم يعد متاحاً.'**
  String get agreementConfirmSlotUnavailable;

  /// No description provided for @agreementConfirmBlocked.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تأكيد الاتفاق حالياً. يرجى مراجعة حالة التحقق والأهلية.'**
  String get agreementConfirmBlocked;

  /// No description provided for @agreementRebookCta.
  ///
  /// In ar, this message translates to:
  /// **'دعوة لتعاون متكرر'**
  String get agreementRebookCta;

  /// No description provided for @agreementActionDoneToast.
  ///
  /// In ar, this message translates to:
  /// **'تم تنفيذ الإجراء بنجاح.'**
  String get agreementActionDoneToast;

  /// No description provided for @rebookCollabTitle.
  ///
  /// In ar, this message translates to:
  /// **'دعوة لتعاون متكرر'**
  String get rebookCollabTitle;

  /// No description provided for @rebookCollabBanner.
  ///
  /// In ar, this message translates to:
  /// **'اتفاق جديد — موافقات وحقوق جديدة، لا يُرحَّل أي توقيع سابق.'**
  String get rebookCollabBanner;

  /// No description provided for @rebookCollabVerificationNote.
  ///
  /// In ar, this message translates to:
  /// **'سيُطلب التحقق عند التأكيد إن لزم.'**
  String get rebookCollabVerificationNote;

  /// No description provided for @rebookCollabRightsOffNote.
  ///
  /// In ar, this message translates to:
  /// **'تبدأ جميع حقوق استخدام الصور مغلقة حتى إعادة الموافقة عليها.'**
  String get rebookCollabRightsOffNote;

  /// No description provided for @rebookCollabSendCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال دعوة التعاون الجديد'**
  String get rebookCollabSendCta;

  /// No description provided for @rebookCollabSentToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء مسودة دعوة التعاون الجديد بنجاح.'**
  String get rebookCollabSentToast;

  /// No description provided for @modelOnboardingTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء ملف موديل'**
  String get modelOnboardingTitle;

  /// No description provided for @modelOnboardingNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم المعروض'**
  String get modelOnboardingNameLabel;

  /// No description provided for @modelOnboardingDobLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الميلاد'**
  String get modelOnboardingDobLabel;

  /// No description provided for @modelOnboardingPickDob.
  ///
  /// In ar, this message translates to:
  /// **'اختيار تاريخ الميلاد'**
  String get modelOnboardingPickDob;

  /// No description provided for @modelOnboardingAdultDecl.
  ///
  /// In ar, this message translates to:
  /// **'أقرّ بأن عمري ١٨ عاماً أو أكثر.'**
  String get modelOnboardingAdultDecl;

  /// No description provided for @modelOnboardingTermsDecl.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على شروط التعاون وسياسة الخصوصية.'**
  String get modelOnboardingTermsDecl;

  /// No description provided for @modelOnboardingEmailOptional.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني (اختياري)'**
  String get modelOnboardingEmailOptional;

  /// No description provided for @modelOnboardingPhotoLabel.
  ///
  /// In ar, this message translates to:
  /// **'صورة الملف الشخصي'**
  String get modelOnboardingPhotoLabel;

  /// No description provided for @modelOnboardingPickPhotoCta.
  ///
  /// In ar, this message translates to:
  /// **'اختيار صورة شخصية'**
  String get modelOnboardingPickPhotoCta;

  /// No description provided for @modelOnboardingPhotoReady.
  ///
  /// In ar, this message translates to:
  /// **'تم تجهيز الصورة ورفعها بنجاح.'**
  String get modelOnboardingPhotoReady;

  /// No description provided for @modelOnboardingNoSelfieNote.
  ///
  /// In ar, this message translates to:
  /// **'لا يُطلب سيلفي أو مستند هوية في هذه الخطوة.'**
  String get modelOnboardingNoSelfieNote;

  /// No description provided for @modelOnboardingSubmitCta.
  ///
  /// In ar, this message translates to:
  /// **'إتمام التسجيل'**
  String get modelOnboardingSubmitCta;

  /// No description provided for @modelOnboardingUnder18Title.
  ///
  /// In ar, this message translates to:
  /// **'التسجيل غير متاح لمن هنّ دون ١٨ عاماً'**
  String get modelOnboardingUnder18Title;

  /// No description provided for @modelOnboardingUnder18Body.
  ///
  /// In ar, this message translates to:
  /// **'هذه التجربة مخصصة للبالغات ١٨ عاماً فأكثر فقط وفق السياسات المعتمدة.'**
  String get modelOnboardingUnder18Body;

  /// No description provided for @modelOnboardingDoneTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء ملف الموديل'**
  String get modelOnboardingDoneTitle;

  /// No description provided for @modelOnboardingPhoneBadge.
  ///
  /// In ar, this message translates to:
  /// **'تم توثيق الرقم'**
  String get modelOnboardingPhoneBadge;

  /// No description provided for @modelOnboardingPhotoPendingBadge.
  ///
  /// In ar, this message translates to:
  /// **'توثيق الصورة قيد الانتظار'**
  String get modelOnboardingPhotoPendingBadge;

  /// No description provided for @modelOnboardingEligibilitySummary.
  ///
  /// In ar, this message translates to:
  /// **'يمكنكِ التقديم على الفرص الآن مجاناً؛ تأكيد الاتفاقات يتطلب استيفاء الأهلية وتوثيق الصورة لاحقاً.'**
  String get modelOnboardingEligibilitySummary;

  /// No description provided for @modelOnboardingContinueCta.
  ///
  /// In ar, this message translates to:
  /// **'استكشاف الفرص'**
  String get modelOnboardingContinueCta;

  /// No description provided for @modelOppsTitle.
  ///
  /// In ar, this message translates to:
  /// **'فرص التعاون'**
  String get modelOppsTitle;

  /// No description provided for @modelOppsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد فرص تعاون متاحة حالياً.'**
  String get modelOppsEmpty;

  /// No description provided for @modelOppsDetailTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الفرصة'**
  String get modelOppsDetailTitle;

  /// No description provided for @modelOppsFreeApplyNote.
  ///
  /// In ar, this message translates to:
  /// **'التقديم مجاني ولا يحجز وقتكِ.'**
  String get modelOppsFreeApplyNote;

  /// No description provided for @modelOppsApplyCta.
  ///
  /// In ar, this message translates to:
  /// **'قدّمي الآن'**
  String get modelOppsApplyCta;

  /// No description provided for @modelOppsAlreadyApplied.
  ///
  /// In ar, this message translates to:
  /// **'تم التقديم مسبقاً'**
  String get modelOppsAlreadyApplied;

  /// No description provided for @modelOppsApplyNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة اختيارية (حتى 300 حرف)'**
  String get modelOppsApplyNoteLabel;

  /// No description provided for @modelOppsApplySentToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلبك بنجاح.'**
  String get modelOppsApplySentToast;

  /// No description provided for @modelOppsSlotsLeft.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {count} مقعد'**
  String modelOppsSlotsLeft(int count);

  /// No description provided for @modelAppsTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلباتي ودعواتي'**
  String get modelAppsTitle;

  /// No description provided for @modelAppsTabApplied.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات'**
  String get modelAppsTabApplied;

  /// No description provided for @modelAppsTabInvited.
  ///
  /// In ar, this message translates to:
  /// **'الدعوات'**
  String get modelAppsTabInvited;

  /// No description provided for @modelAppsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عناصر في هذا القسم حالياً.'**
  String get modelAppsEmpty;

  /// No description provided for @modelAppsWithdrawCta.
  ///
  /// In ar, this message translates to:
  /// **'سحب الطلب'**
  String get modelAppsWithdrawCta;

  /// No description provided for @modelAppsDeclineCta.
  ///
  /// In ar, this message translates to:
  /// **'رفض الدعوة'**
  String get modelAppsDeclineCta;

  /// No description provided for @modelAppsAcceptOfferCta.
  ///
  /// In ar, this message translates to:
  /// **'قبول العرض'**
  String get modelAppsAcceptOfferCta;

  /// No description provided for @modelAppsCounterCta.
  ///
  /// In ar, this message translates to:
  /// **'عرض مضاد'**
  String get modelAppsCounterCta;

  /// No description provided for @modelAppsPendingProposal.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار إرسال البنود من الموقّع المصرَّح له لدى البراند.'**
  String get modelAppsPendingProposal;

  /// No description provided for @modelAppsTermsChanged.
  ///
  /// In ar, this message translates to:
  /// **'تم تعديل البنود — راجعي الفروقات قبل الموافقة مجدداً.'**
  String get modelAppsTermsChanged;

  /// No description provided for @modelCollabsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعاوناتي'**
  String get modelCollabsTitle;

  /// No description provided for @modelCollabsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد اتفاقات تعاون مسجّلة بعد.'**
  String get modelCollabsEmpty;

  /// No description provided for @modelCollabsBusySlotsTitle.
  ///
  /// In ar, this message translates to:
  /// **'جدولي المحجوز'**
  String get modelCollabsBusySlotsTitle;

  /// No description provided for @modelCollabsIsolationBanner.
  ///
  /// In ar, this message translates to:
  /// **'تظهر لكِ هنا بنودكِ وأجركِ ووقتكِ الخاص فقط.'**
  String get modelCollabsIsolationBanner;

  /// No description provided for @modelCollabsVerifyCta.
  ///
  /// In ar, this message translates to:
  /// **'بدء توثيق الصورة'**
  String get modelCollabsVerifyCta;

  /// No description provided for @modelCollabsEligibilityPending.
  ///
  /// In ar, this message translates to:
  /// **'أهليتكِ قيد المراجعة بانتظار اعتماد السياسة القانونية. لا يمكن تأكيد اتفاقات جديدة الآن.'**
  String get modelCollabsEligibilityPending;

  /// No description provided for @modelCollabsAdditionalEvidence.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب مستندات إضافية — لا يوجد رفع ملفات في هذا الإصدار؛ يرجى التواصل مع الدعم.'**
  String get modelCollabsAdditionalEvidence;

  /// No description provided for @modelCollabsPhotoVerifiedLabel.
  ///
  /// In ar, this message translates to:
  /// **'تم توثيق الصورة فقط'**
  String get modelCollabsPhotoVerifiedLabel;

  /// No description provided for @verificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'توثيق الصورة'**
  String get verificationTitle;

  /// No description provided for @verificationConsentTitle.
  ///
  /// In ar, this message translates to:
  /// **'كيف يعمل التوثيق الحي؟'**
  String get verificationConsentTitle;

  /// No description provided for @verificationConsentBody.
  ///
  /// In ar, this message translates to:
  /// **'تُطابق لقطة حية قصيرة مع صورة ملفكِ الشخصي لدى مزوّد التحقق المعتمد فقط. لا تُعرض اللقطة لأي براند أو مستخدمة أخرى، وتُحفظ وفق سياسة الاحتفاظ المعتمدة.'**
  String get verificationConsentBody;

  /// No description provided for @verificationConsentCheckbox.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على بدء جلسة مطابقة الصورة الحية.'**
  String get verificationConsentCheckbox;

  /// No description provided for @verificationStartCta.
  ///
  /// In ar, this message translates to:
  /// **'بدء جلسة التوثيق'**
  String get verificationStartCta;

  /// No description provided for @verificationCameraHint.
  ///
  /// In ar, this message translates to:
  /// **'ضعي وجهك داخل الإطار البيضاوي في إضاءة واضحة.'**
  String get verificationCameraHint;

  /// No description provided for @verificationCameraCaptureCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال اللقطة للفحص'**
  String get verificationCameraCaptureCta;

  /// No description provided for @verificationProcessingTitle.
  ///
  /// In ar, this message translates to:
  /// **'جاري التحقق من الخادم…'**
  String get verificationProcessingTitle;

  /// No description provided for @verificationProcessingBody.
  ///
  /// In ar, this message translates to:
  /// **'تُحدَّد النتيجة من الخادم فقط. يرجى الانتظار قليلاً.'**
  String get verificationProcessingBody;

  /// No description provided for @verificationSuccessTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم توثيق الصورة بنجاح'**
  String get verificationSuccessTitle;

  /// No description provided for @verificationSuccessCaveat.
  ///
  /// In ar, this message translates to:
  /// **'تم توثيق الصورة فقط — لا يمثل ذلك تحققاً من العمر أو الهوية القانونية.'**
  String get verificationSuccessCaveat;

  /// No description provided for @verificationFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت مطابقة الصورة'**
  String get verificationFailedTitle;

  /// No description provided for @verificationFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'تأكدي من الإضاءة الجيدة وثبات الكاميرا ثم أعيدي المحاولة وفق الحد المسموح.'**
  String get verificationFailedBody;

  /// No description provided for @verificationRetryCta.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get verificationRetryCta;

  /// No description provided for @verificationExpiredTitle.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحية التوثيق السابق'**
  String get verificationExpiredTitle;

  /// No description provided for @verificationExpiredBody.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إعادة التحقق قبل تأكيد الاتفاق الجديد.'**
  String get verificationExpiredBody;

  /// No description provided for @verificationProviderPending.
  ///
  /// In ar, this message translates to:
  /// **'مزوّد التحقق الحي قيد الاعتماد النهائي لهذا الإصدار (OD-02).'**
  String get verificationProviderPending;

  /// No description provided for @modelProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملفي المهني'**
  String get modelProfileTitle;

  /// No description provided for @modelProfileBioLabel.
  ///
  /// In ar, this message translates to:
  /// **'نبذة مهنية'**
  String get modelProfileBioLabel;

  /// No description provided for @modelProfileWorkTypesLabel.
  ///
  /// In ar, this message translates to:
  /// **'مجالات العمل (افصلي بفاصلة)'**
  String get modelProfileWorkTypesLabel;

  /// No description provided for @modelProfileDirectoryVisible.
  ///
  /// In ar, this message translates to:
  /// **'الظهور للمحترفين الموثّقين في الدليل'**
  String get modelProfileDirectoryVisible;

  /// No description provided for @modelProfileShareLinkCta.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رابط الملف'**
  String get modelProfileShareLinkCta;

  /// No description provided for @modelProfileShareLinkCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء رابط الملف المقيّد.'**
  String get modelProfileShareLinkCopied;

  /// No description provided for @modelProfileOpenCallCta.
  ///
  /// In ar, this message translates to:
  /// **'إعلان الاستعداد للتعاون'**
  String get modelProfileOpenCallCta;

  /// No description provided for @modelProfileVerifyEarlyCta.
  ///
  /// In ar, this message translates to:
  /// **'توثيق الصورة مبكراً (اختياري)'**
  String get modelProfileVerifyEarlyCta;

  /// No description provided for @modelProfileAccountSettingsCta.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الحساب'**
  String get modelProfileAccountSettingsCta;

  /// No description provided for @modelProfileBadgesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الشارات والحالة'**
  String get modelProfileBadgesTitle;

  /// No description provided for @modelProfileSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ تعديلات الملف بنجاح.'**
  String get modelProfileSavedToast;

  /// No description provided for @modelPortfolioTitle.
  ///
  /// In ar, this message translates to:
  /// **'معرضي الخاص'**
  String get modelPortfolioTitle;

  /// No description provided for @modelPortfolioPrivacyBanner.
  ///
  /// In ar, this message translates to:
  /// **'مرئي لكِ وللمحترفين المصرَّح لهم فقط — لا يمكن تحويل المعرض إلى عام.'**
  String get modelPortfolioPrivacyBanner;

  /// No description provided for @modelPortfolioCollabRightsNote.
  ///
  /// In ar, this message translates to:
  /// **'صورة ناتجة عن تعاون — تخضع للحقوق الموقّعة في الاتفاق.'**
  String get modelPortfolioCollabRightsNote;

  /// No description provided for @modelPortfolioEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد صور في معرضكِ الخاص بعد.'**
  String get modelPortfolioEmpty;

  /// No description provided for @modelPortfolioUploadCta.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صورة خاصة'**
  String get modelPortfolioUploadCta;

  /// No description provided for @modelPortfolioHiddenLabel.
  ///
  /// In ar, this message translates to:
  /// **'مخفية'**
  String get modelPortfolioHiddenLabel;

  /// No description provided for @modelOpenCallTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعلان الاستعداد للتعاون'**
  String get modelOpenCallTitle;

  /// No description provided for @modelOpenCallActiveSwitch.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الإعلان في الدليل المهني'**
  String get modelOpenCallActiveSwitch;

  /// No description provided for @modelOpenCallAvailabilityLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة التوافر'**
  String get modelOpenCallAvailabilityLabel;

  /// No description provided for @modelOpenCallSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ إعدادات الإعلان.'**
  String get modelOpenCallSavedToast;

  /// No description provided for @notificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get notificationsTitle;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الكل كمقروء'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get notificationsFilterAll;

  /// No description provided for @notificationsFilterBooking.
  ///
  /// In ar, this message translates to:
  /// **'الحجوزات'**
  String get notificationsFilterBooking;

  /// No description provided for @notificationsFilterCollab.
  ///
  /// In ar, this message translates to:
  /// **'التعاونات'**
  String get notificationsFilterCollab;

  /// No description provided for @notificationsFilterSafety.
  ///
  /// In ar, this message translates to:
  /// **'السلامة'**
  String get notificationsFilterSafety;

  /// No description provided for @notificationsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إشعارات حالياً.'**
  String get notificationsEmpty;

  /// No description provided for @notificationsDisabledNote.
  ///
  /// In ar, this message translates to:
  /// **'يعمل صندوق الإشعارات داخل التطبيق حتى عند إيقاف الإشعارات الخارجية.'**
  String get notificationsDisabledNote;

  /// No description provided for @notificationsPermissionTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل تنبيهات الحجوزات والتعاونات'**
  String get notificationsPermissionTitle;

  /// No description provided for @notificationsPermissionBody.
  ///
  /// In ar, this message translates to:
  /// **'تصلكِ التحديثات داخل صندوق الإشعارات دائماً. يمكنكِ تفعيل التنبيهات الخارجية لاحقاً من إعدادات الجهاز، ولا نضمن وصول التنبيهات الفوري عبر الشبكة.'**
  String get notificationsPermissionBody;

  /// No description provided for @notificationsPermissionAllow.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get notificationsPermissionAllow;

  /// No description provided for @notificationsPermissionLater.
  ///
  /// In ar, this message translates to:
  /// **'ليس الآن'**
  String get notificationsPermissionLater;

  /// No description provided for @notificationsOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح إعدادات الإشعارات'**
  String get notificationsOpenSettings;

  /// No description provided for @preferencesTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفضيلات الإشعارات والخصوصية'**
  String get preferencesTitle;

  /// No description provided for @preferencesBookingLocked.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات الحجوزات الأساسية'**
  String get preferencesBookingLocked;

  /// No description provided for @preferencesSafetyLocked.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات السلامة والحساب'**
  String get preferencesSafetyLocked;

  /// No description provided for @preferencesLockedNote.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات إلزامية لضمان متابعة حجوزاتكِ وسلامة حسابكِ ولا يمكن إيقافها.'**
  String get preferencesLockedNote;

  /// No description provided for @preferencesCollabToggle.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات التعاونات التشغيلية'**
  String get preferencesCollabToggle;

  /// No description provided for @preferencesRebookToggle.
  ///
  /// In ar, this message translates to:
  /// **'تذكيرات إعادة الحجز'**
  String get preferencesRebookToggle;

  /// No description provided for @preferencesMarketingToggle.
  ///
  /// In ar, this message translates to:
  /// **'العروض والرسائل التسويقية'**
  String get preferencesMarketingToggle;

  /// No description provided for @preferencesMarketingNotSentNote.
  ///
  /// In ar, this message translates to:
  /// **'لا تُرسل أي رسائل تسويقية في الإصدار الحالي حتى لو تم تفعيل هذا الخيار.'**
  String get preferencesMarketingNotSentNote;

  /// No description provided for @preferencesQuietHoursTitle.
  ///
  /// In ar, this message translates to:
  /// **'ساعات الهدوء (للتنبيهات غير الإلزامية)'**
  String get preferencesQuietHoursTitle;

  /// No description provided for @preferencesQuietHoursEnabled.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل ساعات الهدوء (22:00 – 08:00)'**
  String get preferencesQuietHoursEnabled;

  /// No description provided for @preferencesWeeklyCapLabel.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأسبوعي للرسائل التسويقية (محفوظ للإصدار القادم)'**
  String get preferencesWeeklyCapLabel;

  /// No description provided for @preferencesAnalyticsToggle.
  ///
  /// In ar, this message translates to:
  /// **'السماح بتحليلات الاستخدام المجهّلة'**
  String get preferencesAnalyticsToggle;

  /// No description provided for @preferencesPrivacyDocUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل سياسة الخصوصية المنشورة حالياً. لا يمكن تفعيل موافقة جديدة قبل توفر النص.'**
  String get preferencesPrivacyDocUnavailable;

  /// No description provided for @preferencesSavedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ تفضيلاتكِ بنجاح.'**
  String get preferencesSavedToast;

  /// No description provided for @safetyCenterTitle.
  ///
  /// In ar, this message translates to:
  /// **'مركز السلامة'**
  String get safetyCenterTitle;

  /// No description provided for @safetyRulesTitle.
  ///
  /// In ar, this message translates to:
  /// **'قواعد السلامة والخصوصية'**
  String get safetyRulesTitle;

  /// No description provided for @safetyRulesBody.
  ///
  /// In ar, this message translates to:
  /// **'لا نطلب صور هوية أو بيانات حساسة خارج الضرورة. تُراجع البلاغات بسرية، ولا يُكشف عن هوية المبلِّغة للطرف الآخر.'**
  String get safetyRulesBody;

  /// No description provided for @safetyBadgeLegendTitle.
  ///
  /// In ar, this message translates to:
  /// **'دليل الشارات'**
  String get safetyBadgeLegendTitle;

  /// No description provided for @safetyBlocksLink.
  ///
  /// In ar, this message translates to:
  /// **'الحسابات المحظورة'**
  String get safetyBlocksLink;

  /// No description provided for @safetyReportsLink.
  ///
  /// In ar, this message translates to:
  /// **'بلاغاتي'**
  String get safetyReportsLink;

  /// No description provided for @safetyAppealsLink.
  ///
  /// In ar, this message translates to:
  /// **'القرارات والاعتراضات'**
  String get safetyAppealsLink;

  /// No description provided for @safetyReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ عن محتوى أو سلوك'**
  String get safetyReportTitle;

  /// No description provided for @safetyReportReasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'سبب البلاغ'**
  String get safetyReportReasonLabel;

  /// No description provided for @safetyReportNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل إضافية (اختياري، حتى 500 حرف)'**
  String get safetyReportNoteLabel;

  /// No description provided for @safetyReportSubmitCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال البلاغ'**
  String get safetyReportSubmitCta;

  /// No description provided for @safetyReportSentToast.
  ///
  /// In ar, this message translates to:
  /// **'تم استلام بلاغكِ وسيتم مراجعته من فريق السلامة.'**
  String get safetyReportSentToast;

  /// No description provided for @safetyBlocksTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحسابات المحظورة'**
  String get safetyBlocksTitle;

  /// No description provided for @safetyBlocksEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حسابات محظورة حالياً.'**
  String get safetyBlocksEmpty;

  /// No description provided for @safetyUnblockCta.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الحظر'**
  String get safetyUnblockCta;

  /// No description provided for @safetyBlockConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'حظر الحساب'**
  String get safetyBlockConfirmTitle;

  /// No description provided for @safetyBlockConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'لن يتمكن أي طرف من رؤية محتوى الآخر أو إرسال طلبات جديدة بينكما.'**
  String get safetyBlockConfirmBody;

  /// No description provided for @safetyBlockedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم الحظر بنجاح.'**
  String get safetyBlockedToast;

  /// No description provided for @safetyUnblockedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الحظر.'**
  String get safetyUnblockedToast;

  /// No description provided for @safetyReportsTitle.
  ///
  /// In ar, this message translates to:
  /// **'بلاغاتي'**
  String get safetyReportsTitle;

  /// No description provided for @safetyReportsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لم ترسلي أي بلاغات بعد.'**
  String get safetyReportsEmpty;

  /// No description provided for @safetyAppealsTitle.
  ///
  /// In ar, this message translates to:
  /// **'القرارات والاعتراضات'**
  String get safetyAppealsTitle;

  /// No description provided for @safetyAppealsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد قرارات إشراف على حسابكِ حالياً.'**
  String get safetyAppealsEmpty;

  /// No description provided for @safetyAppealCta.
  ///
  /// In ar, this message translates to:
  /// **'تقديم اعتراض'**
  String get safetyAppealCta;

  /// No description provided for @safetyAppealNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'وضّحي سبب الاعتراض (حتى 500 حرف)'**
  String get safetyAppealNoteLabel;

  /// No description provided for @safetyAppealSentToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال اعتراضكِ للمراجعة.'**
  String get safetyAppealSentToast;

  /// No description provided for @homeVisitSafetyTitle.
  ///
  /// In ar, this message translates to:
  /// **'سلامة الزيارة المنزلية'**
  String get homeVisitSafetyTitle;

  /// No description provided for @homeVisitAddressPendingNote.
  ///
  /// In ar, this message translates to:
  /// **'لا يظهر العنوان التفصيلي قبل تأكيد الحجز. يظهر نطاق المنطقة فقط لحماية الخصوصية.'**
  String get homeVisitAddressPendingNote;

  /// No description provided for @homeVisitShareTrustedCta.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة تفاصيل الزيارة مع شخص موثوق'**
  String get homeVisitShareTrustedCta;

  /// No description provided for @homeVisitShareTemplate.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل زيارة منزلية: {window} — المنطقة: {area}'**
  String homeVisitShareTemplate(String window, String area);

  /// No description provided for @homeVisitWithdrawalGuidance.
  ///
  /// In ar, this message translates to:
  /// **'في حال تعذّر الدخول أو الشعور بعدم الأمان، انسحبي فوراً لمكان عام وبلّغي فريق السلامة. لا يطلب التطبيق تتبع موقعكِ الجغرافي.'**
  String get homeVisitWithdrawalGuidance;

  /// No description provided for @homeVisitReportShortcutCta.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ عن سلامة الزيارة المنزلية'**
  String get homeVisitReportShortcutCta;

  /// No description provided for @homeVisitLegalDocCta.
  ///
  /// In ar, this message translates to:
  /// **'إرشادات سلامة الزيارة المنزلية'**
  String get homeVisitLegalDocCta;

  /// No description provided for @recoveryTitle.
  ///
  /// In ar, this message translates to:
  /// **'استرداد ملكية البراند'**
  String get recoveryTitle;

  /// No description provided for @recoveryIntro.
  ///
  /// In ar, this message translates to:
  /// **'في حال فقدتِ الوصول لرقم هاتفكِ السابق، أرسلي طلباً موثّقاً بالرقم الجديد مع مراجع إثبات نصية (لا يوجد رفع ملفات في هذا الإصدار). يُراجع الطلب من مراجعَين مختلفَين.'**
  String get recoveryIntro;

  /// No description provided for @recoveryBrandSlugLabel.
  ///
  /// In ar, this message translates to:
  /// **'معرّف البراند (slug)'**
  String get recoveryBrandSlugLabel;

  /// No description provided for @recoveryEvidenceBrandOwnership.
  ///
  /// In ar, this message translates to:
  /// **'مرجع إثبات ملكية البراند'**
  String get recoveryEvidenceBrandOwnership;

  /// No description provided for @recoveryEvidencePrevControl.
  ///
  /// In ar, this message translates to:
  /// **'مرجع يثبت التحكم السابق بالبراند'**
  String get recoveryEvidencePrevControl;

  /// No description provided for @recoveryEvidenceAdditional.
  ///
  /// In ar, this message translates to:
  /// **'مرجع إضافي (اختياري)'**
  String get recoveryEvidenceAdditional;

  /// No description provided for @recoverySubmitCta.
  ///
  /// In ar, this message translates to:
  /// **'إرسال طلب الاسترداد'**
  String get recoverySubmitCta;

  /// No description provided for @recoverySubmittedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلب استرداد الملكية بنجاح.'**
  String get recoverySubmittedToast;

  /// No description provided for @recoveryValidationError.
  ///
  /// In ar, this message translates to:
  /// **'تأكدي من صحة slug وكتابة مرجعَين على الأقل (3 أحرف لكل مرجع).'**
  String get recoveryValidationError;

  /// No description provided for @recoveryRequestsHeading.
  ///
  /// In ar, this message translates to:
  /// **'طلباتي السابقة'**
  String get recoveryRequestsHeading;

  /// No description provided for @recoveryNoRequests.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات استرداد سابقة.'**
  String get recoveryNoRequests;

  /// No description provided for @clientBookingDepositHoldExpiredNotice.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة تحويل العربون لهذا الحجز. لا ترسلي أي تحويل جديد، ويمكنكِ إعادة الحجز أو متابعة حالة الطلب.'**
  String get clientBookingDepositHoldExpiredNotice;

  /// No description provided for @clientBookingReschedulePickDate.
  ///
  /// In ar, this message translates to:
  /// **'اختاري يوماً'**
  String get clientBookingReschedulePickDate;

  /// No description provided for @clientBookingRescheduleNoSlots.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مواعيد متاحة في هذا اليوم. اختاري يوماً آخر.'**
  String get clientBookingRescheduleNoSlots;

  /// No description provided for @bookingAdminLateDepositHoldExpiredNotice.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة الاحتفاظ بالموعد قبل تسجيل الاستلام؛ لم يُؤكَّد الحجز وتم تحديث حالته. يرجى إبلاغ العميلة بخيار إعادة الحجز أو بدء الاسترداد حسب السياسة.'**
  String get bookingAdminLateDepositHoldExpiredNotice;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
