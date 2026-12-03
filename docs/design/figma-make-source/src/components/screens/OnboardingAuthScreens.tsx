import React, { useState } from "react";
import {
  AlertTriangle,
  Bell,
  BookOpen,
  Building2,
  Camera,
  Check,
  CheckCircle2,
  ChevronLeft,
  EyeOff,
  FileCheck,
  Flag,
  HelpCircle,
  KeyRound,
  Layers,
  Loader2,
  Lock,
  LogOut,
  Palette,
  RefreshCw,
  Shield,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
  SwitchCamera,
  Upload,
} from "lucide-react";
import { PHOTOS } from "../../data/mockData";
import { usePrototype } from "../../store/PrototypeContext";
import {
  AccountStandingState,
  AuthorizedRole,
  GuidedFlowId,
  UserRole,
} from "../../types/prototype";
import {
  AgreementStatusBadge,
  AppBar,
  BookingStatusBadge,
  BottomSheet,
  Button,
  ContractEligibilityBadge,
  DepositStatusBadge,
  FilterChip,
  getRoleLabelAr,
  Ornament,
  RestrictedAccessView,
  SegmentedTabs,
  Sparkle,
  SubscriptionStateBadge,
  TrustBadge,
  Wordmark,
} from "../ui/DesignSystem";

