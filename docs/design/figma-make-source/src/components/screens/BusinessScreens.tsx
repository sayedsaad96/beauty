import React, { useState } from "react";
import {
  Ban,
  BarChart3,
  Building2,
  Calendar,
  ChevronLeft,
  Clock,
  CreditCard,
  Edit3,
  Eye,
  HelpCircle,
  Image as ImageIcon,
  Lock,
  MapPin,
  MessageCircle,
  PhoneCall,
  Plus,
  RefreshCw,
  Share2,
  Shield,
  ShieldCheck,
  Sparkles,
  TrendingUp,
  UserPlus,
  Users,
} from "lucide-react";
import { normalizeArabic, usePrototype } from "../../store/PrototypeContext";
import { BusinessStaffPersona, ServiceCategory, ServiceItem } from "../../types/prototype";
import {
  AppBar,
  AuthExpiredStateView,
  BookingOriginBadge,
  BookingStatusBadge,
  BottomSheet,
  Button,
  EmptyStateView,
  EntitlementOriginBadge,
  ErrorStateView,
  FilterChip,
  formatEgp,
  LoadingSkeletonView,
  OfflineNetworkBanner,
  PromotionalGrantStatusBadge,
  RestrictedAccessView,
  SearchField,
  SectionHeading,
  SegmentedTabs,
  Sparkle,
  SubscriptionStateBadge,
} from "../ui/DesignSystem";

function useActiveBusinessBrand() {
  const {
    activeRole,
    brands,
    activeArtistBrandId,
    activeCenterBrandId,
    selectedCenterBranchId,
    setSelectedCenterBranchId,
    centerStaffPersona,
    setCenterStaffPersona,
  } = usePrototype();

  const isCenter = activeRole === "beauty_center";
  const brandId = isCenter ? activeCenterBrandId : activeArtistBrandId;
  const brand = brands.find((b) => b.id === brandId) || brands[0];
  const activeBranch =
    brand.branches.find((br) => br.id === selectedCenterBranchId) || brand.branches[0];

  // RBAC permissions simulation for Beauty Center
  const effectivePersona: BusinessStaffPersona = isCenter ? centerStaffPersona : "owner";
  const allowedBranchId =
    effectivePersona === "branch_manager"
      ? "br-layali-zayed"
      : effectivePersona === "authorized_staff"
        ? "br-layali-korba"
        : null;

  const isBranchAuthorized = !allowedBranchId || activeBranch.id === allowedBranchId;
  const canEditPricing = effectivePersona === "owner";
  const canVerifyDeposits = effectivePersona !== "authorized_staff";
  const canManageCollabs = effectivePersona === "owner";

  return {
    isCenter,
    brand,
    activeBranch,
    selectedBranchId: isCenter ? activeBranch.id : brand.branches[0].id,
    setSelectedCenterBranchId,
    effectivePersona,
    setCenterStaffPersona,
    allowedBranchId,
    isBranchAuthorized,
    canEditPricing,
    canVerifyDeposits,
    canManageCollabs,
  };
}

