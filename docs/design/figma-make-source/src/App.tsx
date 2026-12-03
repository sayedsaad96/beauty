import React, { useState } from "react";
import {
  BatteryCharging,
  Bookmark,
  BookOpen,
  Building2,
  Calendar,
  Camera,
  Compass,
  FileCheck,
  Home,
  Image as ImageIcon,
  Layers,
  Monitor,
  MoreHorizontal,
  Play,
  Search,
  ShieldAlert,
  Signal,
  Smartphone,
  Sparkles,
  User,
  Wifi,
  X,
} from "lucide-react";
import { AdminConsoleApp } from "./components/admin/AdminConsoleApp";
import { UnifiedProjectOverview } from "./components/overview/UnifiedProjectOverview";
import { FutureCommerceRoadmap } from "./components/roadmap/FutureCommerceRoadmap";
import {
  BusinessBrandManageScreen,
  BusinessBranchesScreen,
  BusinessCalendarScreen,
  BusinessCRMClientDetailScreen,
  BusinessCRMScreen,
  BusinessDashboardScreen,
  BusinessPortfolioManageScreen,
  BusinessServicesCatalogScreen,
  BusinessTeamPermissionsScreen,
} from "./components/screens/BusinessScreens";
import {
  BookingDetailScreen,
  BookingSuccessScreen,
  BrandProfileScreen,
  ClientBookingsListScreen,
  ClientBookingWizardScreen,
  ClientExploreScreen,
  ClientFavoritesScreen,
  ClientHomeScreen,
  PortfolioDetailScreen,
} from "./components/screens/ClientScreens";
import {
  BusinessCollaborationsTabScreen,
  CollaborationAgreementDetailScreen,
  CreateCastingCallScreen,
  ManageCastingApplicationsScreen,
  ModelDirectoryScreen,
  MultiModelSessionDetailScreen,
  ProfessionalModelProfileScreen,
  RepeatCollaborationInviteScreen,
} from "./components/screens/CollaborationsBusinessScreens";
import {
  ModelApplicationsScreen,
  ModelCastingDetailScreen,
  ModelCastingsDiscoverScreen,
  ModelOpenToCollabEditScreen,
  ModelPortfolioTabScreen,
  ModelProfileTabScreen,
  ModelScheduleScreen,
} from "./components/screens/ModelScreens";
import {
  AccountRecoveryScreen,
  GlobalModalsAndSheets,
  HelpAndSupportScreen,
  ModerationAndAppealsScreen,
  NotificationsInboxScreen,
  OnboardingFlowScreens,
  PrivacyAndConsentsScreen,
  RestrictedRouteScreen,
  SafetyCenterScreen,
  SharedAccountScreen,
} from "./components/screens/OnboardingAuthScreens";
import { SubscriptionAndGrowthScreen } from "./components/screens/SubscriptionGrowthScreens";
import { BottomSheet, getRoleLabelAr, Wordmark } from "./components/ui/DesignSystem";
import { REQUIRED_ANDROID_FLOWS } from "./data/adminAndRetentionData";
import { PrototypeProvider, usePrototype } from "./store/PrototypeContext";
import { GuidedFlowId, ServiceCategory, UserRole } from "./types/prototype";