// 1. Splash + Editorial Welcome + Role Selection + OTP + Minimal Setup + Notif Education
export const OnboardingFlowScreens: React.FC = () => {
  const {
    onboardingStage,
    setOnboardingStage,
    pendingAuthTargetRole,
    setPendingAuthTargetRole,
    userPhone,
    setUserPhone,
    clientDisplayName,
    setClientDisplayName,
    pendingBookingDraft,
    brands,
    completeOtpAndContinue,
    switchRole,
    createModelProfileQuick,
    showToast,
  } = usePrototype();

  const [otpStep, setOtpStep] = useState<"phone" | "code">("phone");
  const [otpDigits, setOtpDigits] = useState("4829");

  // Minimal profile fields
  const [brandSetupName, setBrandSetupName] = useState("أتيليه نور الشافعي");
  const [brandSetupDistrict, setBrandSetupDistrict] = useState("الزمالك، القاهرة");
  const [modelName, setModelName] = useState("مريم الكيلاني");
  const [modelDob, setModelDob] = useState("2001-05-14");
  const [modelEmail, setModelEmail] = useState("");
  const [modelAgeConfirmed, setModelAgeConfirmed] = useState(true);
  const [modelHijabPref, setModelHijabPref] = useState<"محجبة" | "غير محجبة" | "تقبل الإطلالتين">(
    "تقبل الإطلالتين",
  );

  if (onboardingStage === "splash") {
    return (
      <div className="min-h-full bg-[#221A20] text-[#F7F3EF] flex flex-col justify-between p-7 relative overflow-hidden grain">
        <div className="absolute inset-0 light-bloom pointer-events-none" />

        <div className="relative pt-4 flex items-center justify-between text-[11px] text-[#DFD2CB]/70 animate-rise">
          <span>القاهرة • الإسكندرية</span>
          <span className="font-wordmark italic tracking-[0.15em]">Édition 2026</span>
        </div>

        {/* Vanity-mirror arch window — the app's signature motif */}
        <div className="relative mx-auto mt-6 animate-rise delay-1">
          <div className="absolute -inset-3 arch border border-[#AA8065]/40" />
          <div className="absolute -inset-6 arch border border-[#AA8065]/15" />
          <div className="relative w-[210px] h-[290px] arch overflow-hidden shadow-[0_30px_60px_rgba(0,0,0,0.45)]">
            <img
              src={PHOTOS.bridalSoftEyes}
              alt="إطلالة عروس ناعمة"
              className="w-full h-full object-cover animate-ken-burns"
            />
            <div className="absolute inset-0 bg-gradient-to-t from-[#221A20]/70 via-transparent to-transparent" />
          </div>
          <span className="absolute -top-2 left-4">
            <Sparkle className="w-4 h-4" animated />
          </span>
          <span className="absolute bottom-10 -right-4">
            <Sparkle className="w-3 h-3" animated />
          </span>
        </div>

        <div className="relative space-y-4 text-center flex flex-col items-center animate-rise delay-2">
          <Wordmark size="lg" foil />
          <h1 className="font-editorial text-[30px] leading-[1.25] font-bold">
            حيث يلتقي جمالكِ
            <br />
            <span className="text-foil">بلمسة المحترفين</span>
          </h1>
          <Ornament className="w-40" />
          <p className="text-[12.5px] text-[#DFD2CB]/85 max-w-[270px] leading-relaxed">
            إطلالات حقيقية، مواعيد بلا ارتباك، وتعاونات فنية موثّقة — في تطبيق واحد.
          </p>
        </div>

        <div className="relative animate-rise delay-3">
          <Button variant="secondary" fullWidth onClick={() => setOnboardingStage("welcome")}>
            ابدئي الرحلة
          </Button>
        </div>
      </div>
    );
  }

  if (onboardingStage === "welcome") {
    return (
      <div className="min-h-full bg-[#F7F3EF] flex flex-col justify-between grain">
        <div className="relative h-[440px] w-full overflow-hidden rounded-b-[40px]">
          <img
            src={PHOTOS.heroEditorial}
            alt="إطلالة تجميل تحريرية"
            className="w-full h-full object-cover object-top animate-ken-burns"
          />
          <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028] via-[#2B2028]/40 to-black/20" />
          <div className="absolute top-4 right-4 left-4 flex items-center justify-between animate-rise">
            <Wordmark size="sm" foil />
            <button
              type="button"
              onClick={() => setOnboardingStage("splash")}
              className="px-3 py-1 rounded-full bg-white/15 backdrop-blur-md text-[11px] text-[#F7F3EF]"
            >
              شاشة البداية
            </button>
          </div>

          {/* Floating arch collage */}
          <div className="absolute top-16 left-4 flex flex-col gap-2 animate-rise delay-2">
            {[PHOTOS.bridalRoyal, PHOTOS.eveningBlackDress, PHOTOS.mirrorHairBrush].map(
              (src, i) => (
                <div
                  key={src}
                  className="w-[54px] h-[70px] arch-sm overflow-hidden border-2 border-[#F7F3EF]/80 shadow-lg"
                  style={{ transform: `translateX(${i % 2 === 0 ? 0 : 10}px)` }}
                >
                  <img src={src} alt="" className="w-full h-full object-cover" />
                </div>
              ),
            )}
          </div>

          <div className="absolute bottom-7 right-5 left-5 text-[#F7F3EF] space-y-2.5 animate-rise delay-1">
            <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-white/15 backdrop-blur-md text-[11px] font-medium border border-white/20">
              <Sparkle className="w-2.5 h-2.5" />
              عرائس • سهرات • تصوير • تعاونات
            </span>
            <h1 className="font-editorial text-[34px] leading-[1.2] font-bold">
              جمالكِ يبدأ من هنا،
              <br />
              <span className="text-foil">وإبداعكِ يُرى باحتراف</span>
            </h1>
            <p className="text-[13px] text-[#DFD2CB] leading-relaxed">
              اكتشفي إطلالات حقيقية لأمهر الخبيرات والمراكز، أو أديري أعمالكِ وجلسات التصوير في تجربة
              واحدة راقية.
            </p>
          </div>
        </div>

        <div className="relative p-5 space-y-3 animate-rise delay-3">
          <Button fullWidth onClick={() => setOnboardingStage("role_select")}>
            اختاري نوع التجربة أو سجّلي الدخول
          </Button>
          <Button
            variant="outline"
            fullWidth
            onClick={() => {
              switchRole("guest");
              showToast("تتصفحين الآن كزائرة بدون حساب — التسجيل يُطلب عند الحجز فقط", "plum");
            }}
          >
            استكشفي الخدمات كضيفة بدون تسجيل
          </Button>
          <Ornament className="pt-1 px-10" />
          <p className="text-[11px] text-center text-[#6E6268]">
            حساب واحد لكل أدواركِ، مع خصوصية وصلاحيات منفصلة تماماً.
          </p>
        </div>
      </div>
    );
  }

  if (onboardingStage === "role_select") {
    const roles: {
      role: AuthorizedRole;
      title: string;
      subtitle: string;
      badge: string;
      icon: React.ReactNode;
    }[] = [
      {
        role: "client",
        title: "عميلة — حجز خدمات التجميل",
        subtitle: "استعراض المعارض، مقارنة الأسعار حسب الفرع، وحجز المواعيد بوضوح.",
        badge: "تصفح حر متاح",
        icon: <Sparkles className="w-5 h-5" strokeWidth={1.6} />,
      },
      {
        role: "makeup_artist",
        title: "خبيرة مكياج — Makeup Artist",
        subtitle: "ملف براند احترافي، إدارة خدمات ومواعيد وعربون، وتعاونات مع الموديلز.",
        badge: "أعمال مستقلة",
        icon: <Palette className="w-5 h-5" strokeWidth={1.6} />,
      },
      {
        role: "beauty_center",
        title: "بيوتي سنتر — Beauty Center",
        subtitle: "إدارة عدة فروع، أسعار وسعات مستقلة لكل فرع، وصلاحيات دقيقة للفريق.",
        badge: "متعدد الفروع",
        icon: <Building2 className="w-5 h-5" strokeWidth={1.6} />,
      },
      {
        role: "model",
        title: "موديل — Model Portfolio & Casting",
        subtitle: "بورتريه احترافي، فرص Casting مدفوعة أو TFP، واتفاقات حقوق محتوى مستقلة.",
        badge: "للبالغين ١٨+ فقط",
        icon: <Camera className="w-5 h-5" strokeWidth={1.6} />,
      },
    ];

    return (
      <div className="min-h-full bg-[#F7F3EF] flex flex-col">
        <AppBar
          title="اختيار التجربة"
          subtitle="أربع تجارب متخصصة داخل تطبيق واحد"
          onBack={() => setOnboardingStage("welcome")}
        />
        <div className="p-4 space-y-3 flex-1">
          <p className="text-[13px] text-[#6E6268] leading-relaxed">
            اختاري مسار التسجيل الجديد بالهاتف ورمز التحقق، أو انتقلي مباشرة للتجربة التفاعلية
            الجاهزة ببيانات مصرية واقعية:
          </p>

          {roles.map((item) => (
            <div
              key={item.role}
              className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3 transition hover:border-[#AA8065]"
            >
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <div className="w-11 h-11 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] flex items-center justify-center text-[#2B2028] shrink-0">
                    {item.icon}
                  </div>
                  <div className="space-y-1">
                    <div className="flex items-center gap-2 flex-wrap">
                      <h3 className="text-[14.5px] font-semibold text-[#262124]">{item.title}</h3>
                      <span className="px-2 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[10.5px] font-medium">
                        {item.badge}
                      </span>
                    </div>
                    <p className="text-[12px] text-[#6E6268] leading-relaxed">{item.subtitle}</p>
                  </div>
                </div>
              </div>
              <div className="flex items-center gap-2 pt-1">
                <Button size="sm" className="flex-1" onClick={() => switchRole(item.role)}>
                  دخول التجربة الجاهزة
                </Button>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => {
                    setPendingAuthTargetRole(item.role);
                    setOtpStep("phone");
                    setOnboardingStage("phone_otp");
                  }}
                >
                  تسجيل جديد (OTP)
                </Button>
              </div>
            </div>
          ))}
        </div>
      </div>
    );
  }

  if (onboardingStage === "phone_otp") {
    const pendingBrand = pendingBookingDraft
      ? brands.find((b) => b.id === pendingBookingDraft.brandId)
      : null;

    return (
      <div className="min-h-full bg-[#F7F3EF] flex flex-col">
        <AppBar
          title="التسجيل وتوثيق رقم الهاتف"
          subtitle={`المسار المختار: ${getRoleLabelAr(pendingAuthTargetRole)}`}
          onBack={() => {
            if (pendingBookingDraft) {
              setOnboardingStage("app");
            } else {
              setOnboardingStage("role_select");
            }
          }}
        />
        <div className="p-5 space-y-5 flex-1">
          {pendingBookingDraft && pendingBrand && (
            <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 space-y-1">
              <p className="text-[12px] font-semibold text-[#2B2028]">محفوظ في سياق حجزكِ الحالي</p>
              <p className="text-[12px] text-[#6E6268] leading-relaxed">
                فور إدخال رمز التحقق، سنعيدكِ تلقائياً لتأكيد موعدك لدى «{pendingBrand.name}» يوم{" "}
                {pendingBookingDraft.dateLabel} مع إعادة فحص التوافر والسعر.
              </p>
            </div>
          )}

          {otpStep === "phone" ? (
            <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
              <div className="space-y-1">
                <h2 className="text-[17px] font-semibold text-[#262124]">
                  أدخلي رقم الموبايل المصري
                </h2>
                <p className="text-[12.5px] text-[#6E6268]">
                  نرسل رمز تحقق لمرة واحدة عبر SMS لتأمين حسابك دون الحاجة لكلمات مرور معقدة.
                </p>
              </div>

              <div className="space-y-1.5">
                <label className="text-[12px] font-medium text-[#262124]">رقم الهاتف</label>
                <div className="flex items-center gap-2" dir="ltr">
                  <span className="min-h-[48px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] flex items-center text-[13.5px] font-medium text-[#262124] tabular-nums">
                    +20
                  </span>
                  <input
                    type="tel"
                    value={userPhone}
                    onChange={(e) => setUserPhone(e.target.value)}
                    placeholder="102 345 6789"
                    className="flex-1 min-h-[48px] px-4 rounded-xl bg-[#F7F3EF]/50 border border-[#DFD2CB] text-[15px] text-[#262124] tabular-nums focus:outline-none focus:border-[#2B2028]"
                  />
                </div>
              </div>

              <Button fullWidth onClick={() => setOtpStep("code")}>
                إرسال رمز التحقق (OTP)
              </Button>
            </div>
          ) : (
            <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
              <div className="space-y-1">
                <h2 className="text-[17px] font-semibold text-[#262124]">
                  أدخلي رمز التحقق المكون من ٤ أرقام
                </h2>
                <p className="text-[12.5px] text-[#6E6268]">
                  تم الإرسال إلى الرقم{" "}
                  <span dir="ltr" className="font-medium text-[#262124] tabular-nums">
                    +20 {userPhone}
                  </span>
                </p>
              </div>

              <div className="flex items-center justify-center gap-3 py-2" dir="ltr">
                {[0, 1, 2, 3].map((idx) => (
                  <input
                    key={idx}
                    type="text"
                    maxLength={1}
                    value={otpDigits[idx] || ""}
                    onChange={(e) => {
                      const val = e.target.value.replace(/\D/g, "");
                      const arr = otpDigits.split("");
                      arr[idx] = val;
                      setOtpDigits(arr.join(""));
                    }}
                    className="w-14 h-14 rounded-2xl bg-[#F7F3EF] border border-[#2B2028] text-center text-[20px] font-semibold text-[#2B2028] tabular-nums focus:outline-none"
                  />
                ))}
              </div>

              <Button fullWidth onClick={completeOtpAndContinue}>
                تأكيد الرمز والمتابعة
              </Button>
              <button
                type="button"
                onClick={() => setOtpStep("phone")}
                className="w-full text-center text-[12px] text-[#AA8065] py-1"
              >
                تعديل رقم الهاتف أو إعادة الإرسال خلال ٠٠:٤٥
              </button>
            </div>
          )}
        </div>
      </div>
    );
  }

  if (onboardingStage === "profile_setup") {
    return (
      <div className="min-h-full bg-[#F7F3EF] flex flex-col">
        <AppBar
          title={`إعداد ملف ${getRoleLabelAr(pendingAuthTargetRole)}`}
          subtitle="بيانات أساسية مختصرة للبدء فوراً"
          onBack={() => setOnboardingStage("phone_otp")}
        />
        <div className="p-5 space-y-4 flex-1 overflow-y-auto">
          {pendingAuthTargetRole === "client" && (
            <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
              <h3 className="text-[16px] font-semibold text-[#262124]">أهلاً بكِ في BEAUTY STUDIO</h3>
              <p className="text-[12.5px] text-[#6E6268]">
                نكتفي باسمك الآن لتسهيل الحجز، ويمكنك إضافة تفضيلاتك لاحقاً في أي وقت.
              </p>
              <div className="space-y-1.5">
                <label className="text-[12px] font-medium text-[#262124]">الاسم الكامل</label>
                <input
                  type="text"
                  value={clientDisplayName}
                  onChange={(e) => setClientDisplayName(e.target.value)}
                  className="w-full min-h-[48px] px-4 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[14px]"
                />
              </div>
              <Button fullWidth onClick={() => setOnboardingStage("notif_permission")}>
                حفظ ومتابعة
              </Button>
            </div>
          )}

          {(pendingAuthTargetRole === "makeup_artist" ||
            pendingAuthTargetRole === "beauty_center") && (
            <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
              <div className="space-y-1">
                <h3 className="text-[16px] font-semibold text-[#262124]">
                  هوية البراند ومقر النشاط الأساسي
                </h3>
                <p className="text-[12px] text-[#6E6268] leading-relaxed">
                  يمكنكِ نشر خدماتك للعميلات فور إضافة خدمة واحدة نشطة. صلاحية دخول دليل الموديلز تُفعّل
                  بشكل مستقل بعد مراجعة اكتمال النشاط للأمان.
                </p>
              </div>

              <div className="flex items-center gap-3 p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB]">
                <img
                  src={PHOTOS.closeupGlow}
                  alt="شعار البراند"
                  className="w-14 h-14 rounded-2xl object-cover"
                />
                <div className="flex-1">
                  <p className="text-[13px] font-medium text-[#262124]">غلاف وشعار البراند</p>
                  <p className="text-[11px] text-[#6E6268]">صورة عالية الدقة تعكس هويتك الفنية</p>
                </div>
                <span className="px-2.5 py-1.5 rounded-lg bg-white border border-[#DFD2CB] text-[11px] flex items-center gap-1">
                  <Upload className="w-3.5 h-3.5" /> تغيير
                </span>
              </div>

              <div className="space-y-1.5">
                <label className="text-[12px] font-medium text-[#262124]">اسم البراند</label>
                <input
                  type="text"
                  value={brandSetupName}
                  onChange={(e) => setBrandSetupName(e.target.value)}
                  className="w-full min-h-[46px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13.5px]"
                />
              </div>

              <div className="space-y-1.5">
                <label className="text-[12px] font-medium text-[#262124]">
                  الحي والمدينة (المقر الرئيسي)
                </label>
                <input
                  type="text"
                  value={brandSetupDistrict}
                  onChange={(e) => setBrandSetupDistrict(e.target.value)}
                  className="w-full min-h-[46px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13.5px]"
                />
              </div>

              <Button fullWidth onClick={() => setOnboardingStage("notif_permission")}>
                إنشاء ملف البراند والمتابعة
              </Button>
            </div>
          )}

          {pendingAuthTargetRole === "model" && (
            <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
              <div className="space-y-1">
                <h3 className="text-[16px] font-semibold text-[#262124]">
                  ملف الموديل المهني المبسط
                </h3>
                <p className="text-[12px] text-[#6E6268] leading-relaxed">
                  لا نطلب رفع بطاقة هوية حكومية أثناء التسجيل، كما لا يُفرض فحص الكاميرا الحي الآن بل
                  عند تأكيد أول اتفاق تعاون فقط.
                </p>
              </div>

              <div className="flex items-center gap-3 p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB]">
                <img
                  src={PHOTOS.warmEditorialModel1}
                  alt="الصورة المرجعية"
                  className="w-14 h-14 rounded-2xl object-cover"
                />
                <div className="flex-1">
                  <p className="text-[13px] font-medium text-[#262124]">
                    الصورة الشخصية المرجعية (واحدة كافية للبدء)
                  </p>
                  <p className="text-[11px] text-[#6E6268]">
                    تُستخدم لبروفايلك المهني ولمطابقة الصورة الحية لاحقاً
                  </p>
                </div>
              </div>

              <div className="space-y-1.5">
                <label className="text-[12px] font-medium text-[#262124]">الاسم المهني</label>
                <input
                  type="text"
                  value={modelName}
                  onChange={(e) => setModelName(e.target.value)}
                  className="w-full min-h-[46px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13.5px]"
                />
              </div>

              <div className="grid grid-cols-2 gap-2.5">
                <div className="space-y-1">
                  <label className="text-[12px] font-medium text-[#262124]">
                    تاريخ الميلاد (١٨+)
                  </label>
                  <input
                    type="date"
                    value={modelDob}
                    onChange={(e) => setModelDob(e.target.value)}
                    className="w-full min-h-[46px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px] tabular-nums"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-[12px] font-medium text-[#262124]">تفضيل الإطلالة</label>
                  <select
                    value={modelHijabPref}
                    onChange={(e) => setModelHijabPref(e.target.value as typeof modelHijabPref)}
                    className="w-full min-h-[46px] px-2.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                  >
                    <option value="تقبل الإطلالتين">تقبل الإطلالتين</option>
                    <option value="محجبة">محجبة</option>
                    <option value="غير محجبة">غير محجبة</option>
                  </select>
                </div>
              </div>

              <div className="space-y-1">
                <label className="text-[12px] font-medium text-[#262124]">
                  البريد الإلكتروني (اختياري)
                </label>
                <input
                  type="email"
                  value={modelEmail}
                  onChange={(e) => setModelEmail(e.target.value)}
                  placeholder="mariam@example.com"
                  dir="ltr"
                  className="w-full min-h-[46px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
                />
              </div>

              <label className="flex items-start gap-2.5 p-3 rounded-xl bg-[#F4ECE5] border border-[#AA8065]/30 cursor-pointer">
                <input
                  type="checkbox"
                  checked={modelAgeConfirmed}
                  onChange={(e) => setModelAgeConfirmed(e.target.checked)}
                  className="mt-1 accent-[#2B2028]"
                />
                <span className="text-[12px] text-[#262124] leading-relaxed">
                  أُقرّ بأن عمري ١٨ عاماً أو أكثر وأوافق على شروط التعاونات المهنية داخل المواقع
                  المعتمدة فقط.
                </span>
              </label>

              <Button
                fullWidth
                disabled={!modelAgeConfirmed}
                onClick={() => {
                  createModelProfileQuick({
                    name: modelName,
                    city: "القاهرة",
                    district: "الزمالك",
                    hijabStyling: modelHijabPref,
                  });
                  setOnboardingStage("notif_permission");
                }}
              >
                حفظ ملف الموديل واستعراض الفرص
              </Button>
            </div>
          )}
        </div>
      </div>
    );
  }

  // Notification Permission Education Screen
  return (
    <div className="min-h-full bg-[#F7F3EF] flex flex-col justify-between p-6">
      <div className="pt-8 space-y-5 text-center">
        <div className="w-16 h-16 rounded-3xl bg-[#2B2028] text-[#F7F3EF] mx-auto flex items-center justify-center shadow-lg">
          <Bell className="w-7 h-7" strokeWidth={1.6} />
        </div>
        <div className="space-y-2">
          <h2 className="font-editorial text-[26px] font-bold text-[#262124]">
            ابقي على اطلاع بمواعيدكِ واتفاقاتكِ
          </h2>
          <p className="text-[13.5px] text-[#6E6268] leading-relaxed">
            نستخدم الإشعارات للتنبيهات المهمة فقط دون أي رسائل ترويجية مزعجة:
          </p>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-3">
          <div className="flex items-center gap-3 text-[13px] text-[#262124]">
            <CheckCircle2 className="w-4 h-4 text-[#2C6650] shrink-0" />
            <span>موافقة البراند على الحجز وتأكيد استلام العربون</span>
          </div>
          <div className="flex items-center gap-3 text-[13px] text-[#262124]">
            <CheckCircle2 className="w-4 h-4 text-[#2C6650] shrink-0" />
            <span>تذكيرات المواعيد وعروض اتفاقات الـ Casting</span>
          </div>
          <div className="flex items-center gap-3 text-[13px] text-[#262124]">
            <CheckCircle2 className="w-4 h-4 text-[#2C6650] shrink-0" />
            <span>تسليم روابط صور الجلسات واستحقاق التقييم</span>
          </div>
        </div>
      </div>

      <div className="space-y-2.5">
        <Button
          fullWidth
          onClick={() => {
            switchRole(pendingAuthTargetRole);
            showToast("تم تفعيل الإشعارات الذكية بنجاح", "success");
          }}
        >
          تفعيل الإشعارات وبدء الاستخدام
        </Button>
        <Button variant="ghost" fullWidth onClick={() => switchRole(pendingAuthTargetRole)}>
          ليس الآن، سأعتمد على صندوق الإشعارات الداخلي
        </Button>
      </div>
    </div>
  );
};

// Shared Account, Settings, Recovery, Safety, and Role Switching Screen
export const SharedAccountScreen: React.FC = () => {
  const {
    activeRole,
    userPhone,
    clientDisplayName,
    setRoleSwitcherOpen,
    pushScreen,
    setOnboardingStage,
    setTrustExplainBadge,
    openLiveSelfie,
    models,
    activeModelId,
    setDesignSystemOpen,
    setArchitectureInventoryOpen,
    simulateUntrustedBusiness,
    setSimulateUntrustedBusiness,
    showToast,
  } = usePrototype();

  const activeModel = models.find((m) => m.id === activeModelId);

  return (
    <div className="pb-24">
      <AppBar
        title="حسابي والإعدادات"
        subtitle="هوية موحدة مع عزل صارم لصلاحيات كل دور"
        roleBadge={activeRole}
        onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
      />

      <div className="p-4 space-y-4">
        {/* Identity Card */}
        <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
          <div className="flex items-center justify-between gap-3">
            <div className="flex items-center gap-3">
              <div className="w-13 h-13 rounded-2xl bg-[#2B2028] text-[#F7F3EF] flex items-center justify-center font-semibold text-[18px]">
                {activeRole === "model" ? activeModel?.name[0] : clientDisplayName[0]}
              </div>
              <div>
                <h2 className="text-[16px] font-semibold text-[#262124]">
                  {activeRole === "guest"
                    ? "تصفح كزائرة (بدون حساب)"
                    : activeRole === "model"
                      ? activeModel?.name
                      : activeRole === "makeup_artist"
                        ? "نور الشافعي (مالكة براند)"
                        : activeRole === "beauty_center"
                          ? "ميزون ليالي (إدارة الفروع)"
                          : clientDisplayName}
                </h2>
                <p className="text-[12px] text-[#6E6268] tabular-nums" dir="ltr">
                  {activeRole === "guest" ? "غير مسجلة بعد" : `+20 ${userPhone}`}
                </p>
              </div>
            </div>
            <span className="px-3 py-1 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[11.5px] font-medium">
              {getRoleLabelAr(activeRole)}
            </span>
          </div>

          {activeRole !== "guest" && (
            <div className="flex flex-wrap gap-2 pt-1 border-t border-[#DFD2CB]/60">
              <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
              {activeRole === "model" &&
                (activeModel?.photoVerified ? (
                  <TrustBadge kind="photo" onClick={() => setTrustExplainBadge("photo")} />
                ) : (
                  <TrustBadge kind="photo_pending" onClick={() => openLiveSelfie()} />
                ))}
              {(activeRole === "makeup_artist" || activeRole === "beauty_center") &&
                !simulateUntrustedBusiness && (
                  <TrustBadge
                    kind="pro_access"
                    onClick={() => setTrustExplainBadge("pro_access")}
                  />
                )}
            </div>
          )}

          {activeRole === "guest" ? (
            <Button fullWidth onClick={() => setOnboardingStage("phone_otp")}>
              تسجيل الدخول برقم الهاتف
            </Button>
          ) : (
            <Button
              variant="outline"
              fullWidth
              icon={<SwitchCamera className="w-4 h-4" />}
              onClick={() => setRoleSwitcherOpen(true)}
            >
              تبديل التجربة (حساب متعدد الأدوار)
            </Button>
          )}
        </div>

        {/* Optional Early Live Selfie for Model */}
        {activeRole === "model" && !activeModel?.photoVerified && (
          <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 flex items-center justify-between gap-3">
            <div className="space-y-0.5">
              <p className="text-[13px] font-semibold text-[#2B2028]">
                مطابقة الصورة الحية المبكرة (اختيارية الآن)
              </p>
              <p className="text-[11.5px] text-[#6E6268]">
                تُطلب إلزامياً فقط قبل تأكيد أول اتفاق، ويمكنك إتمامها مسبقاً لتسريع القبول.
              </p>
            </div>
            <Button size="sm" variant="secondary" onClick={() => openLiveSelfie()}>
              ابدئي الآن
            </Button>
          </div>
        )}

        {/* Navigation Rows */}
        <div className="rounded-2xl bg-white border border-[#DFD2CB] divide-y divide-[#DFD2CB]/60 overflow-hidden">
          <button
            type="button"
            onClick={() => pushScreen({ name: "notifications_inbox" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60 transition"
          >
            <div className="flex items-center gap-3">
              <Bell className="w-4 h-4 text-[#2B2028]" />
              <div className="text-right">
                <p className="text-[13.5px] font-medium text-[#262124]">
                  صندوق الإشعارات والتنبيهات
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  تحديثات الحجوزات، العربون، والـ Casting
                </p>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "account_recovery" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60 transition"
          >
            <div className="flex items-center gap-3">
              <KeyRound className="w-4 h-4 text-[#2B2028]" />
              <div className="text-right">
                <p className="text-[13.5px] font-medium text-[#262124]">
                  تحديث رقم الهاتف واسترداد الحساب
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  حماية ملكية البراند وتغيير الرقم بأمان
                </p>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "safety_center" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60 transition"
          >
            <div className="flex items-center gap-3">
              <Shield className="w-4 h-4 text-[#2C6650]" />
              <div className="text-right">
                <p className="text-[13.5px] font-medium text-[#262124]">
                  مركز الثقة والسلامة ومتابعة البلاغات
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  ضوابط مواقع التصوير، حالة الحساب، والالتماسات
                </p>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "privacy_consents" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60 transition"
          >
            <div className="flex items-center gap-3">
              <Lock className="w-4 h-4 text-[#2B2028]" />
              <div className="text-right">
                <p className="text-[13.5px] font-medium text-[#262124]">
                  إعدادات الخصوصية والموافقات
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  ضوابط مشاركة الأرقام وحماية البيانات الشخصية
                </p>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "help_support" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60 transition"
          >
            <div className="flex items-center gap-3">
              <HelpCircle className="w-4 h-4 text-[#AA8065]" />
              <div className="text-right">
                <p className="text-[13.5px] font-medium text-[#262124]">المساعدة والدعم</p>
                <p className="text-[11.5px] text-[#6E6268]">
                  إرشادات العربون اليدوي، التعاونات، والتواصل مع الدعم
                </p>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => setDesignSystemOpen(true)}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60 transition"
          >
            <div className="flex items-center gap-3">
              <Layers className="w-4 h-4 text-[#AA8065]" />
              <div className="text-right">
                <p className="text-[13.5px] font-medium text-[#262124]">
                  نظام التصميم والمكونات (Design System)
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  استعراض الألوان، الخطوط، البطاقات، وحالات الواجهة
                </p>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => setArchitectureInventoryOpen(true)}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60 transition"
          >
            <div className="flex items-center gap-3">
              <BookOpen className="w-4 h-4 text-[#2B2028]" />
              <div className="text-right">
                <p className="text-[13.5px] font-medium text-[#262124]">
                  فهرس الشاشات وسجل قرارات التصميم (v1.3)
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  الأقسام الـ ١١ المنظمة وسجل التحديثات البحثية
                </p>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
        </div>

        {/* Interactive Security & Permission Gate Demos (Flow 7) */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <p className="text-[12px] font-semibold text-[#AA8065]">
            اختبار ضوابط العزل الأمني والصلاحيات (PRD AT-11 & AT-12)
          </p>

          {(activeRole === "client" || activeRole === "guest") && (
            <Button
              variant="outline"
              size="sm"
              fullWidth
              icon={<Lock className="w-4 h-4" />}
              onClick={() => pushScreen({ name: "restricted_access", reason: "client_to_model" })}
            >
              محاكاة فتح رابط ملف موديل خاص من حساب عميلة
            </Button>
          )}

          {(activeRole === "makeup_artist" || activeRole === "beauty_center") && (
            <div className="flex items-center justify-between gap-3">
              <div>
                <p className="text-[12.5px] font-medium text-[#262124]">
                  محاكاة «براند جديد غير مستوفٍ لبوابة الثقة»
                </p>
                <p className="text-[11px] text-[#6E6268]">
                  يختبر منع الوصول لدليل الموديلز بحساب OTP فقط
                </p>
              </div>
              <button
                type="button"
                onClick={() => {
                  const next = !simulateUntrustedBusiness;
                  setSimulateUntrustedBusiness(next);
                  showToast(
                    next
                      ? "تم تفعيل وضع براند جديد مقيد — جرّبي فتح دليل الموديلز"
                      : "تمت استعادة صلاحية التعاون المهني للبراند",
                    next ? "warning" : "success",
                  );
                }}
                className={`px-3 py-1.5 rounded-full text-[11.5px] font-medium transition ${
                  simulateUntrustedBusiness
                    ? "bg-[#FAF1E4] text-[#94601E] border border-[#94601E]/30"
                    : "bg-[#E9F3EE] text-[#2C6650]"
                }`}
              >
                {simulateUntrustedBusiness ? "مقيّد حالياً" : "موثوق ومفعّل"}
              </button>
            </div>
          )}

          <Button
            variant="ghost"
            size="sm"
            fullWidth
            icon={<LogOut className="w-4 h-4" />}
            onClick={() => setOnboardingStage("welcome")}
          >
            العودة لشاشة الترحيب الرئيسية
          </Button>
        </div>
      </div>
    </div>
  );
};

// Notifications Inbox Screen
export const NotificationsInboxScreen: React.FC = () => {
  const { notifications, activeRole, popScreen, pushScreen, markAllNotificationsRead } =
    usePrototype();

  const roleToFilter = activeRole === "guest" ? "client" : activeRole;
  const items = notifications.filter((n) => n.targetRole === roleToFilter);

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-16">
      <AppBar
        title="الإشعارات"
        subtitle={`تنبيهات تجربة ${getRoleLabelAr(activeRole)}`}
        onBack={popScreen}
        trailing={
          <button
            type="button"
            onClick={markAllNotificationsRead}
            className="text-[11.5px] font-medium text-[#AA8065] px-2 py-1"
          >
            تحديد الكل كمقروء
          </button>
        }
      />
      <div className="p-4 space-y-2.5">
        {items.map((n) => (
          <button
            key={n.id}
            type="button"
            onClick={() => {
              if (n.targetBookingId) {
                pushScreen({ name: "booking_detail", bookingId: n.targetBookingId });
              } else if (n.targetAgreementId) {
                pushScreen({ name: "collab_agreement_detail", agreementId: n.targetAgreementId });
              } else if (n.targetCastingId) {
                pushScreen({ name: "model_casting_detail", castingId: n.targetCastingId });
              }
            }}
            className={`w-full text-right p-4 rounded-2xl border transition flex items-start gap-3 ${
              n.read ? "bg-white border-[#DFD2CB]/70" : "bg-white border-[#AA8065] shadow-xs"
            }`}
          >
            <span
              className={`mt-1.5 w-2 h-2 rounded-full shrink-0 ${
                n.read ? "bg-[#DFD2CB]" : "bg-[#B88489]"
              }`}
            />
            <div className="flex-1 space-y-1">
              <div className="flex items-center justify-between gap-2">
                <p className="text-[13.5px] font-semibold text-[#262124]">{n.title}</p>
                <span className="text-[10.5px] text-[#6E6268] shrink-0">{n.timeLabel}</span>
              </div>
              <p className="text-[12.5px] text-[#6E6268] leading-relaxed">{n.body}</p>
            </div>
          </button>
        ))}
      </div>
    </div>
  );
};

// Safety & Trust Information Screen + Account Recovery + Restricted Access Screen
export const SafetyCenterScreen: React.FC = () => {
  const { popScreen, pushScreen, safetyReports, setTrustExplainBadge, setReportSheetTarget } =
    usePrototype();
  return (
    <div className="min-h-full bg-[#F7F3EF] pb-16">
      <AppBar
        title="مركز الثقة والسلامة"
        subtitle="سياسات واضحة تحمي العميلات والبراندات والموديلز"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        <button
          type="button"
          onClick={() => pushScreen({ name: "moderation_center" })}
          className="w-full p-4 rounded-2xl bg-[#2B2028] text-[#F7F3EF] flex items-center justify-between text-right"
        >
          <div className="space-y-0.5">
            <p className="text-[11px] text-[#AA8065] font-semibold">متابعة البلاغات وحالة الحساب</p>
            <p className="text-[14px] font-semibold">
              سجل البلاغات والقرارات والالتماسات ({safetyReports.length})
            </p>
          </div>
          <ChevronLeft className="w-4 h-4 text-[#DFD2CB]" />
        </button>

        <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-center gap-2 text-[#2B2028]">
            <ShieldCheck className="w-5 h-5 text-[#2C6650]" />
            <h3 className="text-[15.5px] font-semibold">قواعد السلامة غير القابلة للتفاوض في V1</h3>
          </div>
          <ul className="space-y-2.5 text-[12.5px] text-[#262124] leading-relaxed">
            <li className="p-3 rounded-xl bg-[#F7F3EF]">
              <strong>١. فصل إقرار السن عن الأهلية التعاقدية:</strong> التسجيل متاح للبالغين ١٨+،
              بينما يخضع تأكيد الاتفاقات التجارية وحقوق الصور لبوابة أهلية مستقلة (مراعاة لمراجعة
              الفئة ١٨–٢٠ في القانون المصري دون اعتبار السيلفي إثبات عمر).
            </li>
            <li className="p-3 rounded-xl bg-[#F7F3EF]">
              <strong>٢. مواقع تصوير مهنية حصراً:</strong> يُمنع نشر أو تأكيد أي جلسة تصوير في مساكن
              أو شقق خاصة؛ يُسمح فقط بمقرات البراند، الصالونات، الاستوديوهات المعتمدة، أو الفنادق
              الرسمية.
            </li>
            <li className="p-3 rounded-xl bg-[#F7F3EF]">
              <strong>٣. خصوصية مطلقة للصورة الحية:</strong> لقطة التحقق الحي تُستخدم تقنياً لمطابقة
              الصورة المرجعية فقط، ولا تُحفظ أبداً في معرض الأعمال العام ولا يراها أي مستخدم آخر.
            </li>
            <li className="p-3 rounded-xl bg-[#F7F3EF]">
              <strong>٤. حماية أرقام الهاتف:</strong> في التعاونات لا يظهر زر واتساب إلا بعد موافقة كل
              طرف بشكل مستقل على مشاركة رقمه.
            </li>
          </ul>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
          <p className="text-[13px] font-semibold text-[#262124]">
            معاني شارات التحقق (اضغطي للتفاصيل الدقيقة):
          </p>
          <div className="flex flex-wrap gap-2">
            <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
            <TrustBadge kind="photo" onClick={() => setTrustExplainBadge("photo")} />
            <TrustBadge kind="pro_access" onClick={() => setTrustExplainBadge("pro_access")} />
          </div>
        </div>

        <Button
          variant="destructive"
          fullWidth
          icon={<Flag className="w-4 h-4" />}
          onClick={() => setReportSheetTarget({ label: "بلاغ سلامة عام", type: "account" })}
        >
          الإبلاغ عن مخالفة سلامة أو موقع غير مهني
        </Button>
      </div>
    </div>
  );
};

// Moderation Status, Restricted Castings, Account Suspension & Appeals Screen (Flow I & Section 10)
export const ModerationAndAppealsScreen: React.FC = () => {
  const {
    popScreen,
    safetyReports,
    updateSafetyReportStatus,
    accountStanding,
    setAccountStanding,
    appealSubmittedNote,
    submitAccountAppeal,
  } = usePrototype();

  const [tab, setTab] = useState<"reports" | "standing">("reports");
  const [appealDraft, setAppealDraft] = useState(
    "ألتزم بجميع ضوابط مواقع التصوير المهنية وحقوق النشر، وأرفق عنوان الاستوديو التجاري الموثق للمراجعة.",
  );

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title="متابعة البلاغات وحالة الحساب"
        subtitle="حالات المراجعة، التقييد الوقائي، وتقديم الالتماسات"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        <SegmentedTabs
          value={tab}
          onChange={(v) => setTab(v as "reports" | "standing")}
          options={[
            { id: "reports", label: "سجل البلاغات", count: safetyReports.length },
            { id: "standing", label: "حالة الحساب والالتماس" },
          ]}
        />

        {tab === "reports" ? (
          <div className="space-y-3">
            <div className="p-3.5 rounded-xl bg-[#F4ECE5] border border-[#AA8065]/35 text-[12px] text-[#2B2028]">
              لا يؤدي البلاغ المنفرد إلى إدانة آلية عمياء؛ يراجع فريق السلامة الأدلة، ويمكنه فرض «تقييد
              وقائي مؤقت» على الفرصة المشبوهة لحماية المستخدمات قبل الفصل النهائي.
            </div>

            {safetyReports.map((rep) => (
              <div
                key={rep.id}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3"
              >
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <span className="text-[11px] font-semibold text-[#AA8065] tabular-nums">
                      {rep.referenceCode} • {rep.createdAtLabel}
                    </span>
                    <h3 className="text-[14px] font-semibold text-[#262124]">{rep.targetLabel}</h3>
                  </div>
                  <span
                    className={`px-2.5 py-1 rounded-full text-[11px] font-medium ${
                      rep.status === "RESOLVED"
                        ? "bg-[#E9F3EE] text-[#2C6650]"
                        : rep.status === "RESTRICTED"
                          ? "bg-[#FAEDED] text-[#9B3737]"
                          : "bg-[#FAF1E4] text-[#94601E]"
                    }`}
                  >
                    {rep.status === "SUBMITTED"
                      ? "قيد المراجعة"
                      : rep.status === "RESTRICTED"
                        ? "تم تقييد الإعلان وقائياً"
                        : "تم الفصل وإغلاق البلاغ"}
                  </span>
                </div>

                <p className="text-[12px] text-[#6E6268]">
                  <strong>السبب:</strong> {rep.reason}
                </p>
                {rep.note && <p className="text-[12px] text-[#262124]">{rep.note}</p>}

                {rep.resolutionSummary && (
                  <div className="p-3 rounded-xl bg-[#F7F3EF] text-[12px] text-[#2B2028]">
                    {rep.resolutionSummary}
                  </div>
                )}

                {/* Interactive Moderation Transition Buttons for Flow I Testing */}
                <div className="pt-2 border-t border-[#DFD2CB]/60 flex flex-wrap gap-2">
                  {rep.status === "SUBMITTED" && (
                    <Button
                      size="sm"
                      variant="destructive"
                      onClick={() => updateSafetyReportStatus(rep.id, "RESTRICTED")}
                    >
                      محاكاة قرار الإدارة: تقييد الإعلان المخالف
                    </Button>
                  )}
                  {rep.status !== "RESOLVED" && (
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() => updateSafetyReportStatus(rep.id, "RESOLVED")}
                    >
                      محاكاة الفصل النهائي وإغلاق البلاغ
                    </Button>
                  )}
                </div>
              </div>
            ))}
          </div>
        ) : (
          <div className="space-y-4">
            {/* Account Standing Simulator (Good / Restricted / Suspended + Appeal) */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[14.5px] font-semibold text-[#262124]">
                معاينة حالات تقييد أو تعليق الحساب والالتماسات
              </h3>
              <div className="flex flex-wrap gap-1.5">
                {(
                  [
                    { id: "GOOD_STANDING", label: "حساب نشط سليم" },
                    { id: "RESTRICTED_COLLAB", label: "تقييد صلاحية التعاونات" },
                    { id: "SUSPENDED", label: "تعليق الحساب مؤقتاً" },
                  ] as { id: AccountStandingState; label: string }[]
                ).map((st) => (
                  <FilterChip
                    key={st.id}
                    label={st.label}
                    active={accountStanding === st.id}
                    onClick={() => setAccountStanding(st.id)}
                  />
                ))}
              </div>

              {accountStanding === "GOOD_STANDING" && (
                <div className="p-3.5 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[12.5px]">
                  حسابكِ في حالة ممتازة ولا توجد أي قيود على الحجز أو التعاونات المهنية.
                </div>
              )}

              {accountStanding === "RESTRICTED_COLLAB" && (
                <div className="p-4 rounded-xl bg-[#FAF1E4] border border-[#94601E]/30 space-y-2 text-[12.5px]">
                  <p className="font-semibold text-[#94601E]">
                    تم تقييد صلاحية نشر الـ Casting ودخول دليل الموديلز مؤقتاً
                  </p>
                  <p className="text-[#262124] leading-relaxed">
                    السبب المسجل: الحاجة للتحقق من طبيعة مقر التصوير المعلن. تبقى حجوزاتكِ وسجلات
                    اتفاقاتك السابقة متاحة للمراجعة، ويمكنكِ تقديم التماس مرفق بتوضيح المقر.
                  </p>
                </div>
              )}

              {accountStanding === "SUSPENDED" && (
                <div className="p-4 rounded-xl bg-[#FAEDED] border border-[#9B3737]/30 space-y-2 text-[12.5px]">
                  <p className="font-semibold text-[#9B3737]">
                    الحساب موقوف مؤقتاً لمخالفة قواعد السلامة المهنية
                  </p>
                  <p className="text-[#262124] leading-relaxed">
                    تم إيقاف استقبال الطلبات الجديدة لحين مراجعة فريق الأمان. يحق لكِ تقديم تظلم رسمي
                    خلال ١٤ يوماً مع الاحتفاظ بنسخة من سجلاتك السابقة.
                  </p>
                </div>
              )}
            </div>

            {accountStanding !== "GOOD_STANDING" && (
              <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
                <h4 className="text-[14px] font-semibold text-[#262124]">
                  تقديم التماس / تظلم لفريق الثقة والسلامة
                </h4>
                {appealSubmittedNote ? (
                  <div className="p-3.5 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[12.5px] space-y-1">
                    <p className="font-semibold">تم تسجيل الالتماس برقم #APL-512</p>
                    <p className="text-[#262124]">{appealSubmittedNote}</p>
                  </div>
                ) : (
                  <>
                    <textarea
                      rows={3}
                      value={appealDraft}
                      onChange={(e) => setAppealDraft(e.target.value)}
                      className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                    />
                    <Button fullWidth onClick={() => submitAccountAppeal(appealDraft)}>
                      إرسال طلب المراجعة والالتماس
                    </Button>
                  </>
                )}
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
};

// Consent & Privacy Settings Screen (PDPL & Contact Consent Principles)
export const PrivacyAndConsentsScreen: React.FC = () => {
  const { popScreen, pushScreen, engagementPrefs, updateEngagementPrefs, showToast } =
    usePrototype();
  const [analyticsConsent, setAnalyticsConsent] = useState(true);

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title="الخصوصية وتفضيلات الإشعارات"
        subtitle="فصل التنبيهات التشغيلية عن رسائل العودة الاختيارية (FR-RT07)"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        {/* 1. Operational vs Marketing Notifications Separation (Flow 10 / AT-55) */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-center justify-between gap-2">
            <h3 className="text-[14.5px] font-semibold text-[#262124]">
              ١. تنبيهات المواعيد والعقود والسلامة (أساسية)
            </h3>
            <span className="px-2 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[10px] font-semibold">
              محمية دائماً
            </span>
          </div>
          <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
            إلغاء الاشتراك في التسويق لا يوقف أبداً إشعارات تأكيد المواعيد، حالة العربون، اتفاقات
            التعاون، أو تنبيهات أمان الحساب.
          </p>
          <div className="space-y-2 text-[12px]">
            <div className="p-3 rounded-xl bg-[#F7F3EF] flex items-center justify-between">
              <span>تأكيدات المواعيد وتحديثات العربون</span>
              <span className="text-[11px] font-semibold text-[#2C6650]">مفعّل تلقائياً</span>
            </div>
            <div className="p-3 rounded-xl bg-[#F7F3EF] flex items-center justify-between">
              <span>تنبيهات السلامة وحقوق الصور والتوثيق</span>
              <span className="text-[11px] font-semibold text-[#2C6650]">مفعّل تلقائياً</span>
            </div>
          </div>
        </div>

        {/* 2. Opt-in Re-engagement & Marketing Preferences */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-center justify-between gap-2">
            <h3 className="text-[14.5px] font-semibold text-[#262124]">
              ٢. تذكيرات العودة والتسويق الاختياري (Opt-in)
            </h3>
            <button
              type="button"
              onClick={() =>
                updateEngagementPrefs({
                  savedProNewLooksOptIn: false,
                  rebookingRemindersOptIn: false,
                  optionalOffersOptIn: false,
                  weeklyDigestOptIn: false,
                })
              }
              className="text-[11px] font-medium text-[#9B3737] hover:underline"
            >
              إيقاف كل التسويق
            </button>
          </div>

          {(
            [
              {
                key: "savedProNewLooksOptIn",
                title: "إطلالات جديدة من الخبيرات المحفوظات",
                sub: "إشعار هادئ عند نشر إطلالة مرتبطة بخدمة من قائمة مفضلتكِ",
              },
              {
                key: "rebookingRemindersOptIn",
                title: "تذكيرات إعادة الحجز المناسبة",
                sub: "تذكير موسمي غير مزعج قبل المناسبات دون إلحاح مصطنع",
              },
              {
                key: "optionalOffersOptIn",
                title: "عروض وحملات المنصة الاختيارية",
                sub: "لا تُرسل إلا بموافقتكِ الصريحة وضمن سقف التكرار الأسبوعي",
              },
              {
                key: "weeklyDigestOptIn",
                title: "ملخص أسبوعي مختصر للنشاط والفرص",
                sub: "رسالة مجمعة واحدة بدلاً من التنبيهات المتفرقة",
              },
            ] as const
          ).map((item) => (
            <label
              key={item.key}
              className="pt-2.5 first:pt-0 border-t first:border-t-0 border-[#DFD2CB]/60 flex items-center justify-between gap-3 cursor-pointer"
            >
              <div>
                <p className="text-[12.5px] font-medium text-[#262124]">{item.title}</p>
                <p className="text-[11px] text-[#6E6268]">{item.sub}</p>
              </div>
              <input
                type="checkbox"
                checked={engagementPrefs[item.key]}
                onChange={(e) => updateEngagementPrefs({ [item.key]: e.target.checked })}
                className="w-4 h-4 accent-[#2B2028]"
              />
            </label>
          ))}

          {/* Quiet Hours & Frequency Cap */}
          <div className="pt-3 border-t border-[#DFD2CB]/60 space-y-2.5">
            <label className="flex items-center justify-between gap-3 cursor-pointer">
              <div>
                <p className="text-[12.5px] font-semibold text-[#2B2028]">
                  ساعات الهدوء الليلية (Quiet Hours)
                </p>
                <p className="text-[11px] text-[#6E6268]">{engagementPrefs.quietHoursWindow}</p>
              </div>
              <input
                type="checkbox"
                checked={engagementPrefs.quietHoursEnabled}
                onChange={(e) => updateEngagementPrefs({ quietHoursEnabled: e.target.checked })}
                className="w-4 h-4 accent-[#2B2028]"
              />
            </label>
            <div className="flex items-center justify-between gap-2 text-[12px]">
              <span className="text-[#6E6268]">الحد الأقصى للرسائل التسويقية أسبوعياً:</span>
              <div className="flex items-center gap-1">
                {[1, 2, 3].map((cap) => (
                  <button
                    key={cap}
                    type="button"
                    onClick={() => updateEngagementPrefs({ weeklyMarketingCap: cap })}
                    className={`px-2.5 py-1 rounded-lg text-[11px] font-semibold tabular-nums ${
                      engagementPrefs.weeklyMarketingCap === cap
                        ? "bg-[#2B2028] text-white"
                        : "bg-[#F7F3EF] text-[#262124]"
                    }`}
                  >
                    {cap}
                  </button>
                ))}
              </div>
            </div>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[14.5px] font-semibold text-[#262124]">ضوابط البيانات الحساسة</h3>
          <div className="space-y-2 text-[12px] text-[#6E6268] leading-relaxed">
            <p className="p-3 rounded-xl bg-[#F7F3EF] text-[#262124]">
              <strong>لقطات التحقق الحي (Live Selfie):</strong> تُعالج حصراً للتحقق من الحيوية ومطابقة
              الصورة المرجعية بموافقة مستقلة، ولا تُخزن أبداً ضمن ملفات معرض الأعمال أو مشاركتها مع
              البراندات أو أدوات التحليل الإعلانية.
            </p>
            <p className="p-3 rounded-xl bg-[#F7F3EF] text-[#262124]">
              <strong>أرقام الهاتف وعناوين العميلات:</strong> معزولة لكل براند حسب الصلاحيات؛ وفي
              التعاونات لا يُكشف الرقم إلا بموافقة مستقلة من صاحبة الرقم لكل اتفاق.
            </p>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <label className="flex items-center justify-between gap-3 cursor-pointer">
            <div>
              <p className="text-[13px] font-medium text-[#262124]">
                تحليلات تحسين الأداء المحايدة (بدون بيانات شخصية)
              </p>
              <p className="text-[11px] text-[#6E6268]">
                لا تشمل أرقام الهواتف أو العناوين أو بيانات الوجه إطلاقاً
              </p>
            </div>
            <input
              type="checkbox"
              checked={analyticsConsent}
              onChange={(e) => {
                setAnalyticsConsent(e.target.checked);
                showToast("تم تحديث تفضيلات الخصوصية", "plum");
              }}
              className="w-4 h-4 accent-[#2B2028]"
            />
          </label>
        </div>

        <Button
          variant="outline"
          fullWidth
          onClick={() => pushScreen({ name: "account_recovery" })}
        >
          تحديث رقم الهاتف أو استرداد ملكية البراند
        </Button>
      </div>
    </div>
  );
};

// Help & Support Screen
export const HelpAndSupportScreen: React.FC = () => {
  const { popScreen, showToast } = usePrototype();
  const [ticketMsg, setTicketMsg] = useState("");

  const faqs = [
    {
      q: "كيف يتم تأكيد العربون في الإصدار الأول؟",
      a: "لا يعالج التطبيق مدفوعات إلكترونية في V1. يُحوّل العربون خارج التطبيق حسب تعليمات البراند، وتضغط العميلة «تم إرسال العربون» ليقوم البراند بالتحقق اليدوي وتأكيد الحجز.",
    },
    {
      q: "هل تُحتسب عمولة على الحجوزات الخارجية من واتساب؟",
      a: "لا. الحجوزات التي تضيفها الخبيرة أو السنتر يدوياً من واتساب أو الهاتف معفاة تماماً من أي عمولة ولا تنشئ تقييمات موثقة وهمية.",
    },
    {
      q: "متى يُطلب التحقق من الصورة للموديل؟",
      a: "يمكن للموديل التسجيل وتصفح الفرص والتقديم مجاناً دون فحص كاميرا؛ ويُطلب التحقق الحي مرة واحدة فقط قبل التثبيت النهائي لأول اتفاق تعاون.",
    },
  ];

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title="المساعدة والدعم"
        subtitle="إجابات واضحة وتواصل مع فريق التشغيل"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        <div className="space-y-2.5">
          {faqs.map((f, idx) => (
            <div key={idx} className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-1.5">
              <h3 className="text-[13.5px] font-semibold text-[#2B2028]">{f.q}</h3>
              <p className="text-[12px] text-[#6E6268] leading-relaxed">{f.a}</p>
            </div>
          ))}
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[14px] font-semibold text-[#262124]">إرسال طلب مساعدة لفريق الدعم</h3>
          <textarea
            rows={3}
            value={ticketMsg}
            onChange={(e) => setTicketMsg(e.target.value)}
            placeholder="اشرحي استفساركِ أو رقم الحجز/الاتفاق..."
            className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            disabled={ticketMsg.trim().length < 4}
            onClick={() => {
              setTicketMsg("");
              showToast("تم تسجيل طلب الدعم برقم #SUP-309 — سنرد عليكِ قريباً", "success");
            }}
          >
            إرسال طلب الدعم
          </Button>
        </div>
      </div>
    </div>
  );
};

export const AccountRecoveryScreen: React.FC = () => {
  const { popScreen, userPhone, setUserPhone, showToast } = usePrototype();
  const [newPhone, setNewPhone] = useState("");
  const [recoverySubmitted, setRecoverySubmitted] = useState(false);

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-16">
      <AppBar
        title="تحديث الهاتف واسترداد الحساب"
        subtitle="حماية ملكية البراند والبيانات"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[15px] font-semibold text-[#262124]">
            تغيير رقم الهاتف المرتبط بالحساب
          </h3>
          <p className="text-[12.5px] text-[#6E6268] leading-relaxed">
            الرقم الحالي الموثق:{" "}
            <span dir="ltr" className="font-semibold text-[#262124] tabular-nums">
              +20 {userPhone}
            </span>
            . يتطلب التغيير رمز تحقق على الرقم الجديد وتأكيد الجلسة الحالية.
          </p>
          <input
            type="tel"
            dir="ltr"
            value={newPhone}
            onChange={(e) => setNewPhone(e.target.value)}
            placeholder="0109 888 7766"
            className="w-full min-h-[46px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[14px] tabular-nums"
          />
          <Button
            fullWidth
            disabled={newPhone.trim().length < 9}
            onClick={() => {
              setUserPhone(newPhone.trim());
              setNewPhone("");
              showToast("تم إرسال رمز التحقق وتحديث رقم الهاتف بأمان", "success");
            }}
          >
            إرسال رمز OTP وتحديث الرقم
          </Button>
        </div>

        <div className="p-5 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[15px] font-semibold text-[#262124]">
            فقدتِ شريحة الهاتف الخاصة بمالكة البراند؟
          </h3>
          <p className="text-[12.5px] text-[#6E6268] leading-relaxed">
            لحماية البراند من الاستحواذ، لا تُنقل ملكية البراند بمجرد معرفة الاسم أو الرقم القديم. يتم
            تقديم طلب استرداد موثق لفريق عمليات المنصة لمطابقة سجل النشاط.
          </p>
          {recoverySubmitted ? (
            <div className="p-3.5 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[12.5px]">
              تم فتح تذكرة استرداد محمية برقم #REC-204 — سيتواصل فريق الأمان خلال ساعات العمل.
            </div>
          ) : (
            <Button
              variant="outline"
              fullWidth
              onClick={() => {
                setRecoverySubmitted(true);
                showToast("تم تسجيل طلب استرداد ملكية محمي للمراجعة", "plum");
              }}
            >
              بدء طلب استرداد ملكية محمي
            </Button>
          )}
        </div>
      </div>
    </div>
  );
};

export const RestrictedRouteScreen: React.FC<{
  reason: "client_to_model" | "untrusted_business" | "unauthorized_branch";
}> = ({ reason }) => {
  const {
    popScreen,
    setRoleSwitcherOpen,
    setSimulateUntrustedBusiness,
    setCenterStaffPersona,
    showToast,
  } = usePrototype();

  if (reason === "client_to_model") {
    return (
      <div className="min-h-full bg-[#F7F3EF]">
        <AppBar title="وصول مقيد" onBack={popScreen} />
        <RestrictedAccessView
          title="ملفات الموديلز والـ Casting مخصصة للمهنيين المصرح لهم فقط"
          description="حفاظاً على خصوصية الموديلز وسلامتهن، لا يظهر دليل الموديلز أو روابط البورتريه المهنية لحسابات العميلات أو الزائرات، ولا يتم كشف أي بيانات أو صور من الرابط."
          primaryActionLabel="العودة لتصفح خدمات التجميل"
          onPrimaryAction={popScreen}
          secondaryActionLabel="تبديل الدور (للمستخدمين المصرح لهم)"
          onSecondaryAction={() => setRoleSwitcherOpen(true)}
        />
      </div>
    );
  }

  if (reason === "unauthorized_branch") {
    return (
      <div className="min-h-full bg-[#F7F3EF]">
        <AppBar title="صلاحية فرع مقيدة" onBack={popScreen} />
        <RestrictedAccessView
          title="هذا الفرع خارج نطاق التفويض الممنوح لحسابكِ"
          description="تطّلع مديرة الفرع أو الموظفة المخولة على تقويم وحجوزات وعميلات الفرع المكلّفة به فقط، ولا يُسمح بعرض بيانات الفروع الأخرى."
          primaryActionLabel="العودة"
          onPrimaryAction={popScreen}
          secondaryActionLabel="التبديل لصلاحية المالكة (Owner)"
          onSecondaryAction={() => {
            setCenterStaffPersona("owner");
            popScreen();
          }}
        />
      </div>
    );
  }

  return (
    <div className="min-h-full bg-[#F7F3EF]">
      <AppBar title="بوابة الثقة المهنية" onBack={popScreen} />
      <RestrictedAccessView
        title="تفعيل دليل الموديلز قيد استكمال متطلبات البراند"
        description="توثيق الهاتف بـ OTP وحده لا يمنح صلاحية استعراض ملفات الموديلز أو مراسلتهن. نحمي المجتمع المهني عبر التحقق من جدية النشاط أولاً دون تعقيد حكومي:"
        checklist={[
          "استكمال هوية البراند ووصف النشاط وصور أعمال حقيقية منشورة",
          "نشر خدمة تجميل واحدة نشطة على الأقل بأسعار ومواعيد واضحة",
          "تحديد مقر نشاط مهني معتمد (استوديو أو صالون — لا تُقبل المساكن الخاصة)",
          "اجتياز فحص الأمان التلقائي للحسابات الجديدة",
        ]}
        primaryActionLabel="استيفاء المتطلبات وتفعيل الصلاحية الآن (تجريبي)"
        onPrimaryAction={() => {
          setSimulateUntrustedBusiness(false);
          showToast("تم استيفاء متطلبات الثقة المهنية وتفعيل دليل الموديلز!", "success");
          popScreen();
        }}
        secondaryActionLabel="رجوع"
        onSecondaryAction={popScreen}
      />
    </div>
  );
};

// Global Overlays: Role Switcher, Live Selfie Verification Modal, Trust Badge Sheet, Report Sheet, Design System Modal
export const GlobalModalsAndSheets: React.FC = () => {
  const {
    activeRole,
    switchRole,
    pushScreen,
    resetToTab,
    roleSwitcherOpen,
    setRoleSwitcherOpen,
    liveSelfieModal,
    closeLiveSelfie,
    completeLiveSelfieSuccess,
    trustExplainBadge,
    setTrustExplainBadge,
    reportSheetTarget,
    setReportSheetTarget,
    submitSafetyReport,
    designSystemOpen,
    setDesignSystemOpen,
    architectureInventoryOpen,
    setArchitectureInventoryOpen,
    launchGuidedFlow,
    uiMode,
    setUiMode,
  } = usePrototype();

  const [selfieStep, setSelfieStep] = useState<
    "instructions" | "camera" | "processing" | "failed" | "manual_review" | "success"
  >("instructions");
  const [selfieConsentChecked, setSelfieConsentChecked] = useState(true);
  const [reportReason, setReportReason] = useState("موقع تصوير غير مهني / مخالف للسياسة");
  const [reportNote, setReportNote] = useState("");
  const [inventorySection, setInventorySection] = useState<string>("all");

  const roleOptions: { role: UserRole; desc: string }[] = [
    { role: "guest", desc: "تصفح عام للبراندات والأسعار بدون حساب" },
    { role: "client", desc: "حساب ليلى عبد الحميد — الحجوزات والمفضلة والتقييم الموثق" },
    { role: "makeup_artist", desc: "نور الشافعي أرتستري — إدارة المواعيد والعربون والـ Casting" },
    { role: "beauty_center", desc: "ميزون ليالي — ٣ فروع (التجمع، زايد، الكوربة) وصلاحيات الفريق" },
    { role: "model", desc: "مريم الكيلاني / ملك حسام — الفرص، الاتفاقات، وتسليم المخرجات" },
  ];

  return (
    <>
      {/* Role Switcher Sheet */}
      <BottomSheet
        open={roleSwitcherOpen}
        onClose={() => setRoleSwitcherOpen(false)}
        title="تبديل التجربة المصرح بها"
        subtitle="حساب واحد بهوية موحدة مع عزل كامل للبيانات والصلاحيات"
      >
        <div className="space-y-2.5">
          {roleOptions.map((opt) => {
            const isCurrent = activeRole === opt.role;
            return (
              <button
                key={opt.role}
                type="button"
                onClick={() => switchRole(opt.role)}
                className={`w-full text-right p-3.5 rounded-2xl border transition flex items-center justify-between gap-3 ${
                  isCurrent
                    ? "bg-[#2B2028] text-[#F7F3EF] border-[#2B2028]"
                    : "bg-white text-[#262124] border-[#DFD2CB] hover:border-[#AA8065]"
                }`}
              >
                <div>
                  <p className="text-[14px] font-semibold">{getRoleLabelAr(opt.role)}</p>
                  <p
                    className={`text-[11.5px] mt-0.5 ${isCurrent ? "text-[#DFD2CB]" : "text-[#6E6268]"}`}
                  >
                    {opt.desc}
                  </p>
                </div>
                {isCurrent && <Check className="w-4 h-4 text-[#AA8065] shrink-0" />}
              </button>
            );
          })}
        </div>
      </BottomSheet>

      {/* Honest Trust Badge Explanation Sheet (PRD 10.3) */}
      <BottomSheet
        open={trustExplainBadge !== null}
        onClose={() => setTrustExplainBadge(null)}
        title="ماذا تعني شارة التحقق بدقة؟"
        subtitle="شفافية كاملة دون مبالغة تسويقية"
      >
        {trustExplainBadge === "phone" && (
          <div className="space-y-3 text-[13px] text-[#262124] leading-relaxed">
            <TrustBadge kind="phone" />
            <p>
              تعني أن صاحب الحساب أثبت امتلاكه لرقم الهاتف المصري عبر رمز تحقق OTP وقت التسجيل. هي
              خطوة أساسية للتواصل الآمن، لكنها وحدها لا تمنح البراند صلاحية دخول دليل الموديلز.
            </p>
          </div>
        )}
        {trustExplainBadge === "photo" && (
          <div className="space-y-3 text-[13px] text-[#262124] leading-relaxed">
            <TrustBadge kind="photo" />
            <p>
              تعني أن لقطة كاميرا حية (Live Selfie) اجتازت فحص الحيوية وطابقت الصورة المرجعية في
              الملف الشخصي بنجاح.
            </p>
            <div className="p-3 rounded-xl bg-[#FAF1E4] text-[#94601E] text-[12px]">
              تنبيه مهم: هذه الشارة تمنع انتحال الصور، لكنها لا تُعد توثيقاً لهوية حكومية رسمية ولا
              إثباتاً قانونياً قاطعاً للعمر.
            </div>
          </div>
        )}
        {trustExplainBadge === "pro_access" && (
          <div className="space-y-3 text-[13px] text-[#262124] leading-relaxed">
            <TrustBadge kind="pro_access" />
            <p>
              تعني أن البراند استوفى معايير المنصة لإتاحة التعاونات المهنية (ملف مكتمل، خدمات منشورة،
              مقر نشاط مهني معروف، وسجل خالٍ من مخالفات الانتحال).
            </p>
          </div>
        )}
      </BottomSheet>

      {/* Report Problem / Account / Casting Sheet */}
      <BottomSheet
        open={reportSheetTarget !== null}
        onClose={() => setReportSheetTarget(null)}
        title={`الإبلاغ عن: ${reportSheetTarget?.label || ""}`}
        subtitle="يُراجع البلاغ بسرية تامة من فريق الأمان دون إدانة آلية منفردة"
      >
        <div className="space-y-3.5">
          <div className="space-y-1.5">
            <label className="text-[12px] font-medium text-[#262124]">سبب البلاغ</label>
            {[
              "موقع تصوير غير مهني / مسكن خاص مخالف للسياسة",
              "استخدام صور في إعلان ممول خارج حدود الموافقة",
              "طلب تواصل أو دفع مريب خارج الاتفاق",
              "محتوى غير لائق أو انتحال هوية براند",
            ].map((reason) => (
              <label
                key={reason}
                className={`flex items-center gap-2.5 p-3 rounded-xl border text-[12.5px] cursor-pointer ${
                  reportReason === reason
                    ? "bg-[#F4ECE5] border-[#AA8065] text-[#2B2028] font-medium"
                    : "bg-white border-[#DFD2CB] text-[#262124]"
                }`}
              >
                <input
                  type="radio"
                  name="report_reason"
                  checked={reportReason === reason}
                  onChange={() => setReportReason(reason)}
                  className="accent-[#2B2028]"
                />
                <span>{reason}</span>
              </label>
            ))}
          </div>

          <div className="space-y-1">
            <label className="text-[12px] font-medium text-[#262124]">
              تفاصيل إضافية (اختياري)
            </label>
            <textarea
              rows={2}
              value={reportNote}
              onChange={(e) => setReportNote(e.target.value)}
              placeholder="اكتبي أي تفاصيل تساعد فريق السلامة..."
              className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <Button
            fullWidth
            onClick={() => {
              if (reportSheetTarget) {
                submitSafetyReport({
                  targetId: reportSheetTarget.id,
                  targetLabel: reportSheetTarget.label,
                  targetType: reportSheetTarget.type,
                  reason: reportReason,
                  note: reportNote,
                });
              }
              setReportSheetTarget(null);
              setReportNote("");
              pushScreen({ name: "moderation_center" });
            }}
          >
            إرسال البلاغ ومتابعة حالة المراجعة
          </Button>
        </div>
      </BottomSheet>

      {/* First-Time Live Selfie Verification Modal (Consent -> Liveness -> Processing -> Success / Retry / Manual Review) */}
      {liveSelfieModal.open && (
        <div
          className="fixed md:absolute inset-0 z-50 bg-[#2B2028]/95 text-[#F7F3EF] flex flex-col justify-between p-5"
          dir="rtl"
        >
          <div className="flex items-center justify-between">
            <span className="px-3 py-1 rounded-full bg-white/10 text-[11px] text-[#DFD2CB]">
              تحقق الأمان قبل تأكيد أول تعاون
            </span>
            <button
              type="button"
              onClick={() => {
                setSelfieStep("instructions");
                closeLiveSelfie();
              }}
              className="px-3 py-1.5 rounded-full bg-white/10 text-[12px]"
            >
              إغلاق مؤقت
            </button>
          </div>

          {selfieStep === "instructions" && (
            <div className="my-auto space-y-4">
              <div className="w-14 h-14 rounded-2xl bg-[#AA8065]/25 border border-[#AA8065] flex items-center justify-center text-[#F7F3EF]">
                <Camera className="w-7 h-7" strokeWidth={1.6} />
              </div>
              <div className="space-y-2">
                <h2 className="font-editorial text-[25px] font-bold">
                  مطابقة سريعة للصورة الحية (Live Selfie)
                </h2>
                <p className="text-[12.5px] text-[#DFD2CB] leading-relaxed">
                  لحماية الموديلز والبراندات من انتحال الصور، نتحقق من الحيوية ونطابق اللقطة مع
                  صورتكِ المرجعية قبل تأكيد أول اتفاق تعاون. النتيجة تمنح شارة «تم التحقق من الصورة»
                  فقط ولا تُعد هوية حكومية أو إثبات عمر قانوني.
                </p>
              </div>

              <div className="p-4 rounded-2xl bg-white/10 border border-white/15 space-y-2.5 text-[12px] text-[#F7F3EF]">
                <div className="flex items-start gap-2.5">
                  <EyeOff className="w-4 h-4 text-[#B88489] shrink-0 mt-0.5" />
                  <span>
                    لا تُعرض هذه اللقطة أبداً في معرض أعمالك العام ولا يراها أي براند أو مستخدم.
                  </span>
                </div>
                <div className="flex items-start gap-2.5">
                  <ShieldCheck className="w-4 h-4 text-[#B88489] shrink-0 mt-0.5" />
                  <span>
                    تُشفر اللقطة لأغراض فحص الحيوية والمطابقة فقط وتُحذف البيانات الخام وفق سياسة
                    الخصوصية.
                  </span>
                </div>
              </div>

              <label className="flex items-start gap-2.5 p-3 rounded-xl bg-white/10 border border-white/20 text-[11.5px] text-[#F7F3EF] cursor-pointer">
                <input
                  type="checkbox"
                  checked={selfieConsentChecked}
                  onChange={(e) => setSelfieConsentChecked(e.target.checked)}
                  className="mt-0.5 accent-[#AA8065]"
                />
                <span>
                  أوافق صراحةً على إجراء فحص الحيوية ومطابقة الصورة المرجعية وفق سياسة الخصوصية وحذف
                  اللقطة الخام بعد المعالجة.
                </span>
              </label>

              <Button
                variant="secondary"
                fullWidth
                disabled={!selfieConsentChecked}
                onClick={() => setSelfieStep("camera")}
              >
                بدء فحص الحيوية وفتح الكاميرا
              </Button>
            </div>
          )}

          {selfieStep === "camera" && (
            <div className="my-auto space-y-5 text-center">
              <p className="text-[13px] text-[#DFD2CB]">
                ضعي وجهكِ داخل الإطار في إضاءة أمامية هادئة وحرّكي رأسكِ بلطف
              </p>
              <div className="relative w-52 h-64 mx-auto rounded-[999px] border-2 border-dashed border-[#AA8065] overflow-hidden bg-black/40 shadow-2xl">
                <img
                  src={PHOTOS.warmEditorialModel1}
                  alt="معاينة الكاميرا"
                  className="w-full h-full object-cover opacity-85"
                />
                <div className="absolute inset-x-0 bottom-3 text-center">
                  <span className="px-3 py-1 rounded-full bg-[#2B2028]/85 text-[11px] text-[#F7F3EF]">
                    جاري فحص الحيوية والإضاءة...
                  </span>
                </div>
              </div>

              <div className="space-y-2.5 pt-2">
                <Button
                  variant="secondary"
                  fullWidth
                  onClick={() => {
                    setSelfieStep("processing");
                    setTimeout(() => setSelfieStep("success"), 900);
                  }}
                >
                  التقاط وإرسال للمطابقة الآمنة
                </Button>
                <Button
                  variant="outline"
                  fullWidth
                  className="!border-white/25 !text-[#DFD2CB]"
                  onClick={() => setSelfieStep("failed")}
                >
                  تجربة حالة «فشل المطابقة / إضاءة خافتة»
                </Button>
              </div>
            </div>
          )}

          {selfieStep === "processing" && (
            <div className="my-auto space-y-4 text-center">
              <Loader2 className="w-12 h-12 text-[#AA8065] mx-auto animate-spin" />
              <h3 className="font-editorial text-[24px] font-bold">
                جاري التحقق الآمن عبر الخادم...
              </h3>
              <p className="text-[12.5px] text-[#DFD2CB]">
                يتم التحقق من استجابة مزود الحيوية المشفرة دون تخزين اللقطة في المعرض العام.
              </p>
            </div>
          )}

          {selfieStep === "failed" && (
            <div className="my-auto space-y-5">
              <div className="w-14 h-14 rounded-2xl bg-[#9B3737]/30 border border-[#B88489] flex items-center justify-center">
                <AlertTriangle className="w-7 h-7 text-[#F3E7E8]" />
              </div>
              <div className="space-y-2">
                <h3 className="text-[20px] font-semibold">لم نتمكن من إتمام المطابقة هذه المرة</h3>
                <p className="text-[13px] text-[#DFD2CB] leading-relaxed">
                  لا تقلقي، لم يتم تقييد حسابكِ ويمكنكِ مواصلة التصفح. يبقى الاتفاق الحالي غير مؤكد لحين
                  نجاح الفحص:
                </p>
              </div>
              <ul className="p-4 rounded-2xl bg-white/10 space-y-2 text-[12.5px] text-[#DFD2CB]">
                <li>• واجهي مصدر ضوء طبيعي وتجنبي الإضاءة الخلفية القوية.</li>
                <li>• تأكدي من عدم تغطية العينين بالنظارات الشمسية.</li>
                <li>• تأكدي من وضوح صورتكِ المرجعية الأساسية في البروفايل.</li>
              </ul>
              <Button
                variant="secondary"
                fullWidth
                icon={<RefreshCw className="w-4 h-4" />}
                onClick={() => setSelfieStep("camera")}
              >
                إعادة المحاولة الآن
              </Button>
              <Button
                variant="outline"
                fullWidth
                className="!border-white/25 !text-[#DFD2CB]"
                onClick={() => setSelfieStep("manual_review")}
              >
                طلب مراجعة استثنائية (عند مشكلة تقنية بالكاميرا)
              </Button>
            </div>
          )}

          {selfieStep === "manual_review" && (
            <div className="my-auto space-y-4 text-center">
              <div className="w-14 h-14 rounded-2xl bg-[#AA8065]/30 border border-[#AA8065] mx-auto flex items-center justify-center">
                <FileCheck className="w-7 h-7 text-[#F7F3EF]" />
              </div>
              <h3 className="text-[20px] font-semibold">تم تسجيل طلب الدعم التقني للتحقق</h3>
              <p className="text-[12.5px] text-[#DFD2CB] leading-relaxed">
                يبقى الاتفاق الحالي في حالة «بانتظار التحقق» دون حظر حسابكِ، ويمكنكِ إعادة محاولة
                الكاميرا في أي وقت في إضاءة أوضح.
              </p>
              <Button
                variant="secondary"
                fullWidth
                onClick={() => {
                  setSelfieStep("instructions");
                  closeLiveSelfie();
                }}
              >
                حسناً، العودة للاتفاق
              </Button>
            </div>
          )}

          {selfieStep === "success" && (
            <div className="my-auto space-y-5 text-center">
              <div className="w-16 h-16 rounded-full bg-[#2C6650] mx-auto flex items-center justify-center">
                <Check className="w-8 h-8 text-white" />
              </div>
              <div className="space-y-2">
                <h3 className="font-editorial text-[26px] font-bold">تم التحقق من الصورة بنجاح</h3>
                <p className="text-[13px] text-[#DFD2CB] leading-relaxed">
                  أُضيفت شارة «تم التحقق من الصورة» إلى ملفكِ المهني (مطابقة مرجعية لا تعني هوية حكومية
                  أو إثبات عمر)، وجاهزون الآن لتأكيد اتفاق التعاون رسمياً.
                </p>
              </div>
              <Button
                variant="secondary"
                fullWidth
                onClick={() => {
                  setSelfieStep("instructions");
                  completeLiveSelfieSuccess();
                }}
              >
                متابعة وتأكيد الاتفاق
              </Button>
            </div>
          )}

          <div className="text-center text-[10.5px] text-[#DFD2CB]/60">
            BEAUTY STUDIO • نظام تحقق يحترم الخصوصية
          </div>
        </div>
      )}

      {/* Design System Showcase Bottom Sheet */}
      <BottomSheet
        open={designSystemOpen}
        onClose={() => setDesignSystemOpen(false)}
        title="نظام التصميم — BEAUTY STUDIO Design System"
        subtitle="Luxury Beauty Editorial × Android 8pt System"
      >
        <div className="space-y-5">
          {/* Palette */}
          <div className="space-y-2">
            <p className="text-[12px] font-semibold text-[#2B2028]">
              ١. لوحة الألوان المعتمدة (Brand Tokens)
            </p>
            <div className="grid grid-cols-4 gap-2 text-[10px]">
              {[
                { name: "Deep Plum", hex: "#2B2028", dark: true },
                { name: "Warm Ivory", hex: "#F7F3EF", dark: false },
                { name: "Dusty Rose", hex: "#B88489", dark: true },
                { name: "Muted Bronze", hex: "#AA8065", dark: true },
                { name: "Soft Nude", hex: "#DFD2CB", dark: false },
                { name: "Charcoal", hex: "#262124", dark: true },
                { name: "Pure White", hex: "#FFFFFF", dark: false },
                { name: "Sage Verified", hex: "#2C6650", dark: true },
              ].map((sw) => (
                <div
                  key={sw.hex}
                  style={{ backgroundColor: sw.hex }}
                  className={`p-2.5 rounded-xl border border-[#DFD2CB] flex flex-col justify-between h-16 ${
                    sw.dark ? "text-white" : "text-[#262124]"
                  }`}
                  dir="ltr"
                >
                  <span className="font-medium leading-tight">{sw.name}</span>
                  <span className="opacity-80">{sw.hex}</span>
                </div>
              ))}
            </div>
          </div>

          {/* Typography */}
          <div className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-2">
            <p className="text-[12px] font-semibold text-[#AA8065]">
              ٢. التايبوغرافي العربية واللاتينية
            </p>
            <Wordmark size="md" subtitle="كلمة مؤقتة قابلة للاستبدال" />
            <p className="font-editorial text-[24px] font-bold text-[#262124]">
              جمالكِ يبدأ من هنا — عنوان تحريري Amiri
            </p>
            <p className="text-[13px] text-[#6E6268]">
              نص واجهة المستخدم IBM Plex Sans Arabic مع محاذاة أرقام دقيقة: ٩,٥٠٠ ج.م • ١٢:٣٠ م.
            </p>
          </div>

          {/* Buttons & Status Pills */}
          <div className="space-y-2">
            <p className="text-[12px] font-semibold text-[#2B2028]">
              ٣. الأزرار وحالات الحجز والتعاون
            </p>
            <div className="grid grid-cols-2 gap-2">
              <Button size="sm">إجراء رئيسي</Button>
              <Button size="sm" variant="secondary">
                تفصيل برونزي
              </Button>
              <Button size="sm" variant="outline">
                إجراء ثانوي
              </Button>
              <Button size="sm" variant="destructive">
                إلغاء / حظر
              </Button>
            </div>
            <div className="flex flex-wrap gap-1.5 pt-2">
              <BookingStatusBadge status="REQUESTED" />
              <BookingStatusBadge status="AWAITING_DEPOSIT" />
              <BookingStatusBadge status="CONFIRMED" />
              <DepositStatusBadge status="MARKED_SENT" />
              <AgreementStatusBadge status="AWAITING_VERIFICATION" />
              <TrustBadge kind="photo" />
              <ContractEligibilityBadge state="PENDING_REVIEW" />
              <SubscriptionStateBadge state="TRIAL_ACTIVE" />
            </div>
          </div>

          {/* UI State Simulator */}
          <div className="space-y-2">
            <p className="text-[12px] font-semibold text-[#2B2028]">
              ٤. محاكي حالات الواجهة والشبكة (Android Shared States)
            </p>
            <div className="flex flex-wrap gap-2">
              {(
                [
                  { id: "normal", label: "الوضع الطبيعي" },
                  { id: "loading", label: "حالة التحميل" },
                  { id: "empty", label: "حالة فارغة" },
                  { id: "error", label: "خطأ اتصال" },
                  { id: "offline", label: "شبكة ضعيفة / أوفلاين" },
                  { id: "auth_expired", label: "انتهاء الجلسة" },
                ] as const
              ).map((st) => (
                <FilterChip
                  key={st.id}
                  label={st.label}
                  active={uiMode === st.id}
                  onClick={() => {
                    setUiMode(st.id);
                    setDesignSystemOpen(false);
                  }}
                />
              ))}
            </div>
          </div>
        </div>
      </BottomSheet>

      {/* Organized 11-Section Prototype Screen Inventory & UX Decisions Change Log */}
      <BottomSheet
        open={architectureInventoryOpen}
        onClose={() => setArchitectureInventoryOpen(false)}
        title="فهرس الشاشات المنظم وسجل التغييرات (PRD v1.1 & Design v1.3)"
        subtitle="مقسم إلى ١١ قسماً معيارياً — اضغطي للانتقال المباشر لأي شاشة"
      >
        <div className="space-y-4">
          <div className="flex gap-1.5 overflow-x-auto no-scrollbar">
            {[
              { id: "all", label: "كل الأقسام (١١)" },
              { id: "changelog", label: "سجل القرارات والتغييرات" },
              { id: "flows", label: "المسارات A–I" },
            ].map((t) => (
              <FilterChip
                key={t.id}
                label={t.label}
                active={inventorySection === t.id}
                onClick={() => setInventorySection(t.id)}
              />
            ))}
          </div>

          {(inventorySection === "all" || inventorySection === "flows") && (
            <div className="space-y-2.5">
              {[
                {
                  sec: "١. Design System — نظام التصميم",
                  items: [
                    {
                      label: "الألوان والخطوط والبطاقات وحالات الواجهة الست",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        setDesignSystemOpen(true);
                      },
                    },
                  ],
                },
                {
                  sec: "٢. Shared Experience — التجربة المشتركة لـ Android",
                  items: [
                    {
                      label: "شاشة البداية والترحيب واختيار الدور وOTP",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("guest");
                      },
                    },
                    {
                      label: "الإشعارات، الخصوصية، المساعدة، واسترداد الحساب",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        pushScreen({ name: "privacy_consents" });
                      },
                    },
                  ],
                },
                {
                  sec: "٣. Client Experience — اكتشاف يقوده المعرض والحجز",
                  items: [
                    {
                      label: "الرئيسية التحريرية والمجموعات وفلاتر القاهرة",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("client");
                      },
                    },
                    {
                      label: "تفاصيل الإطلالة Linked Service + الحجز (pf-1)",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("client");
                        pushScreen({ name: "portfolio_detail", portfolioId: "pf-1" });
                      },
                    },
                    {
                      label: "إطلالة غير مرتبطة بخدمة ← زر «عرض الخدمات» المحايد",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("client");
                        pushScreen({ name: "portfolio_detail", portfolioId: "pf-9-unlinked" });
                      },
                    },
                  ],
                },
                {
                  sec: "٤. Makeup Artist Experience — نظام الأعمال اليومي",
                  items: [
                    {
                      label: "لوحة مواعيد النهارده + إضافة حجز خارجي واتساب",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("makeup_artist");
                      },
                    },
                    {
                      label: "التقويم الموحّد (عرض اليوم والأسبوع وإدارة الإتاحة)",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("makeup_artist");
                        resetToTab("pro_calendar");
                      },
                    },
                    {
                      label: "سجل العميلات (Mini CRM) وتفاصيل وتفضيلات العميلة",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("makeup_artist");
                        pushScreen({ name: "crm_client_detail", clientId: "crm-1" });
                      },
                    },
                  ],
                },
                {
                  sec: "٥. Beauty Center Experience — إدارة متعددة الفروع",
                  items: [
                    {
                      label: "لوحة السنتر ومقارنة الفروع الثلاثة وصلاحيات المالك/المديرة",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("beauty_center");
                      },
                    },
                    {
                      label: "موارد الفروع ومصفوفة صلاحيات الفريق",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("beauty_center");
                        resetToTab("pro_branches");
                      },
                    },
                  ],
                },
                {
                  sec: "٦. Model Experience — تجربة الموديل المهنية المستقلة",
                  items: [
                    {
                      label: "واجهة الموديل، اكتمال الملف، والتقديم المجاني",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("model");
                      },
                    },
                    {
                      label: "ملف الموديل وحالات الأهلية القانونية (١٨–٢٠)",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("model");
                        resetToTab("model_account");
                      },
                    },
                  ],
                },
                {
                  sec: "٧. Professional Collaborations — شبكة التعاونات والحقوق",
                  items: [
                    {
                      label: "جلسة ٣ موديلز بـ ٣ اتفاقات مستقلة (٨ مسارات لكل موديل)",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        launchGuidedFlow("E");
                      },
                    },
                    {
                      label: "مصفوفة حقوق الصور الأربعة وإعادة اعتماد الإصدارات",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        launchGuidedFlow("F");
                      },
                    },
                  ],
                },
                {
                  sec: "٨. Subscription & Business Growth — الاشتراكات والتسعير التجريبي",
                  items: [
                    {
                      label: "مقارنة الباقات، التجربة، سجل مصادر العمولات، والترويج",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        launchGuidedFlow("G");
                      },
                    },
                  ],
                },
                {
                  sec: "٩. Trust, Verification & Safety — الثقة والبلاغات والالتماسات",
                  items: [
                    {
                      label: "متابعة البلاغات، تقييد الإعلانات المخالفة، والالتماسات",
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        switchRole("model");
                        pushScreen({ name: "moderation_center" });
                      },
                    },
                  ],
                },
                {
                  sec: "١٠. Interactive User Flows — المسارات التسعة A إلى I",
                  items: (["A", "B", "C", "D", "E", "F", "G", "H", "I"] as GuidedFlowId[]).map(
                    (fid) => ({
                      label: `تشغيل المسار التفاعلي Flow ${fid}`,
                      go: () => {
                        setArchitectureInventoryOpen(false);
                        launchGuidedFlow(fid);
                      },
                    }),
                  ),
                },
              ].map((group) => (
                <div
                  key={group.sec}
                  className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-2"
                >
                  <h4 className="text-[12.5px] font-semibold text-[#2B2028]">{group.sec}</h4>
                  <div className="space-y-1.5">
                    {group.items.map((it, i) => (
                      <button
                        key={i}
                        type="button"
                        onClick={it.go}
                        className="w-full p-2.5 rounded-xl bg-[#F7F3EF] text-right text-[11.5px] font-medium text-[#262124] flex items-center justify-between hover:border-[#AA8065] border border-transparent"
                      >
                        <span>{it.label}</span>
                        <ChevronLeft className="w-3.5 h-3.5 text-[#AA8065] shrink-0" />
                      </button>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          )}

          {(inventorySection === "all" || inventorySection === "changelog") && (
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5 text-[11.5px] text-[#262124] leading-relaxed">
              <h4 className="text-[13px] font-semibold text-[#2B2028]">
                ١١. UX Decisions & Change Log (تحديثات PRD v1.1 & Design v1.3)
              </h4>
              <p>
                • <strong>اكتشاف يقوده المعرض (Portfolio-Led Discovery):</strong> تحويل الرئيسية
                لإلهام بصري ومجموعات تحريرية، وإنشاء شاشة تفاصيل إطلالة كاملة تربط العمل بخدمته وفرعه،
                مع زر «عرض الخدمات» المحايد عند عدم وجود ربط مباشر.
              </p>
              <p>
                • <strong>نظام أعمال يومي للخبيرة (Business OS):</strong> إبراز «إضافة حجز خارجي»
                كإجراء رئيسي بدون عمولة، وعرض اليوم والأسبوع في التقويم الموحّد مع حجب الأوقات، وسجل
                عميلات (CRM) عملي بتفضيلات غير طبية.
              </p>
              <p>
                • <strong>إدارة متعددة الفروع بصلاحيات معزولة:</strong> إضافة محاكي أدوار (المالكة /
                مديرة الفرع / موظفة الحجوزات) يثبت منع تسرب بيانات الفروع واستقلال صلاحية التعاونات.
              </p>
              <p>
                • <strong>فصل إقرار السن عن الأهلية التعاقدية (١٨–٢٠):</strong> إضافة حالات الأهلية
                القابلة للضبط وعدم تسمية السيلفي إثبات عمر أو هوية حكومية، مع خطوات موافقة ومعالجة
                واضحة لـ «تم التحقق من الصورة».
              </p>
              <p>
                • <strong>الاشتراكات ومصادر العمولات كفرضيات قابلة للاختبار:</strong> إضافة شاشات
                الباقات بأسعار افتراضية قابلة للتعديل، سجل مصادر الحجوزات مع الاعتراض، وضمان عدم قفل
                الاتفاقات أو السجلات عند انتهاء التجربة.
              </p>
            </div>
          )}
        </div>
      </BottomSheet>
    </>
  );
};
