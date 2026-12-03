import React, { useState } from "react";
import {
  AlertCircle,
  Award,
  Check,
  CheckCircle2,
  CreditCard,
  Edit3,
  FileText,
  Info,
  LockOpen,
  Megaphone,
  ShieldCheck,
  Sparkles,
  TrendingUp,
} from "lucide-react";
import { usePrototype } from "../../store/PrototypeContext";
import { SubscriptionPlanId, SubscriptionState } from "../../types/prototype";
import {
  AppBar,
  BookingOriginBadge,
  BottomSheet,
  Button,
  ConfirmationDialog,
  EntitlementOriginBadge,
  formatEgp,
  PromotionalGrantStatusBadge,
  SegmentedTabs,
  Sparkle,
  SubscriptionStateBadge,
} from "../ui/DesignSystem";

export const SubscriptionAndGrowthScreen: React.FC<{
  initialTab?: "overview" | "compare" | "ledger" | "promotions";
}> = ({ initialTab = "overview" }) => {
  const {
    activeRole,
    brands,
    activeArtistBrandId,
    activeCenterBrandId,
    castings,
    portfolio,
    subscriptions,
    promotionalGrants,
    feeLedger,
    testPricing,
    updateTestPricing,
    setBrandSubscriptionState,
    simulateGrantExpiration,
    restoreDemoActiveGrant,
    toggleFeaturedPlacement,
    togglePromotedCasting,
    disputeFeeLedgerEntry,
    popScreen,
    pushScreen,
  } = usePrototype();

  const isCenter = activeRole === "beauty_center";
  const brandId = isCenter ? activeCenterBrandId : activeArtistBrandId;
  const brand = brands.find((b) => b.id === brandId) || brands[0];
  const sub = subscriptions.find((s) => s.brandId === brand.id) || subscriptions[0];
  const brandGrant = promotionalGrants.find(
    (g) => g.targetType === "BRAND" && g.targetId === brand.id,
  );
  const hasActiveGrant =
    brandGrant && (brandGrant.status === "ACTIVE" || brandGrant.status === "EXPIRING_SOON");

  const [tab, setTab] = useState<"overview" | "compare" | "ledger" | "promotions">(initialTab);
  const [editAssumptionsOpen, setEditAssumptionsOpen] = useState(false);
  const [upgradeExplainOpen, setUpgradeExplainOpen] = useState(false);
  const [cancelConfirmOpen, setCancelConfirmOpen] = useState(false);
  const [disputeEntryId, setDisputeEntryId] = useState<string | null>(null);
  const [disputeReason, setDisputeReason] = useState(
    "العميلة زارت البراند سابقاً أو حجزت عبر الرابط المباشر للبراند وليس من اكتشاف جديد.",
  );

  // Editable hypothesis inputs
  const [artistPriceDraft, setArtistPriceDraft] = useState(testPricing.artistProMonthlyEgp);
  const [centerPriceDraft, setCenterPriceDraft] = useState(testPricing.centerProMonthlyEgp);
  const [branchPriceDraft, setBranchPriceDraft] = useState(testPricing.extraBranchMonthlyEgp);
  const [featuredPriceDraft, setFeaturedPriceDraft] = useState(testPricing.featuredPlacementEgp);
  const [castingPromoDraft, setCastingPromoDraft] = useState(testPricing.promotedCastingEgp);

  const brandLedger = feeLedger.filter((f) => f.brandId === brand.id);
  const brandCastings = castings.filter((c) => c.brandId === brand.id);
  const brandLooks = portfolio.filter((p) => p.ownerType === "brand" && p.ownerId === brand.id);

  const targetProPlan: SubscriptionPlanId = isCenter ? "center_pro" : "artist_pro";

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title="إدارة الاشتراك ونمو الأعمال"
        subtitle={`${brand.name} • نموذج تجاري قابل للاختبار`}
        onBack={popScreen}
        trailing={
          <button
            type="button"
            onClick={() => setEditAssumptionsOpen(true)}
            className="px-2.5 py-1.5 rounded-xl bg-white border border-[#DFD2CB] text-[11px] font-medium text-[#2B2028] flex items-center gap-1"
          >
            <Edit3 className="w-3 h-3 text-[#AA8065]" /> تعديل الفرضيات
          </button>
        }
      />

      <div className="p-4 space-y-4">
        {/* Research Hypothesis & Play Billing Disclosure Banner */}
        <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/40 space-y-1.5">
          <div className="flex items-center justify-between gap-2">
            <span className="inline-flex items-center gap-1.5 text-[11.5px] font-semibold text-[#2B2028]">
              <Info className="w-3.5 h-3.5 text-[#AA8065]" />
              افتراضات تسعير بحثية للاختبار — ليست لائحة أسعار نهائية
            </span>
            <span className="px-2 py-0.5 rounded-full bg-white text-[10px] font-medium text-[#AA8065]">
              العميلة والموديل: مجاناً
            </span>
          </div>
          <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
            القيم المعروضة أدناه افتراضات قابلة للتعديل لاختبار القيمة مع المحترفات. لا يُجري هذا
            البروتوتايب أي خصم مالي حقيقي، ويخضع أي بيع رقمي مستقبلي لمراجعة سياسة Google Play
            Billing والضرائب المحلية.
          </p>
        </div>

        <SegmentedTabs
          value={tab}
          onChange={(v) => setTab(v as typeof tab)}
          options={[
            { id: "overview", label: "نظرة عامة" },
            { id: "compare", label: "الباقات" },
            { id: "ledger", label: "العمولات والفواتير" },
            { id: "promotions", label: "الترويج" },
          ]}
        />

        {/* TAB 1: SUBSCRIPTION OVERVIEW & LIFECYCLE STATES */}
        {tab === "overview" && (
          <div className="space-y-4">
            {/* Founding Professionals 90-Day Promotional Grant Card (PRD §14.2 / §33.2 / AT-59) */}
            {brandGrant && (
              <div className="relative p-4 rounded-3xl bg-[#2B2028] text-[#F7F3EF] space-y-3.5 shadow-[0_14px_34px_rgba(43,32,40,0.2)] overflow-hidden grain">
                <div className="absolute inset-0 light-bloom pointer-events-none opacity-70" />
                <div className="relative flex items-start justify-between gap-2 flex-wrap">
                  <div>
                    <span className="inline-flex items-center gap-1.5 text-[11px] font-semibold text-[#E8CDB8]">
                      <Sparkle className="w-3 h-3" animated />
                      منحة ترويجية مجانية • كود {brandGrant.code}
                    </span>
                    <h3 className="font-editorial text-[22px] font-bold mt-0.5 leading-snug">
                      {brandGrant.status === "EXPIRED" || brandGrant.status === "REVOKED"
                        ? "انتهت منحة برنامج المحترفين المؤسسين"
                        : "أهلًا بيكي في برنامج المحترفين المؤسسين"}
                    </h3>
                    {hasActiveGrant && (
                      <p className="text-[12.5px] text-[#DFD2CB] mt-0.5">
                        استمتعي بمزايا Pro مجانًا لمدة {brandGrant.durationDays} يوم
                      </p>
                    )}
                  </div>
                  <PromotionalGrantStatusBadge status={brandGrant.status} />
                </div>

                {hasActiveGrant ? (
                  <div className="relative space-y-3">
                    <div className="p-3 rounded-2xl bg-white/10 border border-white/15 space-y-1.5 text-[12px]">
                      <div className="flex items-center justify-between">
                        <span className="text-[#DFD2CB]">المدة المتبقية في المنحة المجانية:</span>
                        <strong className="text-[#E8CDB8] tabular-nums">
                          {brandGrant.daysRemaining} يوماً (تنتهي {brandGrant.endDateLabel})
                        </strong>
                      </div>
                      <div className="h-1.5 rounded-full bg-white/15 overflow-hidden">
                        <div
                          className="h-full bg-[#E8CDB8] rounded-full transition-all"
                          style={{
                            width: `${Math.min(100, Math.round((brandGrant.daysRemaining / brandGrant.durationDays) * 100))}%`,
                          }}
                        />
                      </div>
                    </div>

                    <div className="space-y-1.5">
                      <p className="text-[11.5px] font-semibold text-[#E8CDB8]">
                        الأدوات المتاحة لكِ خلال فترة المنحة:
                      </p>
                      <ul className="space-y-1 text-[11.5px] text-[#F7F3EF]/90">
                        {brandGrant.includedTools.map((tool, idx) => (
                          <li key={idx} className="flex items-start gap-1.5">
                            <CheckCircle2 className="w-3.5 h-3.5 text-[#E8CDB8] shrink-0 mt-0.5" />
                            <span>{tool}</span>
                          </li>
                        ))}
                      </ul>
                    </div>

                    <div className="p-3 rounded-2xl bg-black/25 border border-white/10 text-[11px] text-[#DFD2CB] leading-relaxed">
                      <strong className="text-white">
                        ماذا يحدث بعد انتهاء الـ {brandGrant.durationDays} يوماً؟
                      </strong>{" "}
                      تتوقف المنحة تلقائياً ويعود حسابكِ إلى الباقة الأساسية المجانية{" "}
                      <strong>دون أي خصم مالي تلقائي</strong> ودون فقدان أي حجز أو سجل عميلة (CRM)
                      أو اتفاق تعاون. يمكنكِ الترقية اختيارياً لاحقاً عند تفعيل الفوترة المعتمدة.
                    </div>

                    <div className="flex items-center gap-2 pt-1">
                      <Button
                        size="sm"
                        variant="outline"
                        className="!border-white/30 !text-white hover:!bg-white/10"
                        onClick={() => simulateGrantExpiration(brandGrant.id)}
                      >
                        محاكاة انتهاء الـ ٩٠ يوماً الآن (Flow 9)
                      </Button>
                    </div>
                  </div>
                ) : (
                  <div className="relative space-y-3">
                    <div className="p-3.5 rounded-2xl bg-white/10 border border-white/15 text-[12px] text-[#F7F3EF] space-y-1.5 leading-relaxed">
                      <p className="font-semibold text-[#E8CDB8]">
                        تم العودة للباقة الأساسية المجانية — لم يتم تحصيل أي مبالغ (٠ ج.م)
                      </p>
                      <p className="text-[11.5px] text-[#DFD2CB]">
                        جميع حجوزاتكِ الحالية والسابقة، وسجل العميلات (CRM)، واتفاقات الموديلز وحقوق
                        الصور وبلاغات السلامة مفتوحة ومتاحة بالكامل.
                      </p>
                    </div>
                    <div className="flex items-center gap-2">
                      <Button
                        size="sm"
                        variant="secondary"
                        onClick={() => restoreDemoActiveGrant(brandGrant.id)}
                      >
                        استعادة المنحة النشطة (٧٨ يوماً) للمعاينة
                      </Button>
                      <Button
                        size="sm"
                        variant="outline"
                        className="!border-white/30 !text-white"
                        onClick={() => setTab("compare")}
                      >
                        استعراض خيارات الباقات المستقبلية
                      </Button>
                    </div>
                  </div>
                )}
              </div>
            )}

            {/* Explicit Separation of Entitlement Origin (ADR-12: Trial vs Grant vs Paid) */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3.5">
              <div className="flex items-start justify-between gap-2 flex-wrap">
                <div>
                  <span className="text-[11px] font-medium text-[#AA8065]">
                    مصدر الاستحقاق الفعلي الحالي (Effective Entitlement)
                  </span>
                  <h2 className="text-[17px] font-semibold text-[#262124]">
                    {hasActiveGrant
                      ? brandGrant?.benefitTitle
                      : sub.planId === "free"
                        ? "الباقة الأساسية المجانية"
                        : sub.planId === "center_pro"
                          ? `Beauty Center Pro (+${sub.extraBranchesCount} فرع إضافي)`
                          : "Makeup Artist Pro"}
                  </h2>
                </div>
                {hasActiveGrant ? (
                  <EntitlementOriginBadge kind="PROMOTIONAL_GRANT" />
                ) : sub.state === "TRIAL_ACTIVE" ? (
                  <EntitlementOriginBadge kind="TRIAL" />
                ) : sub.state === "PRO_ACTIVE" ? (
                  <EntitlementOriginBadge kind="PAID_VERIFIED" />
                ) : (
                  <SubscriptionStateBadge state={sub.state} />
                )}
              </div>

              <div className="p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB]/70 text-[11px] text-[#6E6268] leading-relaxed">
                يفصل النظام محاسبياً وتقنياً بين <strong>١) الفترة التجريبية (Trial)</strong>، و
                <strong>٢) المنحة الترويجية المجانية (Promotional Grant — ٠ ج.م)</strong>، و
                <strong>٣) الاشتراك التجاري المدفوع الموثق</strong>؛ فلا تُحتسب المنحة المجانية كدفعة
                مالية أبداً.
              </div>

              {sub.state === "TRIAL_ACTIVE" && (
                <div className="p-3 rounded-xl bg-[#F7F3EF] text-[12px] text-[#262124] flex items-center justify-between">
                  <span>متبقي {sub.trialDaysLeft} يوماً في فترتكِ التجريبية المجانية</span>
                  <span className="text-[#AA8065] font-semibold">بدون تحصيل تلقائي صامت</span>
                </div>
              )}

              {sub.state === "BILLING_PENDING" && (
                <div className="p-3.5 rounded-xl bg-[#FAF1E4] border border-[#94601E]/30 text-[12px] text-[#94601E] space-y-1.5">
                  <p className="font-semibold flex items-center gap-1.5">
                    <AlertCircle className="w-4 h-4 shrink-0" />
                    عملية الفوترة معلّقة أو تعذّر التحقق من الإيصال الرقمي
                  </p>
                  <p className="text-[#262124] leading-relaxed">
                    لا يتم تفعيل امتيازات الخطة المدفوعة عبر تأكيد الواجهة وحده؛ يلزم إيصال موثق من
                    موفر الفوترة على الخادم. حجوزاتكِ وتقويمك الأساسي يعملان بشكل طبيعي.
                  </p>
                </div>
              )}

              {sub.state === "TRIAL_EXPIRED" && (
                <div className="p-3.5 rounded-xl bg-[#E9F3EE] border border-[#2C6650]/25 text-[12px] text-[#262124] space-y-2">
                  <p className="font-semibold text-[#2C6650] flex items-center gap-1.5">
                    <LockOpen className="w-4 h-4 shrink-0" />
                    ضمان عدم حجب البيانات الأساسية عند انتهاء الاشتراك:
                  </p>
                  <ul className="space-y-1 text-[11.5px] text-[#6E6268]">
                    <li>• جميع حجوزاتكِ الحالية وتقويم المواعيد متاحة بالكامل.</li>
                    <li>• جميع سجلات اتفاقات الموديلز وحقوق الصور التاريخية مفتوحة للمراجعة.</li>
                    <li>• بلاغات السلامة وسجل العميلات (CRM) لا تُقفل خلف جدار دفع أبداً.</li>
                  </ul>
                </div>
              )}

              <div className="grid grid-cols-2 gap-2 pt-1">
                <Button size="sm" onClick={() => setTab("compare")}>
                  مقارنة الباقات والترقية
                </Button>
                {sub.state === "PRO_ACTIVE" || sub.state === "TRIAL_ACTIVE" ? (
                  <Button
                    size="sm"
                    variant="destructive"
                    onClick={() => setCancelConfirmOpen(true)}
                  >
                    إلغاء التجديد
                  </Button>
                ) : (
                  <Button size="sm" variant="outline" onClick={() => setUpgradeExplainOpen(true)}>
                    مزايا الترقية
                  </Button>
                )}
              </div>
            </div>

            {/* Prototype Lifecycle Simulator Controls (Flow G!) */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
              <p className="text-[12px] font-semibold text-[#2B2028]">
                محاكي حالات الاشتراك والفوترة للاختبار (Flow G):
              </p>
              <div className="flex flex-wrap gap-1.5">
                {(
                  [
                    { state: "FREE", label: "الباقة المجانية" },
                    { state: "TRIAL_ACTIVE", label: "فترة تجريبية نشطة" },
                    { state: "PRO_ACTIVE", label: "اشتراك Pro نشط" },
                    { state: "BILLING_PENDING", label: "فشل / تعليق الدفع" },
                    { state: "CANCEL_SCHEDULED", label: "إلغاء مجدول" },
                    { state: "TRIAL_EXPIRED", label: "انتهاء التجربة (حفظ البيانات)" },
                  ] as { state: SubscriptionState; label: string }[]
                ).map((item) => (
                  <button
                    key={item.state}
                    type="button"
                    onClick={() =>
                      setBrandSubscriptionState(
                        brand.id,
                        item.state === "FREE" ? "free" : targetProPlan,
                        item.state,
                      )
                    }
                    className={`px-2.5 py-1.5 rounded-xl text-[11px] font-medium border transition ${
                      sub.state === item.state
                        ? "bg-[#2B2028] text-white border-[#2B2028]"
                        : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                    }`}
                  >
                    {item.label}
                  </button>
                ))}
              </div>
            </div>

            {/* Billing History */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-[14.5px] font-semibold text-[#262124]">سجل الفوترة والاشتراك</h3>
                <FileText className="w-4 h-4 text-[#AA8065]" />
              </div>
              {sub.billingHistory.map((inv) => (
                <div
                  key={inv.id}
                  className="p-3 rounded-xl bg-[#F7F3EF] flex items-center justify-between gap-3 text-[12px]"
                >
                  <div className="space-y-0.5">
                    <p className="font-medium text-[#262124]">{inv.description}</p>
                    <p className="text-[11px] text-[#6E6268]">{inv.dateLabel}</p>
                  </div>
                  <div className="text-left shrink-0">
                    <p className="font-bold text-[#2B2028] tabular-nums">
                      {formatEgp(inv.amountEgp)}
                    </p>
                    <span className="text-[10px] text-[#AA8065]">
                      {inv.status === "TRIAL_NO_CHARGE"
                        ? "فترة تجريبية"
                        : inv.status === "PENDING_VERIFICATION"
                          ? "قيد التحقق"
                          : "سجل اختباري"}
                    </span>
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* TAB 2: COMPARE PLANS, TRIAL & UPGRADE */}
        {tab === "compare" && (
          <div className="space-y-3.5">
            {/* Free Plan */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-start justify-between">
                <div>
                  <span className="text-[11px] text-[#6E6268]">للبداية السريعة</span>
                  <h3 className="text-[15.5px] font-semibold text-[#262124]">
                    الباقة الأساسية المجانية
                  </h3>
                </div>
                <p className="text-[16px] font-bold text-[#2B2028]">مجاناً</p>
              </div>
              <ul className="space-y-1.5 text-[12px] text-[#6E6268]">
                <li className="flex items-center gap-2">
                  <Check className="w-3.5 h-3.5 text-[#2C6650]" />
                  ملف براند منشور وخدمات قابلة للحجز
                </li>
                <li className="flex items-center gap-2">
                  <Check className="w-3.5 h-3.5 text-[#2C6650]" />
                  تقويم موحّد وإدخال حجوزات خارجية يدوية بدون عمولة
                </li>
                <li className="flex items-center gap-2">
                  <Check className="w-3.5 h-3.5 text-[#2C6650]" />
                  وصول كامل لسجل الاتفاقات وبلاغات السلامة
                </li>
              </ul>
            </div>

            {/* Makeup Artist Pro Plan */}
            <div className="p-4 rounded-2xl bg-white border-2 border-[#2B2028] space-y-3 shadow-xs">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <span className="px-2 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[10.5px] font-semibold">
                    فرضية بحثية: ٢٩٩ – ٣٩٩ ج.م
                  </span>
                  <h3 className="text-[16px] font-semibold text-[#262124] mt-1">
                    Makeup Artist Pro
                  </h3>
                </div>
                <div className="text-left">
                  <p className="text-[17px] font-bold text-[#2B2028] tabular-nums">
                    {formatEgp(testPricing.artistProMonthlyEgp)}
                  </p>
                  <p className="text-[10.5px] text-[#6E6268]">شهرياً (سعر اختباري)</p>
                </div>
              </div>
              <ul className="space-y-1.5 text-[12px] text-[#262124]">
                <li className="flex items-center gap-2">
                  <CheckCircle2 className="w-3.5 h-3.5 text-[#2C6650]" />
                  معرض أعمال موسع بربط غير محدود بالخدمات القابلة للحجز
                </li>
                <li className="flex items-center gap-2">
                  <CheckCircle2 className="w-3.5 h-3.5 text-[#2C6650]" />
                  سجل عميلات (CRM) كامل مع تفضيلات العميلة وتنبيهات العودة
                </li>
                <li className="flex items-center gap-2">
                  <CheckCircle2 className="w-3.5 h-3.5 text-[#2C6650]" />
                  جلسات Casting متعددة الموديلز ومؤشرات تفاعل المعرض
                </li>
              </ul>
              <div className="grid grid-cols-2 gap-2 pt-1">
                <Button
                  size="sm"
                  onClick={() => setBrandSubscriptionState(brand.id, "artist_pro", "TRIAL_ACTIVE")}
                >
                  ابدئي تجربة ١٤ يوماً
                </Button>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() =>
                    setBrandSubscriptionState(brand.id, "artist_pro", "BILLING_PENDING")
                  }
                >
                  طلب ترقية (اختباري)
                </Button>
              </div>
            </div>

            {/* Beauty Center Pro + Additional Branch */}
            <div className="p-4 rounded-2xl bg-white border border-[#AA8065] space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <span className="px-2 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[10.5px] font-semibold">
                    فرضية بحثية: ٥٩٩ – ٨٩٩ ج.م
                  </span>
                  <h3 className="text-[16px] font-semibold text-[#262124] mt-1">
                    Beauty Center Pro (متعدد الفروع)
                  </h3>
                </div>
                <div className="text-left">
                  <p className="text-[17px] font-bold text-[#2B2028] tabular-nums">
                    {formatEgp(testPricing.centerProMonthlyEgp)}
                  </p>
                  <p className="text-[10.5px] text-[#6E6268]">
                    + {formatEgp(testPricing.extraBranchMonthlyEgp)} لكل فرع إضافي
                  </p>
                </div>
              </div>
              <ul className="space-y-1.5 text-[12px] text-[#262124]">
                <li className="flex items-center gap-2">
                  <CheckCircle2 className="w-3.5 h-3.5 text-[#AA8065]" />
                  إدارة فروع مستقلة بالتسعير والسعة وساعات العمل
                </li>
                <li className="flex items-center gap-2">
                  <CheckCircle2 className="w-3.5 h-3.5 text-[#AA8065]" />
                  صلاحيات دقيقة لمديرات الفروع وفريق الحجوزات والتعاونات
                </li>
                <li className="flex items-center gap-2">
                  <CheckCircle2 className="w-3.5 h-3.5 text-[#AA8065]" />
                  منع تعارض أجنحة الـ VIP وقاعات التصوير عبر الفروع
                </li>
              </ul>
              <div className="grid grid-cols-2 gap-2 pt-1">
                <Button
                  size="sm"
                  variant="secondary"
                  onClick={() => setBrandSubscriptionState(brand.id, "center_pro", "TRIAL_ACTIVE")}
                >
                  تجربة باقة السنتر
                </Button>
                <Button size="sm" variant="outline" onClick={() => setUpgradeExplainOpen(true)}>
                  سياسة الفوترة الرقمية
                </Button>
              </div>
            </div>
          </div>
        )}

        {/* TAB 3: TRANSPARENT BOOKING ORIGIN ATTRIBUTION & FEE LEDGER */}
        {tab === "ledger" && (
          <div className="space-y-4">
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
              <h3 className="text-[14.5px] font-semibold text-[#262124]">
                شفافية مصادر الحجوزات والعمولات (Attribution Ledger)
              </h3>
              <p className="text-[12px] text-[#6E6268] leading-relaxed">
                لا تفترض المنصة عمولة على كل موعد في تقويمكِ: الحجوزات الخارجية من واتساب/الهاتف،
                وروابط مشاركة البراند، والعميلات العائدات تُسجل بـ{" "}
                <strong className="text-[#2C6650]">٠ ج.م عمولة</strong>. تُحتسب فرضية العمولة
                المنخفضة ({testPricing.marketplaceTakeRatePct}٪) فقط عند اكتساب عميلة جديدة عبر
                اكتشاف المنصة، مع حق الاعتراض الكامل.
              </p>
            </div>

            <div className="space-y-3">
              {brandLedger.map((entry) => (
                <div
                  key={entry.id}
                  className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5"
                >
                  <div className="flex items-start justify-between gap-2 flex-wrap">
                    <div>
                      <span className="text-[11px] font-semibold text-[#AA8065] tabular-nums">
                        {entry.bookingCode} • {entry.dateLabel}
                      </span>
                      <h4 className="text-[14px] font-semibold text-[#262124]">
                        {entry.clientName}
                      </h4>
                    </div>
                    <BookingOriginBadge origin={entry.originSource} />
                  </div>

                  <div className="p-2.5 rounded-xl bg-[#F7F3EF] flex items-center justify-between text-[12px]">
                    <span className="text-[#6E6268]">
                      قيمة الخدمة الخارجية:{" "}
                      <strong className="text-[#262124] tabular-nums">
                        {formatEgp(entry.bookingTotalEgp)}
                      </strong>
                    </span>
                    <span className="font-bold text-[#2B2028] tabular-nums">
                      رسم المنصة:{" "}
                      {entry.feeEgp === 0 ? (
                        <span className="text-[#2C6650]">٠ ج.م (معفى)</span>
                      ) : (
                        formatEgp(entry.feeEgp)
                      )}
                    </span>
                  </div>

                  {entry.status === "DISPUTED" ? (
                    <div className="p-2.5 rounded-xl bg-[#FAF1E4] text-[#94601E] text-[11.5px]">
                      <strong>قيد مراجعة الاعتراض:</strong> {entry.disputeReason}
                    </div>
                  ) : (
                    entry.feeEgp > 0 && (
                      <div className="flex items-center justify-between pt-1">
                        <span className="text-[11px] text-[#6E6268]">
                          حالة التسوية: فرضية قابلة للمراجعة والاعتراض
                        </span>
                        <button
                          type="button"
                          onClick={() => setDisputeEntryId(entry.id)}
                          className="text-[11.5px] font-semibold text-[#AA8065] hover:underline"
                        >
                          اعتراض على المصدر
                        </button>
                      </div>
                    )
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {/* TAB 4: OPTIONAL PROMOTIONAL TOOLS & RESULTS */}
        {tab === "promotions" && (
          <div className="space-y-4">
            {/* Featured Placement Card */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <span className="inline-flex items-center gap-1 text-[11px] font-semibold text-[#AA8065]">
                    <Megaphone className="w-3.5 h-3.5" />
                    ترويج اختياري في الاستكشاف العام
                  </span>
                  <h3 className="text-[15px] font-semibold text-[#262124]">
                    Featured Placement — ظهور مميز بوسم شفاف
                  </h3>
                </div>
                <span className="text-[13px] font-bold text-[#2B2028] tabular-nums shrink-0">
                  {formatEgp(testPricing.featuredPlacementEgp)}
                </span>
              </div>
              <p className="text-[12px] text-[#6E6268] leading-relaxed">
                يظهر ملفكِ ضمن البطاقات المميزة في الاستكشاف مع شارة إفصاح واضحة «مُروَّج». لا نسمح إطلاقاً
                بظهور إعلانات داخل صفحات البراندات المنافسة.
              </p>

              {/* Live Promoted Listing Preview */}
              <div className="p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2">
                <p className="text-[11px] font-semibold text-[#6E6268]">معاينة البطاقة للعميلة:</p>
                <div className="flex items-center gap-3">
                  <img
                    src={brand.coverUrl}
                    alt={brand.name}
                    className="w-16 h-16 rounded-xl object-cover shrink-0"
                  />
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-1.5">
                      <span className="px-2 py-0.5 rounded-full bg-[#AA8065] text-white text-[9.5px] font-medium">
                        مُروَّج
                      </span>
                      <span className="text-[13px] font-semibold text-[#262124] truncate">
                        {brand.name}
                      </span>
                    </div>
                    <p className="text-[11px] text-[#6E6268] truncate">
                      {brand.primaryDistrict} • {brand.priceRangeLabel}
                    </p>
                  </div>
                </div>
              </div>

              <div className="flex items-center gap-2">
                <Button
                  size="sm"
                  fullWidth
                  variant={sub.featuredPlacementActive ? "outline" : "primary"}
                  onClick={() => toggleFeaturedPlacement(brand.id)}
                >
                  {sub.featuredPlacementActive
                    ? "إيقاف الترويج المميز التجريبي"
                    : "تفعيل معاينة الترويج المميز"}
                </Button>
              </div>
            </div>

            {/* Honest Activity Results (Zero guaranteed earnings!) */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-[14.5px] font-semibold text-[#262124]">
                  نتائج التفاعل الفعلية (بدون وعود أرباح مضمونة)
                </h3>
                <TrendingUp className="w-4 h-4 text-[#2C6650]" />
              </div>
              <div className="grid grid-cols-3 gap-2 text-center">
                <div className="p-2.5 rounded-xl bg-[#F7F3EF]">
                  <p className="text-[16px] font-bold text-[#2B2028] tabular-nums">
                    {brandLooks
                      .reduce((s, l) => s + (l.viewsCount || 0), 0)
                      .toLocaleString("ar-EG")}
                  </p>
                  <p className="text-[10.5px] text-[#6E6268]">مشاهدة إطلالة</p>
                </div>
                <div className="p-2.5 rounded-xl bg-[#F7F3EF]">
                  <p className="text-[16px] font-bold text-[#AA8065] tabular-nums">
                    {brandLooks
                      .reduce((s, l) => s + (l.savesCount || 0), 0)
                      .toLocaleString("ar-EG")}
                  </p>
                  <p className="text-[10.5px] text-[#6E6268]">حفظ في المفضلة</p>
                </div>
                <div className="p-2.5 rounded-xl bg-[#F7F3EF]">
                  <p className="text-[16px] font-bold text-[#2C6650] tabular-nums">
                    {brandLooks
                      .reduce((s, l) => s + (l.bookingIntentsCount || 0), 0)
                      .toLocaleString("ar-EG")}
                  </p>
                  <p className="text-[10.5px] text-[#6E6268]">بدء خطوة حجز</p>
                </div>
              </div>
              <p className="text-[11px] text-[#6E6268]">
                تعكس هذه المؤشرات نشاط التصفح الفعلي لأعمالكِ فقط ولا تمثل التزاماً بعدد حجوزات أو عائد
                مالي مضمون.
              </p>
            </div>

            {/* Promoted Casting Tool */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <span className="text-[11px] font-semibold text-[#B88489]">
                    للبراندات المجتازة لبوابة الثقة فقط
                  </span>
                  <h3 className="text-[14.5px] font-semibold text-[#262124]">
                    ترويج فرص الـ Casting المهنية
                  </h3>
                </div>
                <span className="text-[13px] font-bold text-[#2B2028] tabular-nums">
                  {formatEgp(testPricing.promotedCastingEgp)}
                </span>
              </div>
              {brandCastings.length === 0 ? (
                <Button
                  size="sm"
                  variant="outline"
                  fullWidth
                  onClick={() => pushScreen({ name: "collab_create_casting" })}
                >
                  أنشئي فرصة Casting أولاً
                </Button>
              ) : (
                brandCastings.map((cast) => (
                  <div
                    key={cast.id}
                    className="p-3 rounded-xl bg-[#F7F3EF] flex items-center justify-between gap-2"
                  >
                    <div className="min-w-0">
                      <p className="text-[12.5px] font-semibold text-[#262124] truncate">
                        {cast.title}
                      </p>
                      <p className="text-[11px] text-[#6E6268]">{cast.dateLabel}</p>
                    </div>
                    <Button
                      size="sm"
                      variant={cast.isPromoted ? "outline" : "secondary"}
                      onClick={() => togglePromotedCasting(brand.id, cast.id)}
                    >
                      {cast.isPromoted ? "مُروَّجة حالياً" : "ترويج الفرصة"}
                    </Button>
                  </div>
                ))
              )}
            </div>
          </div>
        )}
      </div>

      {/* Editable Research Pricing Assumptions Sheet */}
      <BottomSheet
        open={editAssumptionsOpen}
        onClose={() => setEditAssumptionsOpen(false)}
        title="تعديل افتراضات التسعير البحثية"
        subtitle="اختبري حساسية السعر ضمن النطاقات المقترحة في دراسة السوق المصري"
      >
        <div className="space-y-3">
          <div className="grid grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <label className="text-[11.5px] font-medium">Artist Pro (٢٩٩–٣٩٩ ج.م)</label>
              <input
                type="number"
                value={artistPriceDraft}
                onChange={(e) => setArtistPriceDraft(Number(e.target.value))}
                className="w-full min-h-[42px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
            <div className="space-y-1">
              <label className="text-[11.5px] font-medium">Center Pro (٥٩٩–٨٩٩ ج.م)</label>
              <input
                type="number"
                value={centerPriceDraft}
                onChange={(e) => setCenterPriceDraft(Number(e.target.value))}
                className="w-full min-h-[42px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
            <div className="space-y-1">
              <label className="text-[11.5px] font-medium">فرع إضافي (١٤٩–٢٤٩ ج.م)</label>
              <input
                type="number"
                value={branchPriceDraft}
                onChange={(e) => setBranchPriceDraft(Number(e.target.value))}
                className="w-full min-h-[42px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
            <div className="space-y-1">
              <label className="text-[11.5px] font-medium">ظهور مميز (٤٩–١٩٩ ج.م)</label>
              <input
                type="number"
                value={featuredPriceDraft}
                onChange={(e) => setFeaturedPriceDraft(Number(e.target.value))}
                className="w-full min-h-[42px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
          </div>
          <div className="space-y-1">
            <label className="text-[11.5px] font-medium">ترويج Casting (٤٩–٩٩ ج.م)</label>
            <input
              type="number"
              value={castingPromoDraft}
              onChange={(e) => setCastingPromoDraft(Number(e.target.value))}
              className="w-full min-h-[42px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
            />
          </div>
          <Button
            fullWidth
            onClick={() => {
              updateTestPricing({
                artistProMonthlyEgp: artistPriceDraft,
                centerProMonthlyEgp: centerPriceDraft,
                extraBranchMonthlyEgp: branchPriceDraft,
                featuredPlacementEgp: featuredPriceDraft,
                promotedCastingEgp: castingPromoDraft,
              });
              setEditAssumptionsOpen(false);
            }}
          >
            حفظ وتحديث الأسعار الاختبارية
          </Button>
        </div>
      </BottomSheet>

      {/* Feature Upgrade & Play Billing Policy Sheet */}
      <BottomSheet
        open={upgradeExplainOpen}
        onClose={() => setUpgradeExplainOpen(false)}
        title="توضيح الترقية وسياسة الفوترة الرقمية"
      >
        <div className="space-y-3 text-[12.5px] text-[#262124] leading-relaxed">
          <div className="p-3.5 rounded-xl bg-[#F7F3EF] space-y-2">
            <p className="font-semibold text-[#2B2028] flex items-center gap-1.5">
              <CreditCard className="w-4 h-4 text-[#AA8065]" />
              فصل تام بين خدمات التجميل والاشتراكات الرقمية:
            </p>
            <p className="text-[#6E6268]">
              ١. مدفوعات خدمات التجميل وعربون العميلات ومستحقات الموديلز تتم خارج التطبيق مباشرة بين
              الأطراف في الإصدار الأول.
            </p>
            <p className="text-[#6E6268]">
              ٢. أي بيع فعلي لاشتراكات البراندات أو أدوات الترويج الرقمية داخل تطبيق Android يخضع
              لمتطلبات Google Play Billing ومراجعة الفواتير الضريبية قبل الإطلاق التجاري.
            </p>
          </div>
          <Button fullWidth onClick={() => setUpgradeExplainOpen(false)}>
            فهمت، العودة للباقات
          </Button>
        </div>
      </BottomSheet>

      {/* Fee Attribution Dispute Sheet */}
      <BottomSheet
        open={disputeEntryId !== null}
        onClose={() => setDisputeEntryId(null)}
        title="تقديم اعتراض على احتساب رسم اكتساب"
        subtitle="يُراجع سجل الإحالة (Attribution) ولا يُعدّل الحجز نفسه"
      >
        <div className="space-y-3.5">
          <textarea
            rows={3}
            value={disputeReason}
            onChange={(e) => setDisputeReason(e.target.value)}
            className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              if (disputeEntryId) disputeFeeLedgerEntry(disputeEntryId, disputeReason);
              setDisputeEntryId(null);
            }}
          >
            إرسال الاعتراض للمراجعة
          </Button>
        </div>
      </BottomSheet>

      {/* Cancel Subscription Confirmation */}
      <ConfirmationDialog
        open={cancelConfirmOpen}
        onClose={() => setCancelConfirmOpen(false)}
        title="تأكيد إلغاء التجديد التلقائي"
        description="سيتم إيقاف التجديد للدورة القادمة، مع ضمان بقاء جميع حجوزاتكِ واتفاقات الموديلز وسجل العميلات وبلاغات السلامة متاحة دون أي حجب."
        confirmLabel="تأكيد إلغاء التجديد"
        onConfirm={() => setBrandSubscriptionState(brand.id, sub.planId, "CANCEL_SCHEDULED")}
      />
    </div>
  );
};