const FLOW_DEFINITIONS: {
  id: GuidedFlowId;
  title: string;
  desc: string;
  steps: string;
}[] = [
  {
    id: "A",
    title: "Flow A — حجز العميلة من الإطلالة (Portfolio → Booking)",
    desc: "اكتشاف الإطلالة ← تفاصيل اللوك والخدمة ← الفرع والموعد ← OTP للضيفة ← حالة الحجز والعربون.",
    steps: "تفاصيل الإطلالة ← احجزي موعدك ← الفرع والوقت ← المراجعة وOTP ← حالة الحجز",
  },
  {
    id: "B",
    title: "Flow B — نظام الأعمال اليومي لخبيرة المكياج",
    desc: "لوحة مواعيد النهارده ← إضافة حجز خارجي واتساب ← التقويم الموحّد ← تعديل/جدولة ← ملف العميلة.",
    steps: "لوحة الخبيرة ← إضافة حجز خارجي ← التقويم (يوم/أسبوع) ← تفاصيل العميلة في CRM",
  },
  {
    id: "C",
    title: "Flow C — إدارة البيوتي سنتر متعدد الفروع والصلاحيات",
    desc: "ملخص الفروع ← التبديل بين التجمع وزايد والكوربة ← تقويم الموارد ← عزل صلاحيات المديرة والفريق.",
    steps: "نظرة السنتر ← اختيار الفرع ← تقويم الموارد ← إدارة الحجز وصلاحيات الفريق",
  },
  {
    id: "D",
    title: "Flow D — رحلة الموديل في الـ Casting والتحقق عند التأكيد",
    desc: "استعراض الفرصة ← تقديم مجاني بدون سيلفي ← عرض اتفاق فردي ← «تم التحقق من الصورة» ← تأكيد.",
    steps: "اكتشاف الفرصة ← قدّمي مجاناً ← طلباتي ← الاتفاق الفردي ← فحص الصورة الحية والتأكيد",
  },
  {
    id: "E",
    title: "Flow E — جلسة تعاون واحدة تضم ٣ موديلز باتفاقات مستقلة",
    desc: "جلسة تصوير مشتركة المورد مع ٣ بطاقات مستقلة في الأجر والموعد والحقوق والتسليم والتقييم.",
    steps: "الجلسة المشتركة (٣ موديلز) ← الاتفاق المستقل ← تسليم الرابط الخارجي ← تقييم متبادل",
  },
  {
    id: "F",
    title: "Flow F — مصفوفة حقوق استخدام الصور وإعادة الاعتماد",
    desc: "فتح الاتفاق ← ٤ أذونات مستقلة (الإعلانات مغلقة افتراضياً) ← تعديل يرفع الإصدار ← طلب تعديل مخرجات.",
    steps: "تفاصيل التعاون ← مصفوفة الحقوق الأربعة ← تعديل وإصدار نسخة جديدة ← مراجعة المخرجات",
  },
  {
    id: "G",
    title: "Flow G — الاشتراكات التجريبية وشفافية مصادر الحجوزات",
    desc: "مقارنة الباقات بأسعار قابلة للتعديل ← بدء التجربة ← ترقية/إلغاء/انتهاء مع بقاء السجلات متاحة.",
    steps: "مقارنة الباقات ← تفعيل التجربة ١٤ يوماً ← سجل مصادر الحجوزات والاعتراض ← حالة الانتهاء",
  },
  {
    id: "H",
    title: "Flow H — تحويل المعرض إلى حجز (Portfolio Conversion)",
    desc: "رفع عمل مصرح به ← ربطه بخدمة نشطة ← ظهوره في اكتشاف العميلة ← فتح اللوك وبدء الحجز.",
    steps: "معرض الخبيرة ← إضافة عمل وربط خدمة ← معاينة في اكتشاف العميلة ← احجزي موعدك",
  },
  {
    id: "I",
    title: "Flow I — السلامة والإبلاغ وتقييد الإعلانات المخالفة",
    desc: "الإبلاغ عن Casting مشبوه ← متابعة البلاغ ← قرار تقييد الإعلان وقائياً ← الفصل أو الالتماس.",
    steps: "فرصة مشبوهة ← زر الإبلاغ ← مركز متابعة البلاغات ← تقييد الإعلان وإغلاق البلاغ",
  },
];