export const ActiveBranchBanner: React.FC = () => {
  const { showToast } = usePrototype();
  const {
    isCenter,
    brand,
    activeBranch,
    setSelectedCenterBranchId,
    effectivePersona,
    setCenterStaffPersona,
    allowedBranchId,
  } = useActiveBusinessBrand();

  if (!isCenter) return null;

  return (
    <div className="px-4 py-2.5 bg-[#2B2028] text-[#F7F3EF] space-y-2.5">
      <div className="flex items-center justify-between text-[11px]">
        <span className="text-[#DFD2CB] flex items-center gap-1.5">
          <Building2 className="w-3.5 h-3.5 text-[#AA8065]" />
          الفرع النشط وصلاحية المستخدمة:
        </span>
        <span className="text-[#AA8065] font-medium">{brand.branches.length} فروع</span>
      </div>

      {/* Branch Selector */}
      <div className="flex gap-1.5 overflow-x-auto no-scrollbar">
        {brand.branches.map((br) => {
          const active = br.id === activeBranch.id;
          const locked = Boolean(allowedBranchId && br.id !== allowedBranchId);
          return (
            <button
              key={br.id}
              type="button"
              onClick={() => setSelectedCenterBranchId(br.id)}
              className={`shrink-0 px-3 py-1.5 rounded-full text-[11px] font-medium transition flex items-center gap-1 ${
                active
                  ? "bg-[#AA8065] text-white"
                  : locked
                    ? "bg-white/5 text-[#DFD2CB]/60 border border-white/10"
                    : "bg-white/10 text-[#DFD2CB] hover:bg-white/20"
              }`}
            >
              {locked && <Lock className="w-3 h-3" />}
              {br.district}
            </button>
          );
        })}
      </div>

      {/* Staff Role Persona Simulator (Owner / Branch Manager / Authorized Staff) */}
      <div className="pt-1.5 border-t border-white/10 flex items-center justify-between gap-1.5 text-[10.5px]">
        <span className="text-[#DFD2CB]/80 shrink-0">عرض بصلاحية:</span>
        <div className="flex items-center gap-1 overflow-x-auto no-scrollbar">
          {(
            [
              { id: "owner", label: "المالكة (كل الفروع)", defaultBr: "br-layali-tagamoa" },
              { id: "branch_manager", label: "مديرة فرع زايد", defaultBr: "br-layali-zayed" },
              {
                id: "authorized_staff",
                label: "موظفة حجوزات الكوربة",
                defaultBr: "br-layali-korba",
              },
            ] as const
          ).map((p) => (
            <button
              key={p.id}
              type="button"
              onClick={() => {
                setCenterStaffPersona(p.id);
                setSelectedCenterBranchId(p.defaultBr);
                showToast(`تم التبديل لعرض صلاحيات: ${p.label}`, "plum");
              }}
              className={`shrink-0 px-2 py-1 rounded-lg transition ${
                effectivePersona === p.id
                  ? "bg-white text-[#2B2028] font-semibold"
                  : "bg-white/10 text-[#DFD2CB]"
              }`}
            >
              {p.label}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
};

// 1. Professional Dashboard — Makeup Artist Daily Business OS & Multi-Branch Beauty Center Overview
export const BusinessDashboardScreen: React.FC = () => {
  const {
    activeRole,
    bookings,
    sessions,
    services,
    portfolio,
    crmClients,
    applications,
    subscriptions,
    promotionalGrants,
    notifications,
    uiMode,
    setUiMode,
    setOnboardingStage,
    pushScreen,
    resetToTab,
    setRoleSwitcherOpen,
    approveBookingByBusiness,
    confirmDepositByBusiness,
    addManualExternalBooking,
    showToast,
  } = usePrototype();

  const {
    isCenter,
    brand,
    activeBranch,
    setSelectedCenterBranchId,
    effectivePersona,
    setCenterStaffPersona,
    isBranchAuthorized,
    canVerifyDeposits,
  } = useActiveBusinessBrand();

  const [manualModalOpen, setManualModalOpen] = useState(false);
  const [manualClientName, setManualClientName] = useState("");
  const [manualClientPhone, setManualClientPhone] = useState("");
  const [manualServiceId, setManualServiceId] = useState("");
  const [manualDateLabel, setManualDateLabel] = useState("الأربعاء ١٨ نوفمبر ٢٠٢٦");
  const [manualTimeSlot, setManualTimeSlot] = useState("٠٥:٠٠ م");

  if (uiMode === "loading")
    return <LoadingSkeletonView label="جاري تحضير لوحة إدارة الأعمال والمواعيد..." />;
  if (uiMode === "error") return <ErrorStateView onRetry={() => setUiMode("normal")} />;
  if (uiMode === "auth_expired") {
    return (
      <AuthExpiredStateView
        onReauthenticate={() => {
          setUiMode("normal");
          setOnboardingStage("phone_otp");
        }}
        onDismiss={() => setUiMode("normal")}
      />
    );
  }

  const TODAY_LABEL = "الأربعاء ١٨ نوفمبر ٢٠٢٦";

  const brandBookings = bookings.filter(
    (b) => b.brandId === brand.id && (!isCenter || b.branchId === activeBranch.id),
  );
  const allBrandBookings = bookings.filter((b) => b.brandId === brand.id);
  const todaysAppointments = brandBookings.filter(
    (b) =>
      b.dateLabel === TODAY_LABEL &&
      ["CONFIRMED", "AWAITING_DEPOSIT", "REQUESTED"].includes(b.status),
  );
  const pendingRequests = brandBookings.filter((b) => b.status === "REQUESTED");
  const depositReviewNeeded = brandBookings.filter(
    (b) => b.status === "AWAITING_DEPOSIT" && b.depositStatus === "MARKED_SENT",
  );
  const confirmedUpcoming = brandBookings.filter((b) => b.status === "CONFIRMED");
  const manualExternalBookings = brandBookings.filter((b) => b.source === "external_manual");
  const platformAttributedBookings = brandBookings.filter((b) => b.source === "in_app");

  const brandSessions = sessions.filter(
    (s) => s.brandId === brand.id && (!isCenter || s.branchId === activeBranch.id),
  );
  const brandServices = services.filter((s) => s.brandId === brand.id && s.active);
  const brandLooks = portfolio.filter((p) => p.ownerType === "brand" && p.ownerId === brand.id);
  const brandCrm = crmClients.filter(
    (c) => c.brandId === brand.id && (!isCenter || !c.branchId || c.branchId === activeBranch.id),
  );
  const pendingCollabApps = applications.filter(
    (a) => a.status === "SUBMITTED" || a.status === "SHORTLISTED",
  );
  const brandSub = subscriptions.find((s) => s.brandId === brand.id);
  const brandPromoGrant = promotionalGrants.find(
    (g) => g.targetType === "BRAND" && g.targetId === brand.id,
  );
  const returningBookingsCount = brandBookings.filter(
    (b) => b.originSource === "RETURNING_CLIENT",
  ).length;

  const unreadNotifs = notifications.filter((n) => n.targetRole === activeRole && !n.read).length;

  return (
    <div className="pb-24">
      <AppBar
        title={brand.name}
        subtitle={
          isCenter ? `إدارة الفروع • ${activeBranch.district}` : "نظام الأعمال اليومي لخبيرة المكياج"
        }
        roleBadge={activeRole}
        onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
        unreadNotifications={unreadNotifs}
        onOpenNotifications={() => pushScreen({ name: "notifications_inbox" })}
      />
      <ActiveBranchBanner />
      {uiMode === "offline" && <OfflineNetworkBanner onReconnect={() => setUiMode("normal")} />}

      {!isBranchAuthorized ? (
        <RestrictedAccessView
          title={`لا تملكين صلاحية عرض بيانات ${activeBranch.name}`}
          description="عزل فروع البيوتي سنتر نشط: مديرة الفرع أو الموظفة المخولة تطّلع فقط على حجوزات وعميلات وتقويم الفرع المكلّفة به دون كشف بيانات الفروع الأخرى."
          primaryActionLabel="العودة للفرع المصرّح لي بإدارته"
          onPrimaryAction={() =>
            setSelectedCenterBranchId(
              effectivePersona === "branch_manager" ? "br-layali-zayed" : "br-layali-korba",
            )
          }
          secondaryActionLabel="التبديل لصلاحية المالكة (Owner)"
          onSecondaryAction={() => setCenterStaffPersona("owner")}
        />
      ) : uiMode === "empty" ? (
        <EmptyStateView
          title="لا توجد مواعيد مسجلة في هذا العرض بعد"
          description="ابدئي بإضافة حجز خارجي من واتساب أو الهاتف لتنظيم يومكِ فوراً دون انتظار حجوزات السوق."
          actionLabel="إضافة حجز خارجي الآن"
          onAction={() => {
            setUiMode("normal");
            setManualServiceId(brandServices[0]?.id || "");
            setManualModalOpen(true);
          }}
        />
      ) : (
        <div className="p-4 space-y-5">
          {/* Primary Daily OS Hero Card with Prominent «إضافة حجز خارجي» CTA */}
          <div className="relative p-4 rounded-3xl bg-[#2B2028] text-[#F7F3EF] space-y-3.5 shadow-[0_14px_34px_rgba(43,32,40,0.2)] overflow-hidden grain">
            <div className="absolute inset-0 light-bloom pointer-events-none opacity-65" />
            <div className="flex items-start justify-between gap-2">
              <div className="relative">
                <span className="text-[11px] text-[#E8CDB8] font-semibold inline-flex items-center gap-1.5">
                  <Sparkle className="w-2.5 h-2.5" />
                  {TODAY_LABEL} • {activeBranch.district}
                </span>
                <h2 className="font-editorial text-[24px] font-bold mt-0.5">
                  مواعيد النهارده وإدارة يومكِ
                </h2>
              </div>
              <button
                type="button"
                onClick={() =>
                  showToast(
                    `تم نسخ رابط حجز براندكِ لمشاركته على إنستجرام وواتساب: app://beautystudio.eg/brand/${brand.slug}`,
                    "success",
                  )
                }
                className="relative px-2.5 py-1.5 rounded-full bg-white/15 border border-white/15 text-[11px] text-[#F7F3EF] flex items-center gap-1 shrink-0"
              >
                <Share2 className="w-3.5 h-3.5" /> رابط البراند
              </button>
            </div>

            <p className="relative text-[12px] text-[#DFD2CB] leading-relaxed">
              سجّلي حجوزات واتساب والهاتف في نفس التقويم لمنع تضارب المواعيد — مجاناً وبدون أي عمولة
              منصة أو إلزام العميلة بحساب.
            </p>

            <div className="relative grid grid-cols-2 gap-2.5">
              <Button
                variant="secondary"
                size="sm"
                icon={<PhoneCall className="w-4 h-4" />}
                onClick={() => {
                  setManualServiceId(brandServices[0]?.id || "");
                  setManualModalOpen(true);
                }}
              >
                إضافة حجز خارجي
              </Button>
              <Button
                variant="outline"
                size="sm"
                className="!border-white/25 !text-[#F7F3EF] hover:!bg-white/10"
                icon={<Calendar className="w-4 h-4" />}
                onClick={() => resetToTab("pro_calendar")}
              >
                التقويم الموحّد
              </Button>
            </div>
          </div>

          {/* Founding Professionals Promotional Pro Experience Card (Section 07 / FR-A16 / FR-A17) */}
          {brandPromoGrant && effectivePersona === "owner" && (
            <div
              onClick={() => pushScreen({ name: "pro_subscription", initialTab: "overview" })}
              className={`p-4 rounded-3xl border space-y-3 cursor-pointer card-lift ${
                brandPromoGrant.status === "EXPIRED" || brandPromoGrant.status === "REVOKED"
                  ? "bg-white border-[#DFD2CB]"
                  : "bg-[linear-gradient(135deg,#FBF8F5_0%,#F4ECE5_100%)] border-[#AA8065]/45"
              }`}
            >
              <div className="flex items-start justify-between gap-2 flex-wrap">
                <div>
                  <span className="inline-flex items-center gap-1.5 text-[11px] font-semibold text-[#AA8065]">
                    <Sparkle className="w-2.5 h-2.5" animated />
                    {brandPromoGrant.campaignName || "منحة ترويجية من الإدارة"}
                  </span>
                  <h3 className="font-editorial text-[19px] font-bold text-[#2B2028] mt-0.5">
                    {brandPromoGrant.status === "EXPIRED"
                      ? "انتهت فترة مزايا Pro الترويجية المجانية"
                      : "أهلًا بيكي في برنامج المحترفين المؤسسين"}
                  </h3>
                </div>
                <PromotionalGrantStatusBadge status={brandPromoGrant.status} />
              </div>

              {brandPromoGrant.status === "EXPIRED" || brandPromoGrant.status === "REVOKED" ? (
                <p className="text-[12px] text-[#262124] leading-relaxed">
                  عاد حسابكِ تلقائياً إلى <strong>الباقة الأساسية المجانية</strong> دون أي سحب مالي
                  تلقائي (٠ ج.م)، وما زالت كافة حجوزاتكِ وسجل العميلات (CRM) واتفاقات التعاون متاحة
                  بالكامل.
                </p>
              ) : (
                <>
                  <p className="text-[12.5px] font-medium text-[#262124]">
                    استمتعي بمزايا Pro مجانًا لمدة {brandPromoGrant.durationDays} يوم — متبقي{" "}
                    <strong className="text-[#2B2028] tabular-nums">
                      {brandPromoGrant.daysRemaining} يوماً
                    </strong>{" "}
                    (حتى {brandPromoGrant.endDateLabel}).
                  </p>
                  <div className="h-1.5 rounded-full bg-[#DFD2CB]/70 overflow-hidden">
                    <div
                      className="h-full bg-[#AA8065] rounded-full transition-all"
                      style={{
                        width: `${Math.min(100, Math.round((brandPromoGrant.daysRemaining / brandPromoGrant.durationDays) * 100))}%`,
                      }}
                    />
                  </div>
                  <p className="text-[11px] text-[#6E6268] leading-relaxed">
                    منحة ترويجية مجانية (٠ ج.م) مرتبطة ببراندكِ: عند انتهاء المدة لن يتم تحصيل أي
                    رسوم تلقائياً ولن تفقدي أياً من حجوزاتكِ أو اتفاقاتكِ.
                  </p>
                </>
              )}
            </div>
          )}

          {/* 5 Highlighted Everyday Business Quick Actions (Section 07 Exact Spec!) */}
          <section className="space-y-2.5">
            <SectionHeading
              eyebrow="Daily Business Actions"
              title="إجراءات سريعة لإدارة شغلكِ اليومي"
              className=""
            />
            <div className="grid grid-cols-2 gap-2">
              <button
                type="button"
                onClick={() => {
                  setManualServiceId(brandServices[0]?.id || "");
                  setManualModalOpen(true);
                }}
                className="p-3 rounded-2xl bg-white border border-[#DFD2CB] text-right flex items-center gap-2.5 hover:border-[#AA8065] transition"
              >
                <span className="w-9 h-9 rounded-xl bg-[#F4ECE5] text-[#AA8065] flex items-center justify-center shrink-0">
                  <PhoneCall className="w-4 h-4" />
                </span>
                <div>
                  <p className="text-[12px] font-semibold text-[#262124]">إضافة حجز خارجي</p>
                  <p className="text-[10px] text-[#6E6268]">واتساب / هاتف • ٠٪ عمولة</p>
                </div>
              </button>
              <button
                type="button"
                onClick={() => pushScreen({ name: "pro_services_manage" })}
                className="p-3 rounded-2xl bg-white border border-[#DFD2CB] text-right flex items-center gap-2.5 hover:border-[#AA8065] transition"
              >
                <span className="w-9 h-9 rounded-xl bg-[#F4ECE5] text-[#2B2028] flex items-center justify-center shrink-0">
                  <Plus className="w-4 h-4" />
                </span>
                <div>
                  <p className="text-[12px] font-semibold text-[#262124]">إضافة خدمة</p>
                  <p className="text-[10px] text-[#6E6268]">تحديث الأسعار والمدة</p>
                </div>
              </button>
              <button
                type="button"
                onClick={() => pushScreen({ name: "pro_portfolio_manage" })}
                className="p-3 rounded-2xl bg-white border border-[#DFD2CB] text-right flex items-center gap-2.5 hover:border-[#AA8065] transition"
              >
                <span className="w-9 h-9 rounded-xl bg-[#F3E7E8] text-[#8D545A] flex items-center justify-center shrink-0">
                  <ImageIcon className="w-4 h-4" />
                </span>
                <div>
                  <p className="text-[12px] font-semibold text-[#262124]">إضافة عمل للمعرض</p>
                  <p className="text-[10px] text-[#6E6268]">ربط اللوك بخدمة</p>
                </div>
              </button>
              <button
                type="button"
                onClick={() => pushScreen({ name: "collab_create_casting" })}
                className="p-3 rounded-2xl bg-white border border-[#DFD2CB] text-right flex items-center gap-2.5 hover:border-[#AA8065] transition"
              >
                <span className="w-9 h-9 rounded-xl bg-[#EDE5E0] text-[#2B2028] flex items-center justify-center shrink-0">
                  <Sparkles className="w-4 h-4" />
                </span>
                <div>
                  <p className="text-[12px] font-semibold text-[#262124]">إنشاء فرصة تعاون</p>
                  <p className="text-[10px] text-[#6E6268]">Casting معتمد للموديلز</p>
                </div>
              </button>
              <button
                type="button"
                onClick={() => pushScreen({ name: "collab_repeat_invite" })}
                className="col-span-2 p-3 rounded-2xl bg-[#2B2028] text-[#F7F3EF] text-right flex items-center justify-between gap-2.5 hover:bg-[#3D2E39] transition"
              >
                <div className="flex items-center gap-2.5">
                  <span className="w-9 h-9 rounded-xl bg-white/10 text-[#E8CDB8] flex items-center justify-center shrink-0">
                    <RefreshCw className="w-4 h-4" />
                  </span>
                  <div>
                    <p className="text-[12.5px] font-semibold">دعوة موديل مرة تانية</p>
                    <p className="text-[10.5px] text-[#DFD2CB]">
                      إعادة التعاون من سجل الجلسات السابقة باتفاق جديد وموافقة حقوق صور مستقلة
                    </p>
                  </div>
                </div>
                <ChevronLeft className="w-4 h-4 text-[#E8CDB8] shrink-0" />
              </button>
            </div>
          </section>

          {/* Operational Summary Strip (Platform vs External vs Requests vs Collaborations) */}
          <div className="grid grid-cols-4 gap-2">
            <div className="p-3 rounded-2xl bg-white border border-[#DFD2CB] space-y-0.5 text-center">
              <p className="text-[10.5px] text-[#6E6268]">النهارده</p>
              <p className="text-[19px] font-bold text-[#2B2028] tabular-nums">
                {todaysAppointments.length}
              </p>
              <p className="text-[9.5px] text-[#AA8065]">موعد نشط</p>
            </div>
            <div className="p-3 rounded-2xl bg-white border border-[#DFD2CB] space-y-0.5 text-center">
              <p className="text-[10.5px] text-[#6E6268]">طلبات الحجز</p>
              <p className="text-[19px] font-bold text-[#94601E] tabular-nums">
                {pendingRequests.length + depositReviewNeeded.length}
              </p>
              <p className="text-[9.5px] text-[#6E6268]">بانتظارك</p>
            </div>
            <div className="p-3 rounded-2xl bg-white border border-[#DFD2CB] space-y-0.5 text-center">
              <p className="text-[10.5px] text-[#6E6268]">من المنصة</p>
              <p className="text-[19px] font-bold text-[#2C6650] tabular-nums">
                {platformAttributedBookings.length}
              </p>
              <p className="text-[9.5px] text-[#6E6268]">حجز تطبيق</p>
            </div>
            <div className="p-3 rounded-2xl bg-white border border-[#DFD2CB] space-y-0.5 text-center">
              <p className="text-[10.5px] text-[#6E6268]">واتساب/هاتف</p>
              <p className="text-[19px] font-bold text-[#262124] tabular-nums">
                {manualExternalBookings.length}
              </p>
              <p className="text-[9.5px] text-[#2C6650]">٠٪ عمولة</p>
            </div>
          </div>

          {/* Multi-Branch Operational Summary (Beauty Center Owner) */}
          {isCenter && effectivePersona === "owner" && (
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <div>
                  <span className="text-[11px] font-semibold text-[#AA8065]">
                    ملخص الفروع الثلاثة ({allBrandBookings.length} حجوزات)
                  </span>
                  <h3 className="text-[15px] font-semibold text-[#262124]">
                    أداء وسعة الفروع اللحظية
                  </h3>
                </div>
                <Button size="sm" variant="outline" onClick={() => resetToTab("pro_branches")}>
                  إدارة الفروع
                </Button>
              </div>
              <div className="grid grid-cols-3 gap-2">
                {brand.branches.map((br) => {
                  const brBookingsCount = allBrandBookings.filter(
                    (b) => b.branchId === br.id,
                  ).length;
                  const brRepeatCount = allBrandBookings.filter(
                    (b) => b.branchId === br.id && b.originSource === "RETURNING_CLIENT",
                  ).length;
                  const isCurrent = br.id === activeBranch.id;
                  return (
                    <button
                      key={br.id}
                      type="button"
                      onClick={() => setSelectedCenterBranchId(br.id)}
                      className={`p-2.5 rounded-xl border text-right space-y-1 transition ${
                        isCurrent
                          ? "bg-[#F4ECE5] border-[#AA8065]"
                          : "bg-[#F7F3EF] border-[#DFD2CB]"
                      }`}
                    >
                      <p className="text-[11.5px] font-semibold text-[#262124] truncate">
                        {br.district}
                      </p>
                      <p className="text-[11px] text-[#2B2028] font-bold tabular-nums">
                        {brBookingsCount} مواعيد ({brRepeatCount} عائدة)
                      </p>
                      <p className="text-[10px] text-[#6E6268]">
                        {br.studioChairs} كراسي • {br.vipRooms} جناح
                      </p>
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          {/* Priority Queue: Pending Booking Requests & Deposit Verification */}
          {(pendingRequests.length > 0 || depositReviewNeeded.length > 0) && (
            <section className="space-y-3">
              <h3 className="text-[15.5px] font-semibold text-[#262124]">
                طلبات الحجز ومراجعة العربون
              </h3>

              {pendingRequests.map((bk) => (
                <div
                  key={bk.id}
                  className="p-4 rounded-2xl bg-white border border-[#AA8065] space-y-3 shadow-xs"
                >
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <span className="text-[11px] text-[#AA8065] font-semibold tabular-nums">
                        طلب حجز • {bk.code}
                      </span>
                      <h4 className="text-[14.5px] font-semibold text-[#262124]">
                        {bk.clientName}
                      </h4>
                      <p className="text-[12px] text-[#6E6268]">
                        {bk.dateLabel} • الساعة {bk.timeSlot}
                      </p>
                    </div>
                    <BookingStatusBadge status={bk.status} />
                  </div>
                  <div className="flex items-center justify-between gap-2 flex-wrap">
                    <BookingOriginBadge origin={bk.originSource} />
                    <strong className="text-[13.5px] text-[#2B2028] tabular-nums">
                      {formatEgp(bk.totalEgp)}
                    </strong>
                  </div>
                  <div className="text-[12px] text-[#6E6268]">
                    {bk.items.map((it) => `${it.title} (×${it.units})`).join(" + ")}
                  </div>
                  <div className="grid grid-cols-2 gap-2">
                    <Button size="sm" onClick={() => approveBookingByBusiness(bk.id)}>
                      قبول الطلب
                    </Button>
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}
                    >
                      عرض التفاصيل
                    </Button>
                  </div>
                </div>
              ))}

              {depositReviewNeeded.map((bk) => (
                <div
                  key={bk.id}
                  className="p-4 rounded-2xl bg-[#FAF1E4]/70 border border-[#94601E]/30 space-y-3"
                >
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <span className="text-[11px] font-semibold text-[#94601E]">
                        مراجعة تحويل عربون خارجي ({formatEgp(bk.depositAmountEgp)})
                      </span>
                      <h4 className="text-[14.5px] font-semibold text-[#262124]">
                        {bk.clientName} — {bk.code}
                      </h4>
                      <p className="text-[12px] text-[#6E6268]">
                        أشارت العميلة لإرسال العربون. تحققي من حساب InstaPay/المحفظة قبل التثبيت.
                      </p>
                    </div>
                  </div>
                  <div className="grid grid-cols-2 gap-2">
                    <Button
                      size="sm"
                      disabled={!canVerifyDeposits}
                      onClick={() => confirmDepositByBusiness(bk.id)}
                    >
                      {canVerifyDeposits ? "تأكيد استلام العربون" : "يتطلب صلاحية عربون"}
                    </Button>
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}
                    >
                      مراجعة الحجز
                    </Button>
                  </div>
                </div>
              ))}
            </section>
          )}

          {/* Today's Appointments («مواعيد النهارده») */}
          <section className="space-y-2.5">
            <div className="flex items-center justify-between">
              <h3 className="text-[15.5px] font-semibold text-[#262124]">
                مواعيد النهارده ({todaysAppointments.length})
              </h3>
              <button
                type="button"
                onClick={() => resetToTab("pro_calendar")}
                className="text-[12px] font-medium text-[#AA8065]"
              >
                تقويم اليوم والأسبوع
              </button>
            </div>
            {todaysAppointments.map((bk) => (
              <div
                key={bk.id}
                onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}
                className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] flex items-center justify-between gap-3 cursor-pointer hover:border-[#AA8065] transition"
              >
                <div className="space-y-1 min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="px-2 py-0.5 rounded-md bg-[#2B2028] text-[#F7F3EF] text-[11px] font-semibold tabular-nums">
                      {bk.timeSlot}
                    </span>
                    <BookingOriginBadge origin={bk.originSource} />
                  </div>
                  <p className="text-[13.5px] font-semibold text-[#262124] truncate">
                    {bk.clientName}
                  </p>
                  <p className="text-[11.5px] text-[#6E6268] truncate">
                    {bk.items.map((i) => i.title).join(" + ")}
                  </p>
                </div>
                <ChevronLeft className="w-4 h-4 text-[#6E6268] shrink-0" />
              </div>
            ))}
          </section>

          {/* Quick Business OS Tools Grid */}
          <div className="grid grid-cols-2 gap-2.5">
            <Button
              size="sm"
              variant="outline"
              icon={<Users className="w-4 h-4" />}
              onClick={() => pushScreen({ name: "pro_crm" })}
            >
              سجل العميلات ({brandCrm.length})
            </Button>
            <Button
              size="sm"
              variant="outline"
              icon={<Edit3 className="w-4 h-4" />}
              onClick={() => pushScreen({ name: "pro_services_manage" })}
            >
              الخدمات والتسعير
            </Button>
            <Button
              size="sm"
              variant="nude"
              icon={<UserPlus className="w-4 h-4" />}
              onClick={() => pushScreen({ name: "pro_team" })}
            >
              فريق العمل والصلاحيات
            </Button>
            <Button
              size="sm"
              variant="nude"
              icon={<Sparkles className="w-4 h-4" />}
              onClick={() => resetToTab("pro_collabs")}
            >
              التعاونات ({brandSessions.length} جلسات)
            </Button>
          </div>

          {/* Collaboration Invitations & Active Casting Summary */}
          <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 flex items-center justify-between gap-3">
            <div className="space-y-0.5">
              <p className="text-[11px] font-semibold text-[#AA8065]">شبكة التعاونات المهنية</p>
              <p className="text-[13.5px] font-semibold text-[#262124]">
                {brandSessions.length} جلسات تصوير نشطة • {pendingCollabApps.length} ترشيحات موديلز
              </p>
              <p className="text-[11.5px] text-[#6E6268]">
                تحجز قاعة التصوير المشتركة في تقويمكِ دون تضارب مع العميلات
              </p>
            </div>
            <Button size="sm" variant="secondary" onClick={() => resetToTab("pro_collabs")}>
              إدارة
            </Button>
          </div>

          {/* Portfolio Engagement & Honest Operational Insights */}
          <section className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
            <div className="flex items-center justify-between">
              <div>
                <span className="text-[11px] font-medium text-[#B88489]">
                  تفاعل المعرض والعميلات
                </span>
                <h3 className="text-[15px] font-semibold text-[#262124]">
                  مؤشرات نشاط أعمالكِ الفعلي
                </h3>
              </div>
              <BarChart3 className="w-4 h-4 text-[#AA8065]" />
            </div>
            <div className="grid grid-cols-3 gap-2 text-center">
              <div className="p-2.5 rounded-xl bg-[#F7F3EF]">
                <p className="text-[16px] font-bold text-[#2B2028] tabular-nums">
                  {brandLooks.reduce((s, i) => s + (i.viewsCount || 0), 0).toLocaleString("ar-EG")}
                </p>
                <p className="text-[10.5px] text-[#6E6268]">مشاهدة إطلالة</p>
              </div>
              <div className="p-2.5 rounded-xl bg-[#F7F3EF]">
                <p className="text-[16px] font-bold text-[#AA8065] tabular-nums">
                  {brandLooks
                    .reduce((s, i) => s + (i.bookingIntentsCount || 0), 0)
                    .toLocaleString("ar-EG")}
                </p>
                <p className="text-[10.5px] text-[#6E6268]">بدء حجز من صورة</p>
              </div>
              <div className="p-2.5 rounded-xl bg-[#F7F3EF]">
                <p className="text-[16px] font-bold text-[#2C6650] tabular-nums">
                  {brandCrm.filter((c) => c.totalVisits > 1).length + returningBookingsCount}
                </p>
                <p className="text-[10.5px] text-[#6E6268]">عميلات عائدات وإعادة حجز</p>
              </div>
            </div>
          </section>

          {/* Recent Client Activity (Mini CRM Preview) */}
          <section className="space-y-2.5">
            <div className="flex items-center justify-between">
              <h3 className="text-[15px] font-semibold text-[#262124]">أحدث نشاط العميلات</h3>
              <button
                type="button"
                onClick={() => pushScreen({ name: "pro_crm" })}
                className="text-[12px] font-medium text-[#AA8065]"
              >
                كل العميلات
              </button>
            </div>
            {brandCrm.slice(0, 3).map((client) => (
              <div
                key={client.id}
                onClick={() => pushScreen({ name: "crm_client_detail", clientId: client.id })}
                className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] flex items-center justify-between gap-3 cursor-pointer hover:border-[#AA8065]"
              >
                <div className="min-w-0 space-y-0.5">
                  <div className="flex items-center gap-2">
                    <p className="text-[13.5px] font-semibold text-[#262124] truncate">
                      {client.name}
                    </p>
                    {client.totalVisits > 1 && (
                      <span className="px-2 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[10px] font-medium">
                        عميلة دائمة ({client.totalVisits})
                      </span>
                    )}
                  </div>
                  <p className="text-[11.5px] text-[#6E6268] truncate">{client.notes}</p>
                </div>
                <ChevronLeft className="w-4 h-4 text-[#6E6268] shrink-0" />
              </div>
            ))}
          </section>

          {/* Subscription & Plan Status Card */}
          {brandSub && effectivePersona === "owner" && (
            <div
              onClick={() => pushScreen({ name: "pro_subscription", initialTab: "overview" })}
              className="p-4 rounded-2xl bg-white border border-[#DFD2CB] flex items-center justify-between gap-3 cursor-pointer hover:border-[#2B2028]"
            >
              <div className="space-y-1.5">
                <div className="flex items-center gap-2">
                  <CreditCard className="w-4 h-4 text-[#AA8065]" />
                  <span className="text-[13.5px] font-semibold text-[#262124]">
                    حالة المزايا، المنح الترويجية، والعمولات
                  </span>
                </div>
                <div className="flex flex-wrap items-center gap-1.5">
                  {brandPromoGrant &&
                  (brandPromoGrant.status === "ACTIVE" ||
                    brandPromoGrant.status === "EXPIRING_SOON") ? (
                    <EntitlementOriginBadge kind="PROMOTIONAL_GRANT" />
                  ) : (
                    <SubscriptionStateBadge state={brandSub.state} />
                  )}
                </div>
              </div>
              <ChevronLeft className="w-4 h-4 text-[#6E6268] shrink-0" />
            </div>
          )}

          {/* Upcoming Confirmed Appointments */}
          {confirmedUpcoming.length > 0 && (
            <section className="space-y-2.5">
              <h3 className="text-[15px] font-semibold text-[#262124]">المواعيد المؤكدة القادمة</h3>
              {confirmedUpcoming.map((bk) => (
                <div
                  key={bk.id}
                  onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}
                  className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] flex items-center justify-between gap-3 cursor-pointer hover:border-[#AA8065]"
                >
                  <div className="space-y-0.5 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="text-[12px] font-bold text-[#2B2028] tabular-nums">
                        {bk.timeSlot}
                      </span>
                      <span className="text-[11px] text-[#6E6268]">{bk.dateLabel}</span>
                    </div>
                    <p className="text-[13.5px] font-semibold text-[#262124] truncate">
                      {bk.clientName}
                    </p>
                  </div>
                  <ChevronLeft className="w-4 h-4 text-[#6E6268] shrink-0" />
                </div>
              ))}
            </section>
          )}
        </div>
      )}

      {/* Add Manual External Booking Bottom Sheet (WhatsApp / Phone -> Unified Calendar, No Platform Account Required!) */}
      <BottomSheet
        open={manualModalOpen}
        onClose={() => setManualModalOpen(false)}
        title="إضافة حجز خارجي (واتساب أو هاتف)"
        subtitle="يُحدث التقويم الموحّد فوراً دون إلزام العميلة بحساب منصة ودون أي عمولة أو تقييم موثق"
      >
        <div className="space-y-3.5">
          <div className="space-y-1">
            <label className="text-[12px] font-medium">١. اختاري الخدمة</label>
            <select
              value={manualServiceId}
              onChange={(e) => setManualServiceId(e.target.value)}
              className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            >
              {brandServices.map((s) => (
                <option key={s.id} value={s.id}>
                  {s.title}
                </option>
              ))}
            </select>
          </div>
          <div className="space-y-1">
            <label className="text-[12px] font-medium">٢. اسم العميلة</label>
            <input
              type="text"
              value={manualClientName}
              onChange={(e) => setManualClientName(e.target.value)}
              placeholder="مثال: مي عبد القادر"
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            />
          </div>
          <div className="space-y-1">
            <label className="text-[12px] font-medium">٣. رقم الموبايل (للتذكير اليدوي فقط)</label>
            <input
              type="tel"
              dir="ltr"
              value={manualClientPhone}
              onChange={(e) => setManualClientPhone(e.target.value)}
              placeholder="01012345678"
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
            />
          </div>
          <div className="space-y-1">
            <label className="text-[12px] font-medium">٤. التاريخ</label>
            <select
              value={manualDateLabel}
              onChange={(e) => setManualDateLabel(e.target.value)}
              className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            >
              <option value="الأربعاء ١٨ نوفمبر ٢٠٢٦">الأربعاء ١٨ نوفمبر ٢٠٢٦ (النهارده)</option>
              <option value="الجمعة ٢٠ نوفمبر ٢٠٢٦">الجمعة ٢٠ نوفمبر ٢٠٢٦</option>
              <option value="الثلاثاء ٢٤ نوفمبر ٢٠٢٦">الثلاثاء ٢٤ نوفمبر ٢٠٢٦</option>
            </select>
          </div>
          <div className="space-y-1">
            <label className="text-[12px] font-medium">٥. الموعد المتاح</label>
            <div className="grid grid-cols-3 gap-2">
              {["١١:٠٠ ص", "٠٤:٣٠ م", "٠٥:٠٠ م", "٠٧:٠٠ م"].map((slot) => (
                <FilterChip
                  key={slot}
                  label={slot}
                  active={manualTimeSlot === slot}
                  onClick={() => setManualTimeSlot(slot)}
                />
              ))}
            </div>
          </div>
          <Button
            fullWidth
            disabled={manualClientName.trim().length < 2}
            onClick={() => {
              addManualExternalBooking({
                brandId: brand.id,
                branchId: activeBranch.id,
                clientName: manualClientName.trim(),
                clientPhone: manualClientPhone.trim() || "01000000000",
                serviceId: manualServiceId || brandServices[0].id,
                dateLabel: manualDateLabel,
                timeSlot: manualTimeSlot,
              });
              setManualClientName("");
              setManualClientPhone("");
              setManualModalOpen(false);
              resetToTab("pro_calendar");
            }}
          >
            تثبيت الحجز في التقويم وسجل العميلات
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// 2. Unified Resource Calendar Screen — Day View & Week View, Source Filters, Availability & Manual Booking
export const BusinessCalendarScreen: React.FC = () => {
  const {
    bookings,
    sessions,
    services,
    blockedSlots,
    addManualExternalBooking,
    addBlockedSlot,
    removeBlockedSlot,
    pushScreen,
  } = usePrototype();
  const {
    isCenter,
    brand,
    activeBranch,
    setSelectedCenterBranchId,
    effectivePersona,
    setCenterStaffPersona,
    isBranchAuthorized,
  } = useActiveBusinessBrand();

  const WEEK_DAYS = [
    { label: "الأربعاء ١٨ نوفمبر ٢٠٢٦", short: "الأربعاء", num: "١٨" },
    { label: "الخميس ١٩ نوفمبر ٢٠٢٦", short: "الخميس", num: "١٩" },
    { label: "الجمعة ٢٠ نوفمبر ٢٠٢٦", short: "الجمعة", num: "٢٠" },
    { label: "السبت ٢١ نوفمبر ٢٠٢٦", short: "السبت", num: "٢١" },
    { label: "الأحد ٢٢ نوفمبر ٢٠٢٦", short: "الأحد", num: "٢٢" },
    { label: "الاثنين ٢٣ نوفمبر ٢٠٢٦", short: "الاثنين", num: "٢٣" },
    { label: "الثلاثاء ٢٤ نوفمبر ٢٠٢٦", short: "الثلاثاء", num: "٢٤" },
  ];

  const DAY_HOURS = [
    "١٠:٠٠ ص",
    "١١:٠٠ ص",
    "١٢:٠٠ م",
    "٠١:٠٠ م",
    "٠٢:٣٠ م",
    "٠٣:٣٠ م",
    "٠٤:٣٠ م",
    "٠٥:٠٠ م",
    "٠٧:٠٠ م",
  ];

  const [viewMode, setViewMode] = useState<"day" | "week">("day");
  const [selectedDay, setSelectedDay] = useState<string>("الأربعاء ١٨ نوفمبر ٢٠٢٦");
  const [sourceFilter, setSourceFilter] = useState<
    "all" | "platform" | "manual" | "collab" | "blocked"
  >("all");

  const [availabilityOpen, setAvailabilityOpen] = useState(false);
  const [blockTimeSlot, setBlockTimeSlot] = useState("٠٤:٣٠ م");
  const [blockReason, setBlockReason] = useState("فترة راحة / تجهيز أدوات الاستوديو");

  const [quickManualOpen, setQuickManualOpen] = useState(false);
  const [quickSlot, setQuickSlot] = useState("٠٥:٠٠ م");
  const [quickClientName, setQuickClientName] = useState("");
  const [quickClientPhone, setQuickClientPhone] = useState("");
  const brandServices = services.filter((s) => s.brandId === brand.id && s.active);
  const [quickSrvId, setQuickSrvId] = useState(brandServices[0]?.id || "");

  const branchBookings = bookings.filter(
    (b) =>
      b.brandId === brand.id &&
      (!isCenter || b.branchId === activeBranch.id) &&
      !["CANCELLED_BY_CLIENT", "CANCELLED_BY_BUSINESS", "REJECTED"].includes(b.status),
  );
  const branchSessions = sessions.filter(
    (s) => s.brandId === brand.id && (!isCenter || s.branchId === activeBranch.id),
  );
  const branchBlocks = blockedSlots.filter(
    (blk) => blk.brandId === brand.id && blk.branchId === activeBranch.id,
  );

  const dayBookings = branchBookings.filter((b) => {
    if (b.dateLabel !== selectedDay) return false;
    if (sourceFilter === "platform") return b.source === "in_app";
    if (sourceFilter === "manual") return b.source === "external_manual";
    if (sourceFilter === "collab" || sourceFilter === "blocked") return false;
    return true;
  });

  const daySessions =
    sourceFilter === "all" || sourceFilter === "collab"
      ? branchSessions.filter((s) => s.dateLabel === selectedDay)
      : [];

  const dayBlocks =
    sourceFilter === "all" || sourceFilter === "blocked"
      ? branchBlocks.filter((blk) => blk.dateLabel === selectedDay)
      : [];

  return (
    <div className="pb-24">
      <AppBar
        title="تقويم الموارد الموحّد"
        subtitle="المنصة + الحجوزات الخارجية + التعاونات + التوافر"
        trailing={
          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => setAvailabilityOpen(true)}
              className="px-2.5 py-1.5 rounded-xl bg-white border border-[#DFD2CB] text-[11px] font-medium text-[#2B2028]"
            >
              إدارة الإتاحة
            </button>
            <button
              type="button"
              onClick={() => {
                setQuickSrvId(brandServices[0]?.id || "");
                setQuickManualOpen(true);
              }}
              className="px-2.5 py-1.5 rounded-xl bg-[#2B2028] text-white text-[11px] font-medium flex items-center gap-1"
            >
              <Plus className="w-3 h-3" /> خارجي
            </button>
          </div>
        }
      />
      <ActiveBranchBanner />

      {!isBranchAuthorized ? (
        <RestrictedAccessView
          title="تقويم هذا الفرع خارج نطاق تكليفكِ"
          description="صلاحيات مديرة الفرع أو الموظفة مقتصرة على الفرع المعيّن لها فقط."
          primaryActionLabel="فتح تقويم فرعي المعتمد"
          onPrimaryAction={() =>
            setSelectedCenterBranchId(
              effectivePersona === "branch_manager" ? "br-layali-zayed" : "br-layali-korba",
            )
          }
          secondaryActionLabel="التبديل لصلاحية المالكة"
          onSecondaryAction={() => setCenterStaffPersona("owner")}
        />
      ) : (
        <div className="p-4 space-y-4">
          {/* Branch Resource Header */}
          <div className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] flex items-center justify-between text-[12px]">
            <div>
              <p className="font-semibold text-[#262124]">موارد {activeBranch.name}</p>
              <p className="text-[#6E6268] text-[11px]">
                {activeBranch.studioChairs} كراسي تجهيز • {activeBranch.vipRooms} جناح/قاعة تصوير •
                توقيت القاهرة
              </p>
            </div>
            <span className="px-2.5 py-1 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[10.5px] font-medium shrink-0">
              منع تعارض نشط
            </span>
          </div>

          {/* Day View vs Week View Toggle */}
          <SegmentedTabs
            value={viewMode}
            onChange={(v) => setViewMode(v as "day" | "week")}
            options={[
              { id: "day", label: "عرض اليوم (تفصيلي)" },
              { id: "week", label: "عرض الأسبوع (٧ أيام)" },
            ]}
          />

          {/* Day Strip Selector */}
          <div className="flex gap-1.5 overflow-x-auto no-scrollbar">
            {WEEK_DAYS.map((wd) => {
              const active = wd.label === selectedDay;
              const count =
                branchBookings.filter((b) => b.dateLabel === wd.label).length +
                branchSessions.filter((s) => s.dateLabel === wd.label).length;
              return (
                <button
                  key={wd.label}
                  type="button"
                  onClick={() => {
                    setSelectedDay(wd.label);
                    setViewMode("day");
                  }}
                  className={`min-w-[66px] p-2 rounded-xl border text-center transition ${
                    active
                      ? "bg-[#2B2028] text-white border-[#2B2028]"
                      : "bg-white text-[#262124] border-[#DFD2CB]"
                  }`}
                >
                  <p className="text-[10.5px] opacity-80">{wd.short}</p>
                  <p className="text-[16px] font-bold tabular-nums">{wd.num}</p>
                  <p
                    className={`text-[9.5px] tabular-nums ${
                      active ? "text-[#AA8065]" : "text-[#6E6268]"
                    }`}
                  >
                    {count > 0 ? `${count} مواعيد` : "متاح"}
                  </p>
                </button>
              );
            })}
          </div>

          {/* Lightweight Source Filters */}
          <div className="flex gap-1.5 overflow-x-auto no-scrollbar">
            {(
              [
                { id: "all", label: "كل المصادر" },
                { id: "platform", label: "منصة / رابط" },
                { id: "manual", label: "خارجي واتساب" },
                { id: "collab", label: "جلسات تعاون" },
                { id: "blocked", label: "فترات محجوبة" },
              ] as const
            ).map((sf) => (
              <FilterChip
                key={sf.id}
                label={sf.label}
                active={sourceFilter === sf.id}
                onClick={() => setSourceFilter(sf.id)}
              />
            ))}
          </div>

          {viewMode === "week" ? (
            /* WEEK VIEW GRID */
            <div className="space-y-2.5">
              {WEEK_DAYS.map((wd) => {
                const wBks = branchBookings.filter((b) => b.dateLabel === wd.label);
                const wSess = branchSessions.filter((s) => s.dateLabel === wd.label);
                const wBlk = branchBlocks.filter((b) => b.dateLabel === wd.label);
                return (
                  <div
                    key={wd.label}
                    onClick={() => {
                      setSelectedDay(wd.label);
                      setViewMode("day");
                    }}
                    className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-2 cursor-pointer hover:border-[#AA8065]"
                  >
                    <div className="flex items-center justify-between">
                      <span className="text-[13.5px] font-semibold text-[#262124]">{wd.label}</span>
                      <span className="text-[11px] text-[#AA8065] font-medium">
                        {wBks.length + wSess.length === 0
                          ? "يوم متاح بالكامل"
                          : `${wBks.length} حجوزات • ${wSess.length} تعاون`}
                      </span>
                    </div>
                    <div className="flex flex-wrap gap-1.5">
                      {wBks.map((b) => (
                        <span
                          key={b.id}
                          className={`px-2.5 py-1 rounded-lg text-[11px] font-medium ${
                            b.source === "external_manual"
                              ? "bg-[#EDE5E0] text-[#262124]"
                              : "bg-[#2B2028] text-white"
                          }`}
                        >
                          {b.timeSlot} • {b.clientName.split(" ")[0]}
                        </span>
                      ))}
                      {wSess.map((s) => (
                        <span
                          key={s.id}
                          className="px-2.5 py-1 rounded-lg bg-[#F4ECE5] border border-[#AA8065]/40 text-[#AA8065] text-[11px] font-medium"
                        >
                          {s.timeWindow} • جلسة تصوير ({s.agreementIds.length} موديلز)
                        </span>
                      ))}
                      {wBlk.map((blk) => (
                        <span
                          key={blk.id}
                          className="px-2.5 py-1 rounded-lg bg-[#FAEDED] text-[#9B3737] text-[11px]"
                        >
                          {blk.timeSlot} • محجوب
                        </span>
                      ))}
                    </div>
                  </div>
                );
              })}
            </div>
          ) : (
            /* DAY VIEW TIMELINE (Platform + Manual + Collaborations + Busy + Free Slots) */
            <div className="space-y-3">
              {/* Shared Collaboration Resource Banner if Scheduled Today */}
              {daySessions.map((sess) => (
                <div
                  key={sess.id}
                  onClick={() => pushScreen({ name: "collab_session_detail", sessionId: sess.id })}
                  className="p-4 rounded-2xl bg-[#F4ECE5] border-r-4 border-r-[#AA8065] border border-[#AA8065]/40 space-y-1.5 cursor-pointer"
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[11.5px] font-semibold text-[#AA8065]">
                      جلسة تعاون مشتركة • {sess.timeWindow}
                    </span>
                    <span className="px-2 py-0.5 rounded-full bg-white text-[10.5px] font-medium text-[#2B2028]">
                      {sess.agreementIds.length} موديلز باتفاقات مستقلة
                    </span>
                  </div>
                  <p className="text-[14px] font-semibold text-[#262124]">{sess.title}</p>
                  <p className="text-[11.5px] text-[#6E6268]">
                    {sess.sharedResourceLabel} — محجوزة في نفس محرك السعة لمنع التعارض مع العميلات.
                  </p>
                </div>
              ))}

              {/* Hourly Slot Grid */}
              <div className="space-y-2">
                {DAY_HOURS.map((hour) => {
                  const slotBookings = dayBookings.filter((b) => b.timeSlot === hour);
                  const slotBlock = dayBlocks.find((blk) => blk.timeSlot === hour);
                  const coveredByCollab = daySessions.length > 0 && hour === "١٠:٠٠ ص";

                  return (
                    <div
                      key={hour}
                      className="flex items-stretch gap-2.5 rounded-2xl bg-white border border-[#DFD2CB] p-3"
                    >
                      <div className="w-16 shrink-0 border-l border-[#DFD2CB]/70 pl-2 flex flex-col justify-center">
                        <span className="text-[12px] font-bold text-[#2B2028] tabular-nums">
                          {hour}
                        </span>
                      </div>

                      <div className="flex-1 min-w-0 space-y-2">
                        {slotBookings.map((bk) => (
                          <div
                            key={bk.id}
                            onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}
                            className={`p-2.5 rounded-xl border cursor-pointer space-y-1.5 ${
                              bk.source === "external_manual"
                                ? "bg-[#F7F3EF] border-[#DFD2CB]"
                                : "bg-[#2B2028]/[0.04] border-[#2B2028]/25"
                            }`}
                          >
                            <div className="flex items-center justify-between gap-2 flex-wrap">
                              <span className="text-[13px] font-semibold text-[#262124]">
                                {bk.clientName}
                              </span>
                              <BookingStatusBadge status={bk.status} />
                            </div>
                            <p className="text-[11.5px] text-[#6E6268]">
                              {bk.items.map((it) => `${it.title} ×${it.units}`).join(" + ")}
                            </p>
                            <BookingOriginBadge origin={bk.originSource} />
                          </div>
                        ))}

                        {slotBlock && (
                          <div className="p-2.5 rounded-xl bg-[#FAEDED] border border-[#9B3737]/20 flex items-center justify-between gap-2">
                            <div>
                              <p className="text-[12px] font-semibold text-[#9B3737]">
                                فترة مشغولة / محجوبة
                              </p>
                              <p className="text-[11px] text-[#6E6268]">{slotBlock.reason}</p>
                            </div>
                            <button
                              type="button"
                              onClick={() => removeBlockedSlot(slotBlock.id)}
                              className="px-2 py-1 rounded-lg bg-white text-[10.5px] font-medium text-[#262124]"
                            >
                              إلغاء الحجب
                            </button>
                          </div>
                        )}

                        {slotBookings.length === 0 && !slotBlock && !coveredByCollab && (
                          <div className="flex items-center justify-between py-1">
                            <span className="text-[11.5px] text-[#2C6650] font-medium">
                              متاح للحجز ({activeBranch.studioChairs} سعة متوفرة)
                            </span>
                            <button
                              type="button"
                              onClick={() => {
                                setQuickSlot(hour);
                                setQuickSrvId(brandServices[0]?.id || "");
                                setQuickManualOpen(true);
                              }}
                              className="px-2.5 py-1 rounded-lg bg-[#F7F3EF] border border-[#DFD2CB] text-[11px] font-medium text-[#2B2028] hover:border-[#AA8065]"
                            >
                              + حجز خارجي هنا
                            </button>
                          </div>
                        )}

                        {coveredByCollab && slotBookings.length === 0 && (
                          <span className="text-[11.5px] text-[#AA8065] font-medium">
                            مشغول بجلسة تصوير الموديلز المعتمدة في قاعة التصوير
                          </span>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          )}
        </div>
      )}

      {/* Manage Availability & Block Time Sheet */}
      <BottomSheet
        open={availabilityOpen}
        onClose={() => setAvailabilityOpen(false)}
        title="إدارة أوقات العمل وحجب المواعيد"
        subtitle={`ساعات العمل الحالية: ${activeBranch.workingHours}`}
      >
        <div className="space-y-3.5">
          <div className="space-y-1">
            <label className="text-[12px] font-medium">حجب فترة زمنية ليوم {selectedDay}</label>
            <div className="grid grid-cols-3 gap-2">
              {["١٢:٠٠ م", "٠٢:٣٠ م", "٠٤:٣٠ م", "٠٧:٠٠ م"].map((sl) => (
                <FilterChip
                  key={sl}
                  label={sl}
                  active={blockTimeSlot === sl}
                  onClick={() => setBlockTimeSlot(sl)}
                />
              ))}
            </div>
          </div>
          <div className="space-y-1">
            <label className="text-[12px] font-medium">سبب الحجب (يظهر لفريقك فقط)</label>
            <input
              type="text"
              value={blockReason}
              onChange={(e) => setBlockReason(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            />
          </div>
          <Button
            fullWidth
            icon={<Ban className="w-4 h-4" />}
            onClick={() => {
              addBlockedSlot({
                brandId: brand.id,
                branchId: activeBranch.id,
                dateLabel: selectedDay,
                timeSlot: blockTimeSlot,
                reason: blockReason,
              });
              setAvailabilityOpen(false);
            }}
          >
            تأكيد حجب الموعد من الحجوزات
          </Button>
        </div>
      </BottomSheet>

      {/* Quick Add Manual Booking from Calendar Slot */}
      <BottomSheet
        open={quickManualOpen}
        onClose={() => setQuickManualOpen(false)}
        title={`إضافة حجز خارجي — ${selectedDay} (${quickSlot})`}
        subtitle="يسجل في التقويم وسجل العميلات دون عمولة"
      >
        <div className="space-y-3.5">
          <select
            value={quickSrvId}
            onChange={(e) => setQuickSrvId(e.target.value)}
            className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          >
            {brandServices.map((s) => (
              <option key={s.id} value={s.id}>
                {s.title}
              </option>
            ))}
          </select>
          <input
            type="text"
            value={quickClientName}
            onChange={(e) => setQuickClientName(e.target.value)}
            placeholder="اسم العميلة (واتساب / هاتف)"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <input
            type="tel"
            dir="ltr"
            value={quickClientPhone}
            onChange={(e) => setQuickClientPhone(e.target.value)}
            placeholder="01012345678"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
          />
          <Button
            fullWidth
            disabled={quickClientName.trim().length < 2}
            onClick={() => {
              addManualExternalBooking({
                brandId: brand.id,
                branchId: activeBranch.id,
                clientName: quickClientName.trim(),
                clientPhone: quickClientPhone.trim() || "01000000000",
                serviceId: quickSrvId || brandServices[0].id,
                dateLabel: selectedDay,
                timeSlot: quickSlot,
              });
              setQuickClientName("");
              setQuickClientPhone("");
              setQuickManualOpen(false);
            }}
          >
            تثبيت الموعد في التقويم
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// 3. Services & Branch-Specific Pricing Catalog
export const BusinessServicesCatalogScreen: React.FC<{ showBack?: boolean }> = ({
  showBack = false,
}) => {
  const {
    services,
    getServicePriceForBranch,
    getServiceDurationForBranch,
    upsertService,
    popScreen,
    showToast,
  } = usePrototype();
  const { isCenter, brand, activeBranch, canEditPricing } = useActiveBusinessBrand();

  const [editorOpen, setEditorOpen] = useState(false);
  const [editingService, setEditingService] = useState<ServiceItem | null>(null);
  const [title, setTitle] = useState("");
  const [category, setCategory] = useState<ServiceCategory>("زفاف وعرائس");
  const [description, setDescription] = useState("");
  const [priceEgp, setPriceEgp] = useState(3500);
  const [durationMin, setDurationMin] = useState(90);
  const [depositEgp, setDepositEgp] = useState(800);
  const [allowsHome, setAllowsHome] = useState(true);

  const brandServices = services.filter((s) => s.brandId === brand.id);

  const openCreate = () => {
    setEditingService(null);
    setTitle("");
    setCategory("سواريه وخطوبة");
    setDescription("خدمة تجميل احترافية بمنتجات عالية الثبات.");
    setPriceEgp(3200);
    setDurationMin(75);
    setDepositEgp(700);
    setAllowsHome(true);
    setEditorOpen(true);
  };

  const openEdit = (srv: ServiceItem) => {
    setEditingService(srv);
    setTitle(srv.title);
    setCategory(srv.category);
    setDescription(srv.description);
    setPriceEgp(getServicePriceForBranch(srv, activeBranch.id));
    setDurationMin(getServiceDurationForBranch(srv, activeBranch.id));
    setDepositEgp(srv.depositRequiredEgp);
    setAllowsHome(srv.allowsHomeService);
    setEditorOpen(true);
  };

  return (
    <div className="pb-24">
      <AppBar
        title="إدارة الخدمات والتسعير"
        subtitle={
          isCenter
            ? `تسعير مستقل لـ ${activeBranch.district} دون التأثير على الفروع الأخرى`
            : "إعداد الأسعار والمدد والعربون ومكان التنفيذ"
        }
        onBack={showBack ? popScreen : undefined}
        trailing={
          <Button
            size="sm"
            disabled={!canEditPricing}
            icon={<Plus className="w-4 h-4" />}
            onClick={openCreate}
          >
            إضافة خدمة
          </Button>
        }
      />
      <ActiveBranchBanner />

      <div className="p-4 space-y-3">
        {!canEditPricing && (
          <div className="p-3 rounded-xl bg-[#FAF1E4] text-[#94601E] text-[12px] flex items-center gap-2">
            <Lock className="w-4 h-4 shrink-0" />
            <span>صلاحية قراءة فقط: تعديل أسعار الفروع متاح لمالكة السنتر أو من تفوضها صراحة.</span>
          </div>
        )}
        {brandServices.map((srv) => {
          const currentPrice = getServicePriceForBranch(srv, activeBranch.id);
          const currentDuration = getServiceDurationForBranch(srv, activeBranch.id);
          return (
            <div
              key={srv.id}
              className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5"
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <span className="text-[11px] font-medium text-[#AA8065]">{srv.category}</span>
                  <h3 className="text-[14.5px] font-semibold text-[#262124]">{srv.title}</h3>
                </div>
                <div className="text-left shrink-0">
                  <p className="text-[15.5px] font-bold text-[#2B2028] tabular-nums">
                    {formatEgp(currentPrice)}
                  </p>
                  <p className="text-[11px] text-[#6E6268] tabular-nums">{currentDuration} دقيقة</p>
                </div>
              </div>
              <p className="text-[12px] text-[#6E6268] leading-relaxed">{srv.description}</p>
              <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between">
                <div className="flex flex-wrap gap-1.5 text-[11px] text-[#6E6268]">
                  <span className="px-2 py-0.5 rounded bg-[#F7F3EF]">
                    عربون: {formatEgp(srv.depositRequiredEgp)}
                  </span>
                  <span className="px-2 py-0.5 rounded bg-[#F7F3EF]">
                    {srv.allowsHomeService ? "متاح بالفرع والمنزل" : "داخل الفرع فقط"}
                  </span>
                </div>
                <button
                  type="button"
                  onClick={() => {
                    if (!canEditPricing) {
                      showToast("ليس لديكِ صلاحية تعديل الأسعار في هذا الدور", "warning");
                      return;
                    }
                    openEdit(srv);
                  }}
                  className="inline-flex items-center gap-1 text-[12px] font-semibold text-[#2B2028]"
                >
                  <Edit3 className="w-3.5 h-3.5" /> تعديل التسعير
                </button>
              </div>
            </div>
          );
        })}
      </div>

      <BottomSheet
        open={editorOpen}
        onClose={() => setEditorOpen(false)}
        title={editingService ? "تعديل الخدمة وتسعير الفرع" : "إضافة خدمة جديدة للكتالوج"}
        subtitle={`تُحفظ أسعار الحجوزات السابقة كـ Snapshot ولا تتغير بأثر رجعي`}
      >
        <div className="space-y-3.5">
          <div className="space-y-1">
            <label className="text-[12px] font-medium">اسم الخدمة</label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            />
          </div>
          <div className="grid grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <label className="text-[12px] font-medium">
                السعر لـ {activeBranch.district} (ج.م)
              </label>
              <input
                type="number"
                value={priceEgp}
                onChange={(e) => setPriceEgp(Number(e.target.value))}
                className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
            <div className="space-y-1">
              <label className="text-[12px] font-medium">المدة (دقيقة)</label>
              <input
                type="number"
                value={durationMin}
                onChange={(e) => setDurationMin(Number(e.target.value))}
                className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <label className="text-[12px] font-medium">العربون المطلوب (ج.م)</label>
              <input
                type="number"
                value={depositEgp}
                onChange={(e) => setDepositEgp(Number(e.target.value))}
                className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
            <div className="space-y-1">
              <label className="text-[12px] font-medium">التصنيف</label>
              <select
                value={category}
                onChange={(e) => setCategory(e.target.value as ServiceCategory)}
                className="w-full min-h-[44px] px-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[12.5px]"
              >
                {[
                  "زفاف وعرائس",
                  "سواريه وخطوبة",
                  "تصوير تحريري",
                  "شعر وتصفيف",
                  "عناية بالبشرة",
                ].map((c) => (
                  <option key={c} value={c}>
                    {c}
                  </option>
                ))}
              </select>
            </div>
          </div>
          <label className="flex items-center justify-between p-3 rounded-xl bg-white border border-[#DFD2CB]">
            <span className="text-[12.5px] font-medium">إتاحة التنفيذ في عنوان العميلة</span>
            <input
              type="checkbox"
              checked={allowsHome}
              onChange={(e) => setAllowsHome(e.target.checked)}
              className="w-4 h-4 accent-[#2B2028]"
            />
          </label>
          <Button
            fullWidth
            disabled={title.trim().length < 3}
            onClick={() => {
              upsertService({
                id: editingService?.id,
                brandId: brand.id,
                title: title.trim(),
                category,
                description,
                basePriceEgp: isCenter && editingService ? editingService.basePriceEgp : priceEgp,
                branchPriceOverrides: isCenter
                  ? {
                      ...(editingService?.branchPriceOverrides || {}),
                      [activeBranch.id]: priceEgp,
                    }
                  : editingService?.branchPriceOverrides,
                durationMin,
                depositRequiredEgp: depositEgp,
                allowsHomeService: allowsHome,
                instantConfirm: false,
                maxUnitsPerSlot: 2,
                active: true,
              });
              setEditorOpen(false);
            }}
          >
            حفظ الخدمة والتسعير
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// 4. Business More & Management Hub (Tab: المزيد)
export const BusinessBrandManageScreen: React.FC = () => {
  const {
    activeRole,
    subscriptions,
    pushScreen,
    setRoleSwitcherOpen,
    updateBrandProfileInfo,
    showToast,
  } = usePrototype();
  const { isCenter, brand } = useActiveBusinessBrand();
  const brandSub = subscriptions.find((s) => s.brandId === brand.id);

  const [editOpen, setEditOpen] = useState(false);
  const [bioDraft, setBioDraft] = useState(brand.bio);

  return (
    <div className="pb-24">
      <AppBar
        title="المزيد وإدارة البراند"
        subtitle="الخدمات، العميلات، الاشتراك، الفريق، والسلامة"
        roleBadge={activeRole}
        onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
      />
      <ActiveBranchBanner />

      <div className="p-4 space-y-4">
        <div className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden">
          <div className="relative h-36">
            <img src={brand.coverUrl} alt={brand.name} className="w-full h-full object-cover" />
            <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028]/80 to-transparent" />
            <div className="absolute bottom-3 right-4 left-4 flex items-center justify-between text-white">
              <div className="flex items-center gap-3">
                <img
                  src={brand.avatarUrl}
                  alt={brand.name}
                  className="w-13 h-13 rounded-xl object-cover border border-white"
                />
                <div>
                  <h2 className="text-[16px] font-semibold">{brand.name}</h2>
                  <p className="text-[11.5px] text-[#DFD2CB]">{brand.primaryDistrict}</p>
                </div>
              </div>
              <button
                type="button"
                onClick={() =>
                  showToast(
                    `تم نسخ رابط مشاركة البراند داخل Android: app://beautystudio.eg/brand/${brand.slug}`,
                    "success",
                  )
                }
                className="px-3 py-1.5 rounded-full bg-white/20 backdrop-blur-md text-[11.5px] flex items-center gap-1"
              >
                <Share2 className="w-3.5 h-3.5" /> مشاركة
              </button>
            </div>
          </div>
          <div className="p-4 space-y-3">
            <p className="text-[12.5px] text-[#6E6268] leading-relaxed">{brand.bio}</p>
            <div className="flex gap-2">
              <Button size="sm" variant="outline" onClick={() => setEditOpen(true)}>
                تعديل هوية البراند
              </Button>
              <Button
                size="sm"
                variant="nude"
                onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
              >
                معاينة كعميلة
              </Button>
            </div>
          </div>
        </div>

        <div className="rounded-2xl bg-white border border-[#DFD2CB] divide-y divide-[#DFD2CB]/60 overflow-hidden">
          <button
            type="button"
            onClick={() => pushScreen({ name: "pro_services_manage" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right">
              <p className="text-[13.5px] font-semibold text-[#262124]">
                كتالوج الخدمات وتسعير الفروع
              </p>
              <p className="text-[11.5px] text-[#6E6268]">
                إعداد الباقات والمدد والعربون ومناطق الانتقال
              </p>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "pro_crm" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right">
              <p className="text-[13.5px] font-semibold text-[#262124]">
                سجل العميلات وتاريخ المواعيد (CRM)
              </p>
              <p className="text-[11.5px] text-[#6E6268]">
                ملاحظات وتفضيلات العميلة وتذكير واتساب يدوي
              </p>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "pro_subscription", initialTab: "overview" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right space-y-1">
              <p className="text-[13.5px] font-semibold text-[#262124]">
                إدارة الاشتراك والعمولات والترويج
              </p>
              {brandSub && <SubscriptionStateBadge state={brandSub.state} />}
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "pro_portfolio_manage" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right">
              <p className="text-[13.5px] font-semibold text-[#262124]">
                إدارة معرض الأعمال (Portfolio)
              </p>
              <p className="text-[11.5px] text-[#6E6268]">
                رفع الصور، ربطها بالخدمات، وضبط حقوق النشر
              </p>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          {isCenter && (
            <button
              type="button"
              onClick={() => pushScreen({ name: "pro_branches" })}
              className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
            >
              <div className="text-right">
                <p className="text-[13.5px] font-semibold text-[#262124]">
                  إدارة الفروع والموارد والساعات
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  التجمع الخامس • الشيخ زايد • مصر الجديدة
                </p>
              </div>
              <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
            </button>
          )}

          <button
            type="button"
            onClick={() => pushScreen({ name: "pro_team" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right">
              <p className="text-[13.5px] font-semibold text-[#262124]">
                فريق العمل وصلاحيات الفروع
              </p>
              <p className="text-[11.5px] text-[#6E6268]">
                تخصيص صلاحيات الحجوزات والأسعار والتعاونات بدقة
              </p>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "safety_center" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right">
              <p className="text-[13.5px] font-semibold text-[#262124]">
                مركز الثقة والسلامة والبلاغات
              </p>
              <p className="text-[11.5px] text-[#6E6268]">سياسات الأمان وحقوق المحتوى</p>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "privacy_consents" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right">
              <p className="text-[13.5px] font-semibold text-[#262124]">
                الخصوصية والموافقات واسترداد الحساب
              </p>
              <p className="text-[11.5px] text-[#6E6268]">حماية بيانات العميلات وملكية البراند</p>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>

          <button
            type="button"
            onClick={() => pushScreen({ name: "help_support" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="text-right">
              <p className="text-[13.5px] font-semibold text-[#262124]">المساعدة والدعم الفني</p>
              <p className="text-[11.5px] text-[#6E6268]">
                الأسئلة الشائعة والتواصل مع فريق التشغيل
              </p>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
        </div>
      </div>

      <BottomSheet
        open={editOpen}
        onClose={() => setEditOpen(false)}
        title="تحديث نبذة وهوية البراند"
      >
        <div className="space-y-3.5">
          <textarea
            rows={4}
            value={bioDraft}
            onChange={(e) => setBioDraft(e.target.value)}
            className="w-full p-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              updateBrandProfileInfo(brand.id, { bio: bioDraft });
              setEditOpen(false);
            }}
          >
            حفظ التعديلات
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// Subscreen: Practical, Privacy-Aware Mini CRM List
export const BusinessCRMScreen: React.FC = () => {
  const { crmClients, popScreen, pushScreen } = usePrototype();
  const { isCenter, brand, activeBranch, allowedBranchId } = useActiveBusinessBrand();
  const [query, setQuery] = useState("");
  const [filterType, setFilterType] = useState<"all" | "repeat" | "manual">("all");

  const records = crmClients.filter((c) => {
    if (c.brandId !== brand.id) return false;
    if (isCenter && allowedBranchId && c.branchId && c.branchId !== allowedBranchId) return false;
    if (filterType === "repeat" && c.totalVisits < 2) return false;
    if (filterType === "manual" && c.source !== "whatsapp_manual") return false;
    if (!query.trim()) return true;
    return normalizeArabic(`${c.name} ${c.phone} ${c.notes}`).includes(normalizeArabic(query));
  });

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-16">
      <AppBar
        title="سجل عميلات البراند"
        subtitle={
          allowedBranchId
            ? `عميلات ${activeBranch.district} المصرح لكِ بهن فقط`
            : "سجل عملي بسيط خاص بهذا البراند دون مشاركة مع منافسين"
        }
        onBack={popScreen}
      />
      <div className="p-4 space-y-3.5">
        <SearchField
          value={query}
          onChange={setQuery}
          placeholder="ابحثي باسم العميلة أو رقم الهاتف..."
        />
        <div className="flex gap-2 overflow-x-auto no-scrollbar">
          <FilterChip
            label="كل العميلات"
            active={filterType === "all"}
            onClick={() => setFilterType("all")}
          />
          <FilterChip
            label="عميلات متكررات"
            active={filterType === "repeat"}
            onClick={() => setFilterType("repeat")}
          />
          <FilterChip
            label="حجوزات واتساب وهاتف"
            active={filterType === "manual"}
            onClick={() => setFilterType("manual")}
          />
        </div>

        {records.length === 0 ? (
          <EmptyStateView
            title="لا توجد عميلات مطابقات للبحث"
            description="تُضاف العميلات تلقائياً من حجوزات المنصة أو عند إدخال حجز خارجي."
          />
        ) : (
          records.map((rec) => (
            <div
              key={rec.id}
              onClick={() => pushScreen({ name: "crm_client_detail", clientId: rec.id })}
              className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5 cursor-pointer hover:border-[#AA8065] transition"
            >
              <div className="flex items-center justify-between gap-2 flex-wrap">
                <div className="flex items-center gap-2">
                  <h3 className="text-[14.5px] font-semibold text-[#262124]">{rec.name}</h3>
                  {rec.totalVisits > 1 && (
                    <span className="px-2 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[10px] font-semibold">
                      عميلة متكررة ({rec.totalVisits})
                    </span>
                  )}
                </div>
                <span
                  className={`px-2.5 py-0.5 rounded-full text-[10.5px] font-medium ${
                    rec.source === "in_app"
                      ? "bg-[#E9F3EE] text-[#2C6650]"
                      : "bg-[#EDE5E0] text-[#6E6268]"
                  }`}
                >
                  {rec.source === "in_app" ? "عميلة تطبيق" : "حجز خارجي (بدون حساب)"}
                </span>
              </div>
              {rec.upcomingBookingLabel && (
                <p className="text-[11.5px] font-medium text-[#2B2028] flex items-center gap-1">
                  <Clock className="w-3.5 h-3.5 text-[#AA8065]" />
                  حجز قادم: {rec.upcomingBookingLabel}
                </p>
              )}
              <p className="text-[12px] text-[#6E6268] line-clamp-2">{rec.notes}</p>
              <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between text-[11.5px]">
                <span className="text-[#6E6268]">آخر نشاط: {rec.lastVisitLabel}</span>
                <span className="font-semibold text-[#2B2028] flex items-center gap-0.5">
                  ملف العميلة والتفضيلات <ChevronLeft className="w-3.5 h-3.5" />
                </span>
              </div>
            </div>
          ))
        )}
      </div>
    </div>
  );
};

// Subscreen: Mini CRM Client Details (Appointment History, Preferences, Notes, Upcoming, WhatsApp)
export const BusinessCRMClientDetailScreen: React.FC<{ clientId: string }> = ({ clientId }) => {
  const {
    crmClients,
    bookings,
    services,
    updateCrmClientDetails,
    addManualExternalBooking,
    popScreen,
    pushScreen,
    showToast,
  } = usePrototype();
  const { brand, activeBranch } = useActiveBusinessBrand();

  const client = crmClients.find((c) => c.id === clientId) || crmClients[0];
  const [notesDraft, setNotesDraft] = useState(client.notes);
  const [newPref, setNewPref] = useState("");
  const prefs = client.preferences || [];

  const clientHistory = bookings.filter(
    (b) =>
      b.brandId === brand.id &&
      (b.clientPhone === client.phone || b.clientName.includes(client.name)),
  );
  const brandServices = services.filter((s) => s.brandId === brand.id && s.active);

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title={client.name}
        subtitle="ملف عميلة خاص بالبراند • محمي الخصوصية"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        {/* Client Identity & Repeat Badge */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-start justify-between gap-2">
            <div>
              <h2 className="text-[17px] font-semibold text-[#262124]">{client.name}</h2>
              <p className="text-[12.5px] text-[#6E6268] tabular-nums mt-0.5" dir="ltr">
                {client.phone}
              </p>
            </div>
            <div className="text-left space-y-1">
              <span className="inline-block px-2.5 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[11px] font-semibold">
                {client.totalVisits > 1
                  ? `عميلة دائمة • ${client.totalVisits} زيارات`
                  : "أول زيارة"}
              </span>
              <p className="text-[10.5px] text-[#6E6268]">
                {client.source === "whatsapp_manual"
                  ? "مسجلة يدوياً (بدون حساب منصة)"
                  : "حجزت عبر التطبيق"}
              </p>
            </div>
          </div>

          <div className="grid grid-cols-2 gap-2 pt-1">
            <Button
              size="sm"
              variant="outline"
              icon={<MessageCircle className="w-4 h-4" />}
              onClick={() =>
                showToast(
                  `تم فتح واتساب على جهازكِ لمراسلة ${client.name} يدوياً دون إرسال آلي`,
                  "plum",
                )
              }
            >
              مراسلة واتساب يدوية
            </Button>
            <Button
              size="sm"
              icon={<Plus className="w-4 h-4" />}
              onClick={() => {
                if (!brandServices[0]) return;
                addManualExternalBooking({
                  brandId: brand.id,
                  branchId: activeBranch.id,
                  clientName: client.name,
                  clientPhone: client.phone,
                  serviceId: brandServices[0].id,
                  dateLabel: "الجمعة ٢٠ نوفمبر ٢٠٢٦",
                  timeSlot: "٠٤:٣٠ م",
                });
              }}
            >
              حجز موعد سريع
            </Button>
          </div>
        </div>

        {/* Beauty & Styling Preferences */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[14px] font-semibold text-[#262124]">تفضيلات الإطلالة والخدمة</h3>
          <div className="flex flex-wrap gap-1.5">
            {prefs.map((pr, idx) => (
              <span
                key={idx}
                className="px-2.5 py-1 rounded-full bg-[#F7F3EF] border border-[#DFD2CB] text-[11.5px] text-[#2B2028]"
              >
                {pr}
              </span>
            ))}
          </div>
          <div className="flex items-center gap-2">
            <input
              type="text"
              value={newPref}
              onChange={(e) => setNewPref(e.target.value)}
              placeholder="أضيفي تفضيلاً (مثال: درجات روز هادئة)..."
              className="flex-1 min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
            />
            <Button
              size="sm"
              variant="nude"
              disabled={newPref.trim().length < 2}
              onClick={() => {
                updateCrmClientDetails(client.id, {
                  notes: notesDraft,
                  preferences: [...prefs, newPref.trim()],
                });
                setNewPref("");
              }}
            >
              إضافة
            </Button>
          </div>
        </div>

        {/* Privacy-Safe Notes */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
          <div className="flex items-center justify-between">
            <h3 className="text-[14px] font-semibold text-[#262124]">ملاحظات تحضيرية خاصة</h3>
            <span className="text-[10.5px] text-[#6E6268]">لا تُكشف لأي براند آخر</span>
          </div>
          <textarea
            rows={3}
            value={notesDraft}
            onChange={(e) => setNotesDraft(e.target.value)}
            className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
          />
          <Button
            size="sm"
            variant="outline"
            fullWidth
            onClick={() => updateCrmClientDetails(client.id, { notes: notesDraft })}
          >
            حفظ الملاحظات
          </Button>
        </div>

        {/* Appointment History & Upcoming */}
        <div className="space-y-2.5">
          <h3 className="text-[14.5px] font-semibold text-[#262124]">
            سجل الحجوزات والمواعيد القادمة ({clientHistory.length})
          </h3>
          {clientHistory.map((bk) => (
            <div
              key={bk.id}
              onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}
              className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-1.5 cursor-pointer hover:border-[#AA8065]"
            >
              <div className="flex items-center justify-between">
                <span className="text-[12px] font-bold text-[#2B2028]">
                  {bk.dateLabel} • {bk.timeSlot}
                </span>
                <BookingStatusBadge status={bk.status} />
              </div>
              <p className="text-[12.5px] text-[#262124]">
                {bk.items.map((i) => i.title).join(" + ")} — {formatEgp(bk.totalEgp)}
              </p>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

// Subscreen: Multi-branch Overview & Resource Management (Beauty Center)
export const BusinessBranchesScreen: React.FC<{ isRootTab?: boolean }> = ({
  isRootTab = false,
}) => {
  const {
    bookings,
    sessions,
    popScreen,
    pushScreen,
    resetToTab,
    setSelectedCenterBranchId,
    setRoleSwitcherOpen,
    activeRole,
    showToast,
  } = usePrototype();
  const { brand, activeBranch, allowedBranchId } = useActiveBusinessBrand();

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title="إدارة الفروع والموارد"
        subtitle={`${brand.name} • ${brand.branches.length} فروع مستقلة السعة`}
        onBack={isRootTab ? undefined : popScreen}
        roleBadge={isRootTab ? activeRole : undefined}
        onOpenRoleSwitcher={isRootTab ? () => setRoleSwitcherOpen(true) : undefined}
      />
      <ActiveBranchBanner />
      <div className="p-4 space-y-3.5">
        <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 flex items-center justify-between gap-3">
          <div>
            <p className="text-[12.5px] font-semibold text-[#2B2028]">
              خطة الفروع والاشتراك المتعدد
            </p>
            <p className="text-[11px] text-[#6E6268]">
              الفرع الأساسي + {brand.branches.length - 1} فروع إضافية نشطة
            </p>
          </div>
          <Button
            size="sm"
            variant="outline"
            onClick={() => pushScreen({ name: "pro_subscription", initialTab: "compare" })}
          >
            خطة الفروع
          </Button>
        </div>

        {brand.branches.map((br) => {
          const isSelected = br.id === activeBranch.id;
          const isLocked = Boolean(allowedBranchId && br.id !== allowedBranchId);
          const brBookings = bookings.filter((b) => b.branchId === br.id);
          const brSessions = sessions.filter((s) => s.branchId === br.id);
          return (
            <div
              key={br.id}
              className={`p-4 rounded-2xl bg-white border space-y-3 ${
                isSelected ? "border-[#2B2028] shadow-xs" : "border-[#DFD2CB]"
              }`}
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="text-[15px] font-semibold text-[#262124]">{br.name}</h3>
                  <p className="text-[12px] text-[#6E6268] mt-0.5">{br.address}</p>
                </div>
                {isSelected && (
                  <span className="px-2.5 py-0.5 rounded-full bg-[#2B2028] text-white text-[10.5px]">
                    الفرع النشط
                  </span>
                )}
                {isLocked && (
                  <span className="px-2.5 py-0.5 rounded-full bg-[#EDE5E0] text-[#6E6268] text-[10.5px] flex items-center gap-1">
                    <Lock className="w-3 h-3" /> مقيد الصلاحية
                  </span>
                )}
              </div>

              <div className="grid grid-cols-3 gap-2 text-center text-[11.5px]">
                <div className="p-2 rounded-xl bg-[#F7F3EF]">
                  <p className="font-bold text-[#2B2028] tabular-nums">{br.studioChairs}</p>
                  <p className="text-[#6E6268]">كراسي تجهيز</p>
                </div>
                <div className="p-2 rounded-xl bg-[#F7F3EF]">
                  <p className="font-bold text-[#2B2028] tabular-nums">{br.vipRooms}</p>
                  <p className="text-[#6E6268]">جناح خاص</p>
                </div>
                <div className="p-2 rounded-xl bg-[#F7F3EF]">
                  <p className="font-bold text-[#2B2028]">
                    {isLocked ? "محجوب" : `${brBookings.length} موعد`}
                  </p>
                  <p className="text-[#6E6268]">حجوزات الفرع</p>
                </div>
              </div>

              {!isLocked && brSessions.length > 0 && (
                <div className="p-2.5 rounded-xl bg-[#F4ECE5] text-[11.5px] text-[#2B2028]">
                  تعاون نشط يحجز مورد التصوير المشترك ({brSessions[0].dateLabel}) دون السماح بحجز
                  مزدوج صامت.
                </div>
              )}

              <p className="text-[12px] text-[#AA8065]">{br.workingHours}</p>

              <div className="grid grid-cols-2 gap-2">
                {!isSelected ? (
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => {
                      setSelectedCenterBranchId(br.id);
                      showToast(`تم اختيار ${br.name}`, "plum");
                    }}
                  >
                    اختيار الفرع
                  </Button>
                ) : (
                  <Button size="sm" onClick={() => resetToTab("pro_calendar")}>
                    تقويم موارد الفرع
                  </Button>
                )}
                <Button size="sm" variant="nude" onClick={() => pushScreen({ name: "pro_team" })}>
                  صلاحيات الفريق
                </Button>
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
};

// Subscreen: Team Members & Granular Branch-Level Permissions (PRD FR-B04)
export const BusinessTeamPermissionsScreen: React.FC = () => {
  const { popScreen, inviteTeamMember, toggleTeamPermission } = usePrototype();
  const { brand, activeBranch } = useActiveBusinessBrand();
  const [inviteOpen, setInviteOpen] = useState(false);
  const [newMemberName, setNewMemberName] = useState("");
  const [newMemberRole, setNewMemberRole] = useState("منسقة حجوزات فرع");
  const [newMemberPhone, setNewMemberPhone] = useState("");

  const permLabels: { key: keyof (typeof brand.team)[0]["permissions"]; label: string }[] = [
    { key: "bookings", label: "إدارة الحجوزات" },
    { key: "deposits", label: "تأكيد العربون" },
    { key: "services", label: "الخدمات" },
    { key: "pricing", label: "تعديل الأسعار" },
    { key: "portfolio", label: "معرض الأعمال" },
    { key: "collaborations", label: "التعاونات والموديلز" },
  ];

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-16">
      <AppBar
        title="فريق العمل وصلاحيات الفروع"
        subtitle="صلاحيات التعاونات مستقلة تماماً عن صلاحيات الحجوزات"
        onBack={popScreen}
        trailing={
          <Button
            size="sm"
            icon={<UserPlus className="w-4 h-4" />}
            onClick={() => setInviteOpen(true)}
          >
            دعوة عضوة
          </Button>
        }
      />
      <div className="p-4 space-y-3.5">
        {brand.team.map((member) => {
          const assignedNames = brand.branches
            .filter((b) => member.assignedBranchIds.includes(b.id))
            .map((b) => b.district)
            .join("، ");
          return (
            <div
              key={member.id}
              className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3"
            >
              <div className="flex items-start justify-between">
                <div>
                  <h3 className="text-[14.5px] font-semibold text-[#262124]">{member.name}</h3>
                  <p className="text-[12px] text-[#AA8065]">{member.roleTitle}</p>
                  <p className="text-[11.5px] text-[#6E6268] mt-0.5">
                    النطاق المسموح: {assignedNames}
                  </p>
                </div>
                <span className="text-[11.5px] text-[#6E6268] tabular-nums" dir="ltr">
                  {member.phone}
                </span>
              </div>

              <div className="flex flex-wrap gap-1.5 pt-2 border-t border-[#DFD2CB]/60">
                {permLabels.map((p) => {
                  const enabled = member.permissions[p.key];
                  return (
                    <button
                      key={p.key}
                      type="button"
                      onClick={() => toggleTeamPermission(brand.id, member.id, p.key)}
                      className={`px-2.5 py-1 rounded-lg text-[11px] font-medium border transition ${
                        enabled
                          ? "bg-[#2B2028] text-white border-[#2B2028]"
                          : "bg-[#F7F3EF] text-[#6E6268] border-[#DFD2CB]"
                      }`}
                    >
                      {enabled ? "✓ " : "+ "}
                      {p.label}
                    </button>
                  );
                })}
              </div>
            </div>
          );
        })}
      </div>

      <BottomSheet
        open={inviteOpen}
        onClose={() => setInviteOpen(false)}
        title="دعوة مديرة فرع أو منسقة حجوزات"
        subtitle={`تُربط الدعوة بـ ${activeBranch.name}`}
      >
        <div className="space-y-3.5">
          <input
            type="text"
            value={newMemberName}
            onChange={(e) => setNewMemberName(e.target.value)}
            placeholder="الاسم الكامل"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <input
            type="text"
            value={newMemberRole}
            onChange={(e) => setNewMemberRole(e.target.value)}
            placeholder="المسمى الوظيفي"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <input
            type="tel"
            dir="ltr"
            value={newMemberPhone}
            onChange={(e) => setNewMemberPhone(e.target.value)}
            placeholder="01099887766"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            disabled={newMemberName.trim().length < 2}
            onClick={() => {
              inviteTeamMember(brand.id, {
                name: newMemberName.trim(),
                roleTitle: newMemberRole,
                phone: newMemberPhone || "01099887766",
                assignedBranchIds: [activeBranch.id],
                permissions: {
                  bookings: true,
                  deposits: true,
                  services: false,
                  pricing: false,
                  portfolio: false,
                  collaborations: false,
                },
              });
              setNewMemberName("");
              setInviteOpen(false);
            }}
          >
            إرسال الدعوة وتفعيل الصلاحيات المحددة
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// Subscreen: Brand Portfolio Management (PRD FR-B09 & FR-B12 Rights Check)
export const BusinessPortfolioManageScreen: React.FC<{ isRootTab?: boolean }> = ({
  isRootTab = false,
}) => {
  const {
    activeRole,
    portfolio,
    services,
    addPortfolioItem,
    popScreen,
    pushScreen,
    switchRole,
    setRoleSwitcherOpen,
  } = usePrototype();
  const { brand, activeBranch } = useActiveBusinessBrand();

  const [uploadOpen, setUploadOpen] = useState(false);
  const [title, setTitle] = useState("");
  const [caption, setCaption] = useState("");
  const [category, setCategory] = useState<ServiceCategory>("زفاف وعرائس");
  const [linkedSrv, setLinkedSrv] = useState("");
  const [rightsChecked, setRightsChecked] = useState(true);
  const [fromCollabRights, setFromCollabRights] = useState(true);

  const items = portfolio.filter((p) => p.ownerType === "brand" && p.ownerId === brand.id);
  const brandServices = services.filter((s) => s.brandId === brand.id);

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title="إدارة معرض أعمال البراند"
        subtitle="اربطي كل إطلالة بخدمة قابلة للحجز"
        onBack={isRootTab ? undefined : popScreen}
        roleBadge={isRootTab ? activeRole : undefined}
        onOpenRoleSwitcher={isRootTab ? () => setRoleSwitcherOpen(true) : undefined}
        trailing={
          <Button size="sm" icon={<Plus className="w-4 h-4" />} onClick={() => setUploadOpen(true)}>
            إضافة عمل
          </Button>
        }
      />
      <ActiveBranchBanner />
      <div className="p-4 space-y-4">
        <div className="p-3.5 rounded-xl bg-[#F4ECE5] border border-[#AA8065]/35 text-[12px] text-[#2B2028] leading-relaxed">
          قاعدة حقوق المحتوى: لا تُنشر صور جلسات الـ Collaboration في المعرض إلا إذا كانت موافقة
          استخدام Portfolio مفعّلة من جميع المشاركات وحقوق المصور محفوظة.
        </div>

        <div className="grid grid-cols-2 gap-3">
          {items.map((it) => {
            const srv = it.linkedServiceId
              ? brandServices.find((s) => s.id === it.linkedServiceId)
              : undefined;
            return (
              <div
                key={it.id}
                className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden flex flex-col justify-between"
              >
                <div>
                  <img src={it.imageUrl} alt={it.title} className="w-full h-40 object-cover" />
                  <div className="p-3 space-y-1">
                    <p className="text-[12.5px] font-semibold text-[#262124] truncate">
                      {it.title}
                    </p>
                    <p className="text-[11px] text-[#AA8065] truncate">
                      {srv ? `مرتبط بـ: ${srv.title}` : "عرض فني غير مرتبط بخدمة"}
                    </p>
                  </div>
                </div>
                <div className="px-3 pb-3">
                  <button
                    type="button"
                    onClick={() => {
                      switchRole("client");
                      pushScreen({ name: "portfolio_detail", portfolioId: it.id });
                    }}
                    className="w-full py-1.5 rounded-lg bg-[#F7F3EF] border border-[#DFD2CB] text-[11px] font-medium text-[#2B2028] flex items-center justify-center gap-1 hover:border-[#2B2028]"
                  >
                    <Eye className="w-3.5 h-3.5 text-[#AA8065]" />
                    معاينة في اكتشاف العميلة
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      </div>

      <BottomSheet
        open={uploadOpen}
        onClose={() => setUploadOpen(false)}
        title="رفع عمل جديد وربطه بخدمة قابلة للحجز"
        subtitle="يظهر فوراً في اكتشاف العميلة عند الإقرار بحقوق النشر (Flow H)"
      >
        <div className="space-y-3.5">
          <input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="عنوان الإطلالة (مثال: مكياج عروس مخملي)"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <textarea
            rows={2}
            value={caption}
            onChange={(e) => setCaption(e.target.value)}
            placeholder="وصف قصير للإطلالة والإضاءة..."
            className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <select
            value={category}
            onChange={(e) => setCategory(e.target.value as ServiceCategory)}
            className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          >
            {["زفاف وعرائس", "سواريه وخطوبة", "تصوير تحريري", "شعر وتصفيف", "عناية بالبشرة"].map(
              (c) => (
                <option key={c} value={c}>
                  {c}
                </option>
              ),
            )}
          </select>
          <select
            value={linkedSrv}
            onChange={(e) => setLinkedSrv(e.target.value)}
            className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          >
            <option value="">بدون ربط بخدمة (يُظهر زر «عرض الخدمات» المحايد)</option>
            {brandServices.map((s) => (
              <option key={s.id} value={s.id}>
                {s.title}
              </option>
            ))}
          </select>
          <label className="flex items-start gap-2.5 p-3 rounded-xl bg-white border border-[#DFD2CB] text-[12px] cursor-pointer">
            <input
              type="checkbox"
              checked={fromCollabRights}
              onChange={(e) => setFromCollabRights(e.target.checked)}
              className="mt-1 accent-[#2B2028]"
            />
            <span>نتج هذا العمل عن تعاون موثّق الحقوق داخل المنصة (اختياري).</span>
          </label>
          <label className="flex items-start gap-2.5 p-3 rounded-xl bg-[#F4ECE5] text-[12px] cursor-pointer">
            <input
              type="checkbox"
              checked={rightsChecked}
              onChange={(e) => setRightsChecked(e.target.checked)}
              className="mt-1 accent-[#2B2028]"
            />
            <span>أُقرّ بامتلاك حقوق النشر وموافقة جميع الظاهرات في الصورة وحقوق المصور.</span>
          </label>
          <div className="grid grid-cols-1 gap-2">
            <Button
              fullWidth
              disabled={!rightsChecked || title.trim().length < 3}
              onClick={() => {
                const created = addPortfolioItem({
                  ownerId: brand.id,
                  ownerType: "brand",
                  title: title.trim(),
                  caption: caption || "إطلالة احترافية من أعمال الاستوديو.",
                  category,
                  linkedServiceId: linkedSrv || undefined,
                  branchId: activeBranch.id,
                  collaborationTag: fromCollabRights ? "تعاون موثّق الحقوق" : undefined,
                });
                setTitle("");
                setCaption("");
                setUploadOpen(false);
                switchRole("client");
                pushScreen({ name: "portfolio_detail", portfolioId: created.id });
              }}
            >
              نشر ومعاينة الإطلالة فوراً كعميلة
            </Button>
          </div>
        </div>
      </BottomSheet>
    </div>
  );
};