const AndroidBottomNav: React.FC = () => {
  const { activeRole, activeTab, resetToTab } = usePrototype();

  const navItems =
    activeRole === "guest" || activeRole === "client"
      ? [
          { id: "home", label: "اكتشفي", icon: Home },
          { id: "explore", label: "بحث", icon: Search },
          { id: "bookings", label: "حجوزاتي", icon: Calendar },
          { id: "favorites", label: "المحفوظات", icon: Bookmark },
          { id: "account", label: "حسابي", icon: User },
        ]
      : activeRole === "makeup_artist"
        ? [
            { id: "pro_home", label: "نظرة عامة", icon: Home },
            { id: "pro_calendar", label: "التقويم", icon: Calendar },
            { id: "pro_portfolio", label: "المعرض", icon: ImageIcon },
            { id: "pro_collabs", label: "التعاونات", icon: Sparkles },
            { id: "pro_brand", label: "المزيد", icon: MoreHorizontal },
          ]
        : activeRole === "beauty_center"
          ? [
              { id: "pro_home", label: "نظرة عامة", icon: Home },
              { id: "pro_calendar", label: "التقويم", icon: Calendar },
              { id: "pro_branches", label: "الفروع", icon: Building2 },
              { id: "pro_collabs", label: "التعاونات", icon: Sparkles },
              { id: "pro_brand", label: "المزيد", icon: MoreHorizontal },
            ]
          : [
              { id: "model_castings", label: "الفرص", icon: Sparkles },
              { id: "model_applications", label: "طلباتي", icon: FileCheck },
              { id: "model_portfolio", label: "أعمالي", icon: Camera },
              { id: "model_schedule", label: "تعاوناتي", icon: Calendar },
              { id: "model_account", label: "ملفي", icon: User },
            ];

  return (
    <nav
      aria-label="التنقل السفلي"
      className="relative shrink-0 bg-white/95 backdrop-blur-md border-t border-[#DFD2CB]/70 px-1.5 pt-1.5 pb-1 grid grid-cols-5 shadow-[0_-8px_24px_rgba(43,32,40,0.05)]"
    >
      <span className="absolute top-0 inset-x-10 hairline-gold opacity-60" aria-hidden="true" />
      {navItems.map((item) => {
        const Icon = item.icon;
        const active = activeTab === item.id;
        return (
          <button
            key={item.id}
            type="button"
            onClick={() => resetToTab(item.id)}
            aria-current={active ? "page" : undefined}
            className="min-h-[54px] flex flex-col items-center justify-center gap-1 rounded-xl transition active:scale-95"
          >
            <span
              className={`relative px-3.5 py-1 rounded-full transition-all duration-300 ${
                active
                  ? "bg-[linear-gradient(135deg,#3D2E39,#2B2028)] text-[#F3DCCB] shadow-[0_6px_14px_rgba(43,32,40,0.25)]"
                  : "text-[#6E6268] hover:text-[#262124]"
              }`}
            >
              <Icon className="w-[17px] h-[17px]" strokeWidth={active ? 1.9 : 1.6} />
              {active && (
                <span className="absolute -bottom-[3px] left-1/2 -translate-x-1/2 w-1 h-1 rounded-full bg-[#E8CDB8]" />
              )}
            </span>
            <span
              className={`text-[10.5px] leading-none ${
                active ? "font-semibold text-[#2B2028]" : "font-normal text-[#6E6268]"
              }`}
            >
              {item.label}
            </span>
          </button>
        );
      })}
    </nav>
  );
};

const AndroidAppViewport: React.FC = () => {
  const {
    onboardingStage,
    setOnboardingStage,
    activeRole,
    switchRole,
    activeTab,
    currentScreen,
    screenStack,
    popScreen,
    resetToTab,
    toasts,
    activeGuidedFlow,
    clearGuidedFlow,
    launchGuidedFlow,
    activeAndroidFlow,
    clearAndroidFlow,
    launchAndroidRequiredFlow,
    setDesignSystemOpen,
    setArchitectureInventoryOpen,
  } = usePrototype();

  const [exploreCategory, setExploreCategory] = useState<ServiceCategory | undefined>(undefined);
  const [mobileFlowsSheetOpen, setMobileFlowsSheetOpen] = useState(false);

  const activeFlowDef = activeGuidedFlow
    ? FLOW_DEFINITIONS.find((f) => f.id === activeGuidedFlow)
    : undefined;
  const activeV13FlowDef = activeAndroidFlow
    ? REQUIRED_ANDROID_FLOWS.find((f) => f.id === activeAndroidFlow)
    : undefined;

  const renderMainContent = () => {
    if (onboardingStage !== "app") {
      return <OnboardingFlowScreens />;
    }

    // Subscreen Stack Routing
    if (currentScreen.name !== "root") {
      switch (currentScreen.name) {
        case "portfolio_detail":
          return <PortfolioDetailScreen portfolioId={currentScreen.portfolioId} />;
        case "brand_profile":
          return (
            <BrandProfileScreen
              brandId={currentScreen.brandId}
              initialBranchId={currentScreen.initialBranchId}
            />
          );
        case "booking_wizard":
          return (
            <ClientBookingWizardScreen
              brandId={currentScreen.brandId}
              preselectedServiceId={currentScreen.preselectedServiceId}
              branchId={currentScreen.branchId}
              sourcePortfolioId={currentScreen.sourcePortfolioId}
              rebookFromBookingId={currentScreen.rebookFromBookingId}
            />
          );
        case "booking_success":
          return <BookingSuccessScreen bookingId={currentScreen.bookingId} />;
        case "booking_detail":
          return <BookingDetailScreen bookingId={currentScreen.bookingId} />;
        case "pro_crm":
          return <BusinessCRMScreen />;
        case "crm_client_detail":
          return <BusinessCRMClientDetailScreen clientId={currentScreen.clientId} />;
        case "pro_branches":
          return <BusinessBranchesScreen />;
        case "pro_team":
          return <BusinessTeamPermissionsScreen />;
        case "pro_portfolio_manage":
          return <BusinessPortfolioManageScreen />;
        case "pro_services_manage":
          return <BusinessServicesCatalogScreen showBack />;
        case "pro_subscription":
          return <SubscriptionAndGrowthScreen initialTab={currentScreen.initialTab} />;
        case "collab_model_directory":
          if (activeRole === "client" || activeRole === "guest") {
            return <RestrictedRouteScreen reason="client_to_model" />;
          }
          return <ModelDirectoryScreen />;
        case "collab_model_detail":
          if (activeRole === "client" || activeRole === "guest") {
            return <RestrictedRouteScreen reason="client_to_model" />;
          }
          return <ProfessionalModelProfileScreen modelId={currentScreen.modelId} />;
        case "collab_create_casting":
          return <CreateCastingCallScreen />;
        case "collab_repeat_invite":
          return (
            <RepeatCollaborationInviteScreen
              preselectedModelId={currentScreen.preselectedModelId}
            />
          );
        case "collab_casting_manage":
          return <ManageCastingApplicationsScreen castingId={currentScreen.castingId} />;
        case "collab_session_detail":
          return <MultiModelSessionDetailScreen sessionId={currentScreen.sessionId} />;
        case "collab_agreement_detail":
          return <CollaborationAgreementDetailScreen agreementId={currentScreen.agreementId} />;
        case "model_casting_detail":
          return <ModelCastingDetailScreen castingId={currentScreen.castingId} />;
        case "model_open_collab_edit":
          return <ModelOpenToCollabEditScreen />;
        case "model_profile_preview":
          return <ProfessionalModelProfileScreen modelId="model-mariam" />;
        case "notifications_inbox":
          return <NotificationsInboxScreen />;
        case "safety_center":
          return <SafetyCenterScreen />;
        case "moderation_center":
          return <ModerationAndAppealsScreen />;
        case "privacy_consents":
          return <PrivacyAndConsentsScreen />;
        case "help_support":
          return <HelpAndSupportScreen />;
        case "account_recovery":
          return <AccountRecoveryScreen />;
        case "restricted_access":
          return <RestrictedRouteScreen reason={currentScreen.reason} />;
      }
    }

    // Root Bottom Tab Views per Role
    if (activeRole === "guest" || activeRole === "client") {
      if (activeTab === "home") {
        return (
          <ClientHomeScreen
            onJumpToExploreCategory={(cat) => {
              setExploreCategory(cat);
              resetToTab("explore");
            }}
          />
        );
      }
      if (activeTab === "explore") {
        return <ClientExploreScreen initialCategory={exploreCategory} />;
      }
      if (activeTab === "favorites") return <ClientFavoritesScreen />;
      if (activeTab === "bookings") return <ClientBookingsListScreen />;
      return <SharedAccountScreen />;
    }

    if (activeRole === "makeup_artist" || activeRole === "beauty_center") {
      if (activeTab === "pro_home") return <BusinessDashboardScreen />;
      if (activeTab === "pro_calendar") return <BusinessCalendarScreen />;
      if (activeTab === "pro_portfolio") return <BusinessPortfolioManageScreen isRootTab />;
      if (activeTab === "pro_branches") return <BusinessBranchesScreen isRootTab />;
      if (activeTab === "pro_services") return <BusinessServicesCatalogScreen />;
      if (activeTab === "pro_collabs") return <BusinessCollaborationsTabScreen />;
      return <BusinessBrandManageScreen />;
    }

    // Model Experience
    if (activeTab === "model_castings") return <ModelCastingsDiscoverScreen />;
    if (activeTab === "model_applications") return <ModelApplicationsScreen />;
    if (activeTab === "model_schedule") return <ModelScheduleScreen />;
    if (activeTab === "model_portfolio") return <ModelPortfolioTabScreen />;
    return <ModelProfileTabScreen />;
  };

  const handleAndroidBack = () => {
    if (onboardingStage !== "app") {
      if (onboardingStage === "welcome") setOnboardingStage("splash");
      else setOnboardingStage("welcome");
      return;
    }
    if (screenStack.length > 1) {
      popScreen();
    }
  };

  return (
    <div
      dir="rtl"
      className="relative w-full h-[100dvh] md:w-[393px] md:h-[852px] bg-[#F7F3EF] md:rounded-[44px] md:border-[8px] md:border-[#221A20] md:shadow-[0_28px_80px_rgba(38,33,36,0.34)] flex flex-col overflow-hidden shrink-0"
    >
      {/* Android System Status Bar */}
      <div
        dir="ltr"
        className="h-7 px-5 bg-[#2B2028] text-[#F7F3EF] flex items-center justify-between text-[11px] font-medium shrink-0 select-none"
      >
        <div className="flex items-center gap-2">
          <span className="tabular-nums">10:42</span>
          <button
            type="button"
            onClick={() => setMobileFlowsSheetOpen(true)}
            className="lg:hidden px-2 py-0.5 rounded-full bg-[#AA8065] text-[10px] text-white font-sans"
            dir="rtl"
          >
            المسارات (١–١٠)
          </button>
        </div>
        <span className="hidden md:block w-3 h-3 rounded-full bg-[#151014] border border-white/10" />
        <div className="flex items-center gap-1.5 opacity-90">
          <Signal className="w-3 h-3" />
          <Wifi className="w-3 h-3" />
          <BatteryCharging className="w-3.5 h-3.5" />
        </div>
      </div>

      {/* Toast Feedback Overlay */}
      {toasts.length > 0 && (
        <div className="absolute top-10 right-3 left-3 z-50 space-y-1.5 pointer-events-none">
          {toasts.map((t) => {
            const toneCls =
              t.tone === "success"
                ? "bg-[#2C6650] text-white"
                : t.tone === "warning"
                  ? "bg-[#94601E] text-white"
                  : t.tone === "danger"
                    ? "bg-[#9B3737] text-white"
                    : "bg-[#2B2028] text-[#F7F3EF]";
            return (
              <div
                key={t.id}
                className={`px-3.5 py-2.5 rounded-2xl shadow-[0_12px_30px_rgba(38,33,36,0.25)] text-[12px] font-medium leading-snug border border-white/10 animate-toast ${toneCls}`}
              >
                {t.title}
              </div>
            );
          })}
        </div>
      )}

      {/* Active Guided Flow Helper Strip */}
      {(activeV13FlowDef || activeFlowDef) && onboardingStage === "app" && (
        <div className="px-3.5 py-2 bg-[#F4ECE5] border-b border-[#AA8065]/40 flex items-center justify-between gap-2 shrink-0">
          <div className="min-w-0">
            <p className="text-[10.5px] font-semibold text-[#2B2028] truncate">
              {activeV13FlowDef ? activeV13FlowDef.title : activeFlowDef?.title}
            </p>
            <p className="text-[10px] text-[#6E6268] truncate">
              {activeV13FlowDef ? activeV13FlowDef.desc : activeFlowDef?.steps}
            </p>
          </div>
          <button
            type="button"
            aria-label="إخفاء شريط المسار"
            onClick={() => {
              clearAndroidFlow();
              clearGuidedFlow();
            }}
            className="w-6 h-6 rounded-full bg-white flex items-center justify-center text-[#6E6268] shrink-0"
          >
            <X className="w-3.5 h-3.5" />
          </button>
        </div>
      )}

      {/* Scrollable Screen Body */}
      <main className="flex-1 overflow-y-auto thin-scrollbar relative">
        <div
          key={`${onboardingStage}-${activeRole}-${activeTab}-${screenStack.length}-${currentScreen.name}`}
          className="animate-screen min-h-full"
        >
          {renderMainContent()}
        </div>
      </main>

      {/* Role-Specific Bottom Navigation */}
      {onboardingStage === "app" && currentScreen.name === "root" && <AndroidBottomNav />}

      {/* Global Sheets & Live Selfie Verification Overlay */}
      <GlobalModalsAndSheets />

      {/* Compact Viewport Guided Flows & Role Launcher Sheet (< lg) */}
      <BottomSheet
        open={mobileFlowsSheetOpen}
        onClose={() => setMobileFlowsSheetOpen(false)}
        title="دليل المسارات التفاعلية وتبديل الدور"
        subtitle="انتقلي بضغطة واحدة لاختبار أي تجربة أو مسار"
      >
        <div className="space-y-4">
          <div className="flex flex-wrap gap-1.5">
            {(["guest", "client", "makeup_artist", "beauty_center", "model"] as UserRole[]).map(
              (r) => (
                <button
                  key={r}
                  type="button"
                  onClick={() => {
                    switchRole(r);
                    setMobileFlowsSheetOpen(false);
                  }}
                  className={`px-2.5 py-1.5 rounded-xl text-[11.5px] font-medium border ${
                    activeRole === r
                      ? "bg-[#2B2028] text-white border-[#2B2028]"
                      : "bg-white text-[#262124] border-[#DFD2CB]"
                  }`}
                >
                  {getRoleLabelAr(r)}
                </button>
              ),
            )}
          </div>
          <div className="space-y-2">
            {REQUIRED_ANDROID_FLOWS.map((fl) => (
              <button
                key={fl.id}
                type="button"
                onClick={() => {
                  launchAndroidRequiredFlow(fl.id);
                  setMobileFlowsSheetOpen(false);
                }}
                className={`w-full text-right p-3 rounded-2xl border space-y-1 ${
                  activeAndroidFlow === fl.id
                    ? "bg-white border-[#2B2028]"
                    : "bg-white/80 border-[#DFD2CB]"
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[12.5px] font-semibold text-[#262124]">{fl.title}</span>
                  <Play className="w-3.5 h-3.5 text-[#AA8065] shrink-0" />
                </div>
                <p className="text-[11px] text-[#6E6268]">{fl.desc}</p>
              </button>
            ))}
          </div>
          <div className="grid grid-cols-2 gap-2">
            <button
              type="button"
              onClick={() => {
                setMobileFlowsSheetOpen(false);
                setDesignSystemOpen(true);
              }}
              className="p-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[11.5px] font-medium text-[#2B2028]"
            >
              نظام التصميم وحالات UI
            </button>
            <button
              type="button"
              onClick={() => {
                setMobileFlowsSheetOpen(false);
                setArchitectureInventoryOpen(true);
              }}
              className="p-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[11.5px] font-medium text-[#2B2028]"
            >
              فهرس الشاشات (١١ قسماً)
            </button>
          </div>
        </div>
      </BottomSheet>

      {/* Android System Navigation Bar (with Working Back Action!) */}
      <div
        dir="ltr"
        className="h-6 px-10 bg-white border-t border-[#DFD2CB]/60 flex items-center justify-between text-[#6E6268] shrink-0 select-none"
      >
        <button
          type="button"
          onClick={handleAndroidBack}
          title="Android Back"
          className="text-[11px] px-2 hover:text-[#2B2028]"
        >
          ◁
        </button>
        <span className="w-24 h-1 rounded-full bg-[#2B2028]/35" />
        <span className="text-[10px] opacity-60">▢</span>
      </div>
    </div>
  );
};

const DesktopPrototypeDirector: React.FC = () => {
  const {
    activeRole,
    switchRole,
    setOnboardingStage,
    activeGuidedFlow,
    launchGuidedFlow,
    activeAndroidFlow,
    launchAndroidRequiredFlow,
    setDesignSystemOpen,
    setArchitectureInventoryOpen,
    pushScreen,
  } = usePrototype();

  const [flowSetTab, setFlowSetTab] = useState<"v13" | "legacy">("v13");
  const roles: UserRole[] = ["guest", "client", "makeup_artist", "beauty_center", "model"];

  return (
    <aside
      dir="rtl"
      className="hidden lg:flex flex-col w-[420px] max-h-[852px] rounded-3xl bg-[#F7F3EF] border border-[#DFD2CB] shadow-xl overflow-hidden"
    >
      <div className="p-5 bg-[#2B2028] text-[#F7F3EF] space-y-2">
        <div className="flex items-center justify-between">
          <Wordmark size="sm" light />
          <span className="px-2.5 py-0.5 rounded-full bg-[#AA8065] text-[10.5px] font-medium">
            Android 393×852 • PRD v1.3
          </span>
        </div>
        <h2 className="text-[15px] font-semibold">
          دليل بروتوتايب أندرويد التفاعلي (١٠ مسارات معتمدة)
        </h2>
        <p className="text-[11.5px] text-[#DFD2CB] leading-relaxed">
          محدّث وفق PRD v1.3 وSystem Design v1.5. اختبري الهاتف مباشرة أو انتقلي بضغطة لأي دور أو
          لميزات الاحتفاظ وإعادة الحجز ومنحة المؤسسين.
        </p>
      </div>

      <div className="p-4 overflow-y-auto thin-scrollbar space-y-5 flex-1">
        {/* Quick Role Switcher */}
        <div className="space-y-2">
          <div className="flex items-center justify-between">
            <span className="text-[12px] font-semibold text-[#2B2028] flex items-center gap-1.5">
              <Smartphone className="w-3.5 h-3.5 text-[#AA8065]" />
              التبديل السريع للتجربة:
            </span>
            <button
              type="button"
              onClick={() => setOnboardingStage("splash")}
              className="text-[11px] text-[#AA8065] hover:underline"
            >
              شاشة البداية والتسجيل
            </button>
          </div>
          <div className="flex flex-wrap gap-1.5">
            {roles.map((r) => (
              <button
                key={r}
                type="button"
                onClick={() => switchRole(r)}
                className={`px-2.5 py-1.5 rounded-xl text-[11.5px] font-medium border transition ${
                  activeRole === r
                    ? "bg-[#2B2028] text-white border-[#2B2028]"
                    : "bg-white text-[#262124] border-[#DFD2CB] hover:border-[#AA8065]"
                }`}
              >
                {getRoleLabelAr(r)}
              </button>
            ))}
          </div>
        </div>

        {/* Required Android Flows (1..10 + A..I) */}
        <div className="space-y-2">
          <div className="flex items-center justify-between gap-2">
            <p className="text-[12px] font-semibold text-[#2B2028]">المسارات التفاعلية المعتمدة:</p>
            <div className="flex items-center gap-1 text-[10.5px]">
              <button
                type="button"
                onClick={() => setFlowSetTab("v13")}
                className={`px-2 py-0.5 rounded-lg font-medium ${
                  flowSetTab === "v13" ? "bg-[#2B2028] text-white" : "bg-white text-[#6E6268]"
                }`}
              >
                مسارات v1.3 (١–١٠)
              </button>
              <button
                type="button"
                onClick={() => setFlowSetTab("legacy")}
                className={`px-2 py-0.5 rounded-lg font-medium ${
                  flowSetTab === "legacy" ? "bg-[#2B2028] text-white" : "bg-white text-[#6E6268]"
                }`}
              >
                المسارات A–I
              </button>
            </div>
          </div>

          <div className="space-y-2">
            {flowSetTab === "v13"
              ? REQUIRED_ANDROID_FLOWS.map((fl) => {
                  const active = activeAndroidFlow === fl.id;
                  return (
                    <button
                      key={fl.id}
                      type="button"
                      onClick={() => launchAndroidRequiredFlow(fl.id)}
                      className={`w-full text-right p-3 rounded-2xl border transition space-y-1 ${
                        active
                          ? "bg-white border-[#2B2028] shadow-xs"
                          : "bg-white/75 border-[#DFD2CB] hover:bg-white hover:border-[#AA8065]"
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-[12.5px] font-semibold text-[#262124]">
                          {fl.title}
                        </span>
                        <Play className="w-3.5 h-3.5 text-[#AA8065] shrink-0" />
                      </div>
                      <p className="text-[11px] text-[#6E6268] leading-relaxed">{fl.desc}</p>
                    </button>
                  );
                })
              : FLOW_DEFINITIONS.map((fl) => {
                  const active = activeGuidedFlow === fl.id;
                  return (
                    <button
                      key={fl.id}
                      type="button"
                      onClick={() => launchGuidedFlow(fl.id)}
                      className={`w-full text-right p-3 rounded-2xl border transition space-y-1 ${
                        active
                          ? "bg-white border-[#2B2028] shadow-xs"
                          : "bg-white/75 border-[#DFD2CB] hover:bg-white hover:border-[#AA8065]"
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-[12.5px] font-semibold text-[#262124]">
                          {fl.title}
                        </span>
                        <Play className="w-3.5 h-3.5 text-[#AA8065] shrink-0" />
                      </div>
                      <p className="text-[11px] text-[#6E6268] leading-relaxed">{fl.desc}</p>
                    </button>
                  );
                })}
          </div>
        </div>

        {/* Extra Quick Utility Triggers */}
        <div className="space-y-2 pt-1">
          <button
            type="button"
            onClick={() => setArchitectureInventoryOpen(true)}
            className="w-full p-2.5 rounded-xl bg-[#2B2028] text-[#F7F3EF] text-[11.5px] font-medium flex items-center justify-center gap-1.5 hover:bg-[#3D2E39]"
          >
            <BookOpen className="w-3.5 h-3.5 text-[#AA8065]" />
            فهرس الشاشات المنظم وسجل التغييرات (١١ قسماً)
          </button>
          <div className="grid grid-cols-2 gap-2">
            <button
              type="button"
              onClick={() => setDesignSystemOpen(true)}
              className="p-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[11.5px] font-medium text-[#2B2028] flex items-center justify-center gap-1.5 hover:border-[#2B2028]"
            >
              <Layers className="w-3.5 h-3.5 text-[#AA8065]" />
              نظام التصميم وحالات UI
            </button>
            <button
              type="button"
              onClick={() => {
                switchRole("client");
                pushScreen({ name: "restricted_access", reason: "client_to_model" });
              }}
              className="p-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[11.5px] font-medium text-[#9B3737] flex items-center justify-center gap-1.5 hover:border-[#9B3737]"
            >
              <ShieldAlert className="w-3.5 h-3.5" />
              حجب رابط موديل
            </button>
          </div>
        </div>
      </div>
    </aside>
  );
};

const UnifiedProjectShell: React.FC = () => {
  const { workspaceMode, setWorkspaceMode } = usePrototype();

  return (
    <div className="min-h-[100dvh] w-full flex flex-col bg-[#E6DDD6]">
      {/* Unified Project Navigation Header (Keeps Public Android & Internal Admin Strictly Separated) */}
      <header
        dir="rtl"
        className="h-14 shrink-0 bg-[#221A20] text-[#F7F3EF] border-b border-white/10 px-4 md:px-6 flex items-center justify-between gap-3 z-40"
      >
        <div className="flex items-center gap-3 min-w-0">
          <button
            type="button"
            onClick={() => setWorkspaceMode("overview")}
            className="flex items-center gap-2 hover:opacity-90"
          >
            <Wordmark size="sm" foil />
          </button>
          <span className="hidden xl:inline-block text-[11px] text-[#DFD2CB]/75 border-r border-white/15 pr-3">
            المشروع التفاعلي الموحّد (الأقسام 00–20) • PRD v1.3 &amp; Design v1.5
          </span>
        </div>

        <nav
          aria-label="التنقل بين بيئات المشروع الموحد"
          className="flex items-center gap-1.5 overflow-x-auto no-scrollbar"
        >
          <button
            type="button"
            onClick={() => setWorkspaceMode("overview")}
            className={`shrink-0 px-3 py-1.5 rounded-xl text-[12px] font-medium flex items-center gap-1.5 transition ${
              workspaceMode === "overview"
                ? "bg-[#AA8065] text-white font-semibold"
                : "bg-white/10 text-[#DFD2CB] hover:bg-white/15"
            }`}
          >
            <Compass className="w-3.5 h-3.5" />
            <span>00 — نظرة المشروع</span>
          </button>

          <button
            type="button"
            onClick={() => setWorkspaceMode("android")}
            className={`shrink-0 px-3 py-1.5 rounded-xl text-[12px] font-medium flex items-center gap-1.5 transition ${
              workspaceMode === "android"
                ? "bg-[#F7F3EF] text-[#2B2028] font-semibold"
                : "bg-white/10 text-[#DFD2CB] hover:bg-white/15"
            }`}
          >
            <Smartphone className="w-3.5 h-3.5" />
            <span>بروتوتايب أندرويد</span>
          </button>

          <button
            type="button"
            onClick={() => setWorkspaceMode("admin")}
            className={`shrink-0 px-3 py-1.5 rounded-xl text-[12px] font-medium flex items-center gap-1.5 transition ${
              workspaceMode === "admin"
                ? "bg-[#F7F3EF] text-[#2B2028] font-semibold"
                : "bg-white/10 text-[#DFD2CB] hover:bg-white/15"
            }`}
          >
            <Monitor className="w-3.5 h-3.5" />
            <span>لوحة الإدارة المكتبية</span>
          </button>

          <button
            type="button"
            onClick={() => setWorkspaceMode("roadmap")}
            className={`shrink-0 px-3 py-1.5 rounded-xl text-[11.5px] font-medium flex items-center gap-1.5 transition ${
              workspaceMode === "roadmap"
                ? "bg-[#9B3737] text-white font-semibold"
                : "bg-white/5 text-[#DFD2CB]/85 border border-white/15 hover:bg-white/10"
            }`}
          >
            <span>20 — خارطة الطريق (NOT V1)</span>
          </button>
        </nav>
      </header>

      {workspaceMode === "overview" && <UnifiedProjectOverview />}
      {workspaceMode === "admin" && <AdminConsoleApp />}
      {workspaceMode === "roadmap" && <FutureCommerceRoadmap />}
      {workspaceMode === "android" && (
        <div className="flex-1 w-full bg-[#E6DDD6] flex items-center justify-center md:py-5 md:px-6 gap-8">
          <AndroidAppViewport />
          <DesktopPrototypeDirector />
        </div>
      )}
    </div>
  );
};

export default function App() {
  return (
    <PrototypeProvider>
      <UnifiedProjectShell />
    </PrototypeProvider>
  );
}
