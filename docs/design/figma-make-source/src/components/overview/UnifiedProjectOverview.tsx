import React, { useState } from "react";
import {
  ArrowLeft,
  BookOpen,
  CheckCircle2,
  Compass,
  Database,
  GitBranch,
  Layers,
  Monitor,
  Palette,
  Play,
  ShieldCheck,
  Smartphone,
  Sparkles,
} from "lucide-react";
import { REQUIRED_ADMIN_FLOWS, REQUIRED_ANDROID_FLOWS } from "../../data/adminAndRetentionData";
import { PHOTOS } from "../../data/mockData";
import { usePrototype } from "../../store/PrototypeContext";
import { AdminSectionId } from "../../types/prototype";
import {
  AgreementStatusBadge,
  BookingOriginBadge,
  BookingStatusBadge,
  Button,
  EntitlementOriginBadge,
  FilterChip,
  Ornament,
  PromotionalGrantStatusBadge,
  Sparkle,
  TrustBadge,
  Wordmark,
} from "../ui/DesignSystem";

export const UnifiedProjectOverview: React.FC = () => {
  const {
    setWorkspaceMode,
    switchRole,
    setAdminAuthStage,
    setAdminSection,
    launchAndroidRequiredFlow,
    launchAdminRequiredFlow,
    pushScreen,
  } = usePrototype();

  const [activeTab, setActiveTab] = useState<
    "architecture" | "foundations" | "flows" | "cross_scenarios" | "checklist"
  >("architecture");

  const openAndroidRole = (
    role: "guest" | "client" | "makeup_artist" | "beauty_center" | "model",
  ) => {
    switchRole(role);
    setWorkspaceMode("android");
  };

  const openAdminAt = (sec: AdminSectionId) => {
    setAdminAuthStage("authenticated");
    setAdminSection(sec);
    setWorkspaceMode("admin");
  };

  return (
    <div dir="rtl" className="min-h-[calc(100dvh-56px)] bg-[#F7F3EF] py-8 px-4 md:px-8">
      <div className="max-w-[1360px] mx-auto space-y-8">
        {/* 00 — HERO & DUAL PROTOTYPE ENTRY POINTS */}
        <section className="relative rounded-[36px] bg-[#221A20] text-[#F7F3EF] overflow-hidden border border-[#AA8065]/40 shadow-[0_28px_70px_rgba(38,33,36,0.25)] grain">
          <div className="absolute inset-0 light-bloom pointer-events-none opacity-80" />
          <div className="relative p-7 md:p-10 grid lg:grid-cols-12 gap-8 items-center">
            <div className="lg:col-span-7 space-y-5">
              <div className="flex flex-wrap items-center gap-2.5">
                <Wordmark size="md" foil />
                <span className="px-3 py-1 rounded-full bg-white/12 border border-white/15 text-[11px] font-medium text-[#E8CDB8]">
                  PRD v1.3 + System Design v1.5 • Supabase V1
                </span>
              </div>

              <h1 className="font-editorial text-[34px] md:text-[42px] leading-[1.16] font-bold">
                المشروع التفاعلي الموحّد لمنصة الجمال والتعاونات المهنية
                <br />
                <span className="text-foil">THE BEAUTY EDITORIAL — UNIFIED ECOSYSTEM</span>
              </h1>

              <p className="text-[13.5px] text-[#DFD2CB] leading-relaxed max-w-2xl">
                نظام أعمال يومي (Beauty Business OS) + سوق تقوده معارض الأعمال + شبكة تعاونات مهنية
                للموديلز — يجمع في مشروع واحد منظّم (الأقسام{" "}
                <code className="text-[#E8CDB8]">00–20</code>) بين تطبيق أندرويد العام للأدوار الأربعة
                ولوحة الإدارة والنمو المكتبية المنفصلة تماماً.
              </p>

              {/* TWO SEPARATE PROTOTYPE ENTRY POINTS (Section 04 Mandatory!) */}
              <div className="grid sm:grid-cols-2 gap-3.5 pt-2">
                <button
                  type="button"
                  onClick={() => setWorkspaceMode("android")}
                  className="p-4 rounded-3xl bg-[linear-gradient(135deg,#C49A7E_0%,#AA8065_55%,#946B52_100%)] text-white text-right space-y-1.5 shadow-xl hover:brightness-105 transition group"
                >
                  <div className="flex items-center justify-between">
                    <span className="inline-flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider opacity-90">
                      <Smartphone className="w-4 h-4" />
                      393 × 852 px • RTL
                    </span>
                    <ArrowLeft className="w-4 h-4 group-hover:-translate-x-1 transition-transform" />
                  </div>
                  <p className="font-editorial text-[21px] font-bold">
                    فتح بروتوتايب أندرويد (Open Android Prototype)
                  </p>
                  <p className="text-[11.5px] text-white/90">
                    ٤ تجارب (العميلة • خبيرة المكياج • البيوتي سنتر • الموديل) + الاحتفاظ وإعادة
                    الحجز
                  </p>
                </button>

                <button
                  type="button"
                  onClick={() => {
                    setAdminAuthStage("authenticated");
                    setWorkspaceMode("admin");
                  }}
                  className="p-4 rounded-3xl bg-white/10 hover:bg-white/15 border border-[#E8CDB8]/40 text-[#F7F3EF] text-right space-y-1.5 backdrop-blur-md transition group"
                >
                  <div className="flex items-center justify-between">
                    <span className="inline-flex items-center gap-1.5 text-[11px] font-semibold text-[#E8CDB8] uppercase tracking-wider">
                      <Monitor className="w-4 h-4" />
                      1440px / 1280px • Desktop SaaS
                    </span>
                    <ArrowLeft className="w-4 h-4 text-[#E8CDB8] group-hover:-translate-x-1 transition-transform" />
                  </div>
                  <p className="font-editorial text-[21px] font-bold">
                    فتح لوحة الإدارة والنمو (Open Admin Panel Prototype)
                  </p>
                  <p className="text-[11.5px] text-[#DFD2CB]">
                    ١٤ قسماً تشغيلياً • CMS • حملة المؤسسين ٩٠ يوماً • الإشراف والتدقيق الأمني
                  </p>
                </button>
              </div>
            </div>

            {/* Visual Editorial Arch Showcase */}
            <div className="lg:col-span-5 flex items-center justify-center gap-4">
              <div className="w-44 h-64 arch overflow-hidden border-2 border-[#E8CDB8]/60 shadow-2xl">
                <img
                  src={PHOTOS.veilEditorial}
                  alt="إطلالة عروس تحريرية"
                  className="w-full h-full object-cover"
                />
              </div>
              <div className="space-y-3">
                <div className="w-36 h-44 arch-sm overflow-hidden border border-white/25 shadow-xl">
                  <img
                    src={PHOTOS.bridalRoyal}
                    alt="جناح العروس"
                    className="w-full h-full object-cover"
                  />
                </div>
                <div className="p-3 rounded-2xl bg-white/10 border border-white/15 text-[11px] text-[#DFD2CB]">
                  <p className="font-semibold text-[#E8CDB8] flex items-center gap-1">
                    <Sparkle className="w-2.5 h-2.5" />
                    بيئتان منفصلتان تماماً
                  </p>
                  <p className="mt-0.5">لا توجد أي أدوات إدارة داخل تطبيق أندرويد العام.</p>
                </div>
              </div>
            </div>
          </div>
        </section>

        {/* Navigation Sub-tabs for Unified Project Hub */}
        <div className="flex items-center gap-2 overflow-x-auto no-scrollbar">
          {(
            [
              { id: "architecture", label: "٠٠ — هيكل المشروع الموحّد (الأقسام 00–20)" },
              { id: "foundations", label: "٠١ & ٠٢ — الهوية ونظام التصميم المشترك" },
              { id: "flows", label: "١٨ & ١٩ — المسارات التفاعلية (١٠ أندرويد + ١٢ إدارة)" },
              { id: "cross_scenarios", label: "السيناريوهات المترابطة (Android ↔ Admin)" },
              { id: "checklist", label: "سجل التغييرات ومصفوفة التغطية (AT-01..AT-64)" },
            ] as const
          ).map((t) => (
            <FilterChip
              key={t.id}
              label={t.label}
              active={activeTab === t.id}
              onClick={() => setActiveTab(t.id)}
            />
          ))}
        </div>

        {/* TAB 1: 00–20 UNIFIED PROJECT STRUCTURE & SCREEN INVENTORY */}
        {activeTab === "architecture" && (
          <div className="grid lg:grid-cols-3 gap-5">
            {/* Foundations + Roadmap Column */}
            <div className="space-y-4">
              <div className="p-5 rounded-3xl bg-white border border-[#DFD2CB] space-y-3">
                <span className="text-[11px] font-semibold text-[#AA8065]">FOUNDATIONS</span>
                <h3 className="font-editorial text-[21px] font-bold text-[#262124]">
                  ٠٠ – ٠٢ الأسس ونظام التصميم
                </h3>
                <div className="space-y-2 text-[12.5px]">
                  <button
                    type="button"
                    onClick={() => setActiveTab("architecture")}
                    className="w-full p-3 rounded-2xl bg-[#F7F3EF] text-right font-medium flex items-center justify-between hover:border-[#AA8065] border border-transparent"
                  >
                    <span>00 — Project Overview &amp; Navigation</span>
                    <CheckCircle2 className="w-4 h-4 text-[#2C6650]" />
                  </button>
                  <button
                    type="button"
                    onClick={() => setActiveTab("foundations")}
                    className="w-full p-3 rounded-2xl bg-[#F7F3EF] text-right font-medium flex items-center justify-between hover:border-[#AA8065] border border-transparent"
                  >
                    <span>01 — Brand Foundations (The Beauty Editorial)</span>
                    <ArrowLeft className="w-3.5 h-3.5 text-[#AA8065]" />
                  </button>
                  <button
                    type="button"
                    onClick={() => setActiveTab("foundations")}
                    className="w-full p-3 rounded-2xl bg-[#F7F3EF] text-right font-medium flex items-center justify-between hover:border-[#AA8065] border border-transparent"
                  >
                    <span>02 — Shared Design System (Mobile + Admin)</span>
                    <ArrowLeft className="w-3.5 h-3.5 text-[#AA8065]" />
                  </button>
                </div>
              </div>

              <div className="p-5 rounded-3xl bg-white border border-[#9B3737]/30 space-y-3">
                <div className="flex items-center justify-between">
                  <span className="px-2.5 py-0.5 rounded-full bg-[#FAEDED] text-[#9B3737] text-[10px] font-bold">
                    FUTURE RELEASE — NOT INCLUDED IN V1
                  </span>
                </div>
                <h3 className="font-editorial text-[21px] font-bold text-[#262124]">
                  ٢٠ — خارطة الطريق المستقبلية
                </h3>
                <p className="text-[12px] text-[#6E6268] leading-relaxed">
                  تصور معزول لـ Beauty Shop وPro Supply خارج نطاق الإصدار الأول تماماً دون أي متجر أو
                  سلة في V1.
                </p>
                <Button
                  size="sm"
                  variant="outline"
                  fullWidth
                  onClick={() => setWorkspaceMode("roadmap")}
                >
                  فتح القسم 20 — Future Commerce (NOT V1)
                </Button>
              </div>
            </div>

            {/* 03–09 Android Application Sections */}
            <div className="p-5 rounded-3xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold text-[#AA8065]">
                  ANDROID APPLICATION (393×852)
                </span>
                <Smartphone className="w-4 h-4 text-[#2B2028]" />
              </div>
              <h3 className="font-editorial text-[21px] font-bold text-[#262124]">
                ٠٣ – ٠٩ شاشات تطبيق أندرويد العام
              </h3>
              <div className="space-y-2 text-[12.5px]">
                {[
                  {
                    label: "03 — Shared Onboarding, OTP & Privacy",
                    sub: "شاشة البداية، OTP، وتفضيلات الخصوصية والهدوء",
                    go: () => openAndroidRole("guest"),
                  },
                  {
                    label: "04 — Client Experience & Easy Rebooking",
                    sub: "الاكتشاف التحريري، المحفوظات الأربعة، وإعادة الحجز بالسعر الحالي",
                    go: () => openAndroidRole("client"),
                  },
                  {
                    label: "05 — Makeup Artist Daily Business OS",
                    sub: "مواعيد النهارده، حجز واتساب يدوي، ومنحة المؤسسين ٩٠ يوماً",
                    go: () => openAndroidRole("makeup_artist"),
                  },
                  {
                    label: "06 — Multi-Branch Beauty Center & RBAC",
                    sub: "٣ فروع مستقلة السعة وعزل المالكة عن مديرة الفرع",
                    go: () => openAndroidRole("beauty_center"),
                  },
                  {
                    label: "07 — Model Experience & Independent Rights",
                    sub: "التقديم المجاني، دعوات التكرار بعقد جديد، وأهلية ١٨–٢٠",
                    go: () => openAndroidRole("model"),
                  },
                  {
                    label: "08 — Collaborations & 3-Model Agreements",
                    sub: "جلسة واحدة تضم ٣ موديلز بـ ٣ اتفاقات ومصفوفات حقوق مستقلة",
                    go: () => launchAndroidRequiredFlow("6"),
                  },
                  {
                    label: "09 — Retention & Re-engagement Hub",
                    sub: "تكرار التعاون، إعادة الحجز، وساعات الهدوء الاختيارية",
                    go: () => launchAndroidRequiredFlow("2"),
                  },
                ].map((sec) => (
                  <button
                    key={sec.label}
                    type="button"
                    onClick={sec.go}
                    className="w-full p-3 rounded-2xl bg-[#F7F3EF] text-right hover:bg-[#F4ECE5] border border-[#DFD2CB]/70 transition space-y-0.5"
                  >
                    <div className="flex items-center justify-between font-semibold text-[#2B2028]">
                      <span>{sec.label}</span>
                      <ArrowLeft className="w-3.5 h-3.5 text-[#AA8065] shrink-0" />
                    </div>
                    <p className="text-[11px] text-[#6E6268]">{sec.sub}</p>
                  </button>
                ))}
              </div>
            </div>

            {/* 10–17 Desktop Admin Panel Sections */}
            <div className="p-5 rounded-3xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold text-[#AA8065]">
                  ADMIN DESKTOP (1440px / 1280px)
                </span>
                <Monitor className="w-4 h-4 text-[#2B2028]" />
              </div>
              <h3 className="font-editorial text-[21px] font-bold text-[#262124]">
                ١٠ – ١٧ لوحة التحكم والنمو المكتبية
              </h3>
              <div className="space-y-2 text-[12.5px]">
                {[
                  {
                    label: "10 — Admin Foundations, Auth & MFA",
                    sub: "تسجيل دخول الموظفين، رمز MFA، وحجب الصلاحيات",
                    go: () => launchAdminRequiredFlow("1"),
                  },
                  {
                    label: "11 — Admin Dashboard & Operations",
                    sub: "مؤشرات المنصة وفصل الإيراد المحقق عن المنح المجانية",
                    go: () => openAdminAt("overview"),
                  },
                  {
                    label: "12 — Users, Brands & Models Accounts",
                    sub: "بحث موحّد ودرج تفاصيل من ٨ تبويبات محمي الخصوصية",
                    go: () => openAdminAt("users"),
                  },
                  {
                    label: "13 — CMS & Live Android RTL Preview",
                    sub: "تحرير البانرات والمجموعات مع فحص حقوق الصور",
                    go: () => openAdminAt("cms"),
                  },
                  {
                    label: "14 — Growth Campaigns & 7-Step Builder",
                    sub: "برنامج المحترفين المؤسسين وأكواد الدعوات لمرة واحدة",
                    go: () => openAdminAt("campaigns"),
                  },
                  {
                    label: "15 — Pro Plans & Promotional Grants",
                    sub: "فصل التجربة عن المنحة المجانية عن الاشتراك المدفوع",
                    go: () => openAdminAt("promotional_pro"),
                  },
                  {
                    label: "16 — Safety, First Casting & Moderation",
                    sub: "اعتماد أول Casting، البلاغات، وحماية هوية المبلِّغة",
                    go: () => openAdminAt("moderation"),
                  },
                  {
                    label: "17 — Analytics, Notifications, Staff & Audit",
                    sub: "كوهورتس الاحتفاظ، رايات الميزات، وسجل التدقيق الثابت",
                    go: () => openAdminAt("audit_logs"),
                  },
                ].map((sec) => (
                  <button
                    key={sec.label}
                    type="button"
                    onClick={sec.go}
                    className="w-full p-3 rounded-2xl bg-[#F7F3EF] text-right hover:bg-[#F4ECE5] border border-[#DFD2CB]/70 transition space-y-0.5"
                  >
                    <div className="flex items-center justify-between font-semibold text-[#2B2028]">
                      <span>{sec.label}</span>
                      <ArrowLeft className="w-3.5 h-3.5 text-[#AA8065] shrink-0" />
                    </div>
                    <p className="text-[11px] text-[#6E6268]">{sec.sub}</p>
                  </button>
                ))}
              </div>
            </div>
          </div>
        )}

        {/* TAB 2: 01 BRAND FOUNDATIONS & 02 SHARED DESIGN SYSTEM */}
        {activeTab === "foundations" && (
          <div className="space-y-6">
            <div className="bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
              <h2 className="font-editorial text-[26px] font-bold text-[#262124]">
                ٠١ — الهوية البصرية: THE BEAUTY EDITORIAL
              </h2>
              <p className="text-[13px] text-[#6E6268] leading-relaxed">
                تمزج الهوية بين فخامة مجلات الجمال والأزياء واحترافية أنظمة إدارة الأعمال؛ دافئة وملهمة
                في تطبيق أندرويد، ومنظمة عالية الكفاءة المعلوماتية في لوحة الإدارة المكتبية.
              </p>
              <div className="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-7 gap-3">
                {[
                  { name: "Deep Plum", hex: "#2B2028", dark: true },
                  { name: "Warm Ivory", hex: "#F7F3EF", dark: false },
                  { name: "Dusty Rose", hex: "#B88489", dark: true },
                  { name: "Muted Bronze", hex: "#AA8065", dark: true },
                  { name: "Soft Nude", hex: "#DFD2CB", dark: false },
                  { name: "Charcoal", hex: "#262124", dark: true },
                  { name: "Pure White", hex: "#FFFFFF", dark: false },
                ].map((c) => (
                  <div
                    key={c.hex}
                    className="p-3.5 rounded-2xl border border-[#DFD2CB] space-y-6"
                    style={{ backgroundColor: c.hex, color: c.dark ? "#F7F3EF" : "#262124" }}
                  >
                    <span className="text-[11px] font-semibold block">{c.name}</span>
                    <span className="font-mono text-[11px] opacity-85 block" dir="ltr">
                      {c.hex}
                    </span>
                  </div>
                ))}
              </div>
            </div>

            <div className="bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
              <h2 className="font-editorial text-[26px] font-bold text-[#262124]">
                ٠٢ — نظام التصميم المشترك والشارات الدلالية (Shared Semantic Tokens)
              </h2>
              <div className="grid md:grid-cols-2 gap-4">
                <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2.5">
                  <p className="text-[13px] font-bold text-[#2B2028]">
                    شارات مصادر الاستحقاق والمزايا (ADR-12):
                  </p>
                  <div className="flex flex-wrap gap-2">
                    <EntitlementOriginBadge kind="PROMOTIONAL_GRANT" />
                    <EntitlementOriginBadge kind="TRIAL" />
                    <EntitlementOriginBadge kind="PAID_VERIFIED" />
                    <EntitlementOriginBadge kind="FREE_BASE" />
                  </div>
                  <div className="flex flex-wrap gap-2 pt-1">
                    <PromotionalGrantStatusBadge status="ACTIVE" />
                    <PromotionalGrantStatusBadge status="EXPIRING_SOON" />
                    <PromotionalGrantStatusBadge status="EXPIRED" />
                  </div>
                </div>

                <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2.5">
                  <p className="text-[13px] font-bold text-[#2B2028]">
                    شارات الحجز، المصدر، والثقة الصادقة:
                  </p>
                  <div className="flex flex-wrap gap-2">
                    <BookingStatusBadge status="CONFIRMED" />
                    <BookingOriginBadge origin="RETURNING_CLIENT" />
                    <BookingOriginBadge origin="MANUAL_EXTERNAL" />
                    <AgreementStatusBadge status="CONFIRMED" />
                    <TrustBadge kind="photo" />
                  </div>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* TAB 3: 18 & 19 ALL 22 INTERACTIVE PROTOTYPE FLOWS */}
        {activeTab === "flows" && (
          <div className="grid lg:grid-cols-2 gap-6">
            <div className="bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
              <div className="flex items-center justify-between">
                <h3 className="font-editorial text-[23px] font-bold text-[#262124]">
                  ١٨ — مسارات بروتوتايب أندرويد العشرة (Section 24)
                </h3>
                <Smartphone className="w-5 h-5 text-[#AA8065]" />
              </div>
              <div className="space-y-2.5">
                {REQUIRED_ANDROID_FLOWS.map((fl) => (
                  <button
                    key={fl.id}
                    type="button"
                    onClick={() => launchAndroidRequiredFlow(fl.id)}
                    className="w-full p-3.5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] hover:border-[#2B2028] text-right space-y-1 transition"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-[13px] font-bold text-[#262124]">{fl.title}</span>
                      <span className="px-2 py-0.5 rounded-full bg-white text-[10.5px] font-medium text-[#AA8065]">
                        {fl.roleAr}
                      </span>
                    </div>
                    <p className="text-[11.5px] text-[#6E6268]">{fl.desc}</p>
                  </button>
                ))}
              </div>
            </div>

            <div className="bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
              <div className="flex items-center justify-between">
                <h3 className="font-editorial text-[23px] font-bold text-[#262124]">
                  ١٩ — مسارات لوحة الإدارة الاثنا عشر (Section 25)
                </h3>
                <Monitor className="w-5 h-5 text-[#2B2028]" />
              </div>
              <div className="space-y-2.5">
                {REQUIRED_ADMIN_FLOWS.map((fl) => (
                  <button
                    key={fl.id}
                    type="button"
                    onClick={() => launchAdminRequiredFlow(fl.id)}
                    className="w-full p-3.5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] hover:border-[#2B2028] text-right space-y-1 transition"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-[13px] font-bold text-[#262124]">{fl.title}</span>
                      <span className="font-mono text-[10px] text-[#AA8065]">{fl.prdRef}</span>
                    </div>
                    <p className="text-[11.5px] text-[#6E6268]">{fl.desc}</p>
                  </button>
                ))}
              </div>
            </div>
          </div>
        )}

        {/* TAB 4: CROSS-SYSTEM SHARED DEMO SCENARIOS (Section 26!) */}
        {activeTab === "cross_scenarios" && (
          <div className="bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
            <div>
              <span className="px-2.5 py-0.5 rounded-full bg-[#FAF1E4] text-[#94601E] text-[11px] font-semibold">
                LINKED SIMULATED DEMO STATES • حالة بيانات مترابطة للمعاينة
              </span>
              <h2 className="font-editorial text-[26px] font-bold text-[#262124] mt-1">
                السيناريوهات المترابطة بين لوحة الإدارة وتطبيق أندرويد (Section 26)
              </h2>
              <p className="text-[12.5px] text-[#6E6268]">
                يشترك البروتوتايبان في نفس الحسابات التجريبية والحملات وحالات المنح والـ CMS لتوضيح
                تكامل المنظومة (محاكاة تفاعلية داخل الذاكرة وليست مزامنة خادم إنتاج حي).
              </p>
            </div>

            <div className="grid md:grid-cols-3 gap-4">
              <div className="p-5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-3">
                <span className="text-[11px] font-bold text-[#AA8065]">سيناريو مترابط ١</span>
                <h3 className="text-[15.5px] font-bold text-[#262124]">
                  منحة ٩٠ يوماً Pro لـ «نور الشافعي أرتستري»
                </h3>
                <p className="text-[12px] text-[#6E6268] leading-relaxed">
                  إصدار أو إنهاء منحة «برنامج المحترفين المؤسسين» في لوحة الإدارة ينعكس مباشرة في
                  بطاقة الترحيب وشاشة الاشتراك داخل تطبيق أندرويد لنفس الخبيرة.
                </p>
                <div className="grid grid-cols-2 gap-2 pt-1">
                  <Button size="sm" variant="outline" onClick={() => launchAdminRequiredFlow("5")}>
                    افتح في الإدارة
                  </Button>
                  <Button size="sm" onClick={() => launchAndroidRequiredFlow("8")}>
                    افتح في أندرويد
                  </Button>
                </div>
              </div>

              <div className="p-5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-3">
                <span className="text-[11px] font-bold text-[#AA8065]">سيناريو مترابط ٢</span>
                <h3 className="text-[15.5px] font-bold text-[#262124]">
                  نشر بانر شتاء ٢٠٢٧ من CMS إلى رئيسية العميلة
                </h3>
                <p className="text-[12px] text-[#6E6268] leading-relaxed">
                  تحرير ونشر بانر «مخمل الشتاء» بعد إقرار حقوق الصور في CMS يظهر فوراً في الصفحة
                  الرئيسية لاكتشاف العميلة داخل أندرويد.
                </p>
                <div className="grid grid-cols-2 gap-2 pt-1">
                  <Button size="sm" variant="outline" onClick={() => launchAdminRequiredFlow("7")}>
                    افتح محرر CMS
                  </Button>
                  <Button size="sm" onClick={() => openAndroidRole("client")}>
                    افتح رئيسية العميلة
                  </Button>
                </div>
              </div>

              <div className="p-5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-3">
                <span className="text-[11px] font-bold text-[#AA8065]">سيناريو مترابط ٣</span>
                <h3 className="text-[15.5px] font-bold text-[#262124]">
                  اعتماد أول Casting لـ «دار فيلفت» ليتاح للموديلز
                </h3>
                <p className="text-[12px] text-[#6E6268] leading-relaxed">
                  اعتماد القضية #MOD-901 في طابور أمان الإدارة ينشر الفرصة مباشرة في شاشة استكشاف
                  الفرص لدى الموديل «مريم الكيلاني».
                </p>
                <div className="grid grid-cols-2 gap-2 pt-1">
                  <Button size="sm" variant="outline" onClick={() => launchAdminRequiredFlow("8")}>
                    افتح طابور الاعتماد
                  </Button>
                  <Button size="sm" onClick={() => openAndroidRole("model")}>
                    افتح فرص الموديل
                  </Button>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* TAB 5: CHANGE LOG & PRD v1.3 / DESIGN v1.5 TRACEABILITY CHECKLIST */}
        {activeTab === "checklist" && (
          <div className="space-y-5">
            <div className="bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
              <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
                سجل التغييرات ومصفوفة التتبع (PRD v1.3 §18 &amp; §34 • System Design v1.5 §41)
              </h2>
              <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
                <table className="w-full text-right text-[12px]">
                  <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
                    <tr>
                      <th className="py-3 px-4">معرف التتبع</th>
                      <th className="py-3 px-3">المتطلبات الوظيفية (PRD v1.3)</th>
                      <th className="py-3 px-3">الشاشة المنفذة في المشروع</th>
                      <th className="py-3 px-3">الحالة</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#DFD2CB]/60">
                    {[
                      {
                        at: "AT-01 .. AT-50",
                        fr: "حجوزات الخدمات، التقويم الموحّد، الفروع، التعاونات بـ ٣ موديلز، الحقوق، والسلامة",
                        screen: "محفوظة ومرتقية بصرياً بالكامل في شاشات أندرويد (03–08)",
                      },
                      {
                        at: "AT-51 (GROW-01)",
                        fr: "FR-RT01, FR-RT03: إعادة حجز العميلة بالسعر والتوافر الحالي دون نسخ العربون + المحفوظات",
                        screen: "ClientFavoritesScreen + ClientBookingWizardScreen (Rebook Mode)",
                      },
                      {
                        at: "AT-52 (GROW-01)",
                        fr: "FR-RT02: دعوة موديل سبق التعاون معها بعقد وحقوق صور جديدة مستقلة (v1)",
                        screen: "RepeatCollaborationInviteScreen + Model Repeat Invite Sheet",
                      },
                      {
                        at: "AT-53 .. AT-55",
                        fr: "FR-RT04..FR-RT10: لوحة الإجراءات اليومية + فصل إشعارات التسويق عن المعاملات وساعات الهدوء",
                        screen:
                          "BusinessDashboardScreen + PrivacyAndConsentsScreen + AdminNotifications",
                      },
                      {
                        at: "AT-57 (GROW-03)",
                        fr: "FR-A10..FR-A12, FR-A19, FR-A25: دخول الإدارة بـ MFA، صلاحيات الأدوار، وسجل التدقيق الثابت",
                        screen: "AdminAuthGateScreens + AdminUsers (8 Tabs) + AdminAuditLogs",
                      },
                      {
                        at: "AT-58 (GROW-03)",
                        fr: "FR-A13, FR-A14, FR-A21: محرر CMS بمعاينة أندرويد وفحص الحقوق + اعتماد أول Casting + رايات الميزات",
                        screen: "AdminCmsSection + AdminModerationSection + AdminSettingsFlags",
                      },
                      {
                        at: "AT-59, AT-60, AT-62",
                        fr: "FR-A15..FR-A18, FR-A24: حملة المؤسسين ٩٠ يوماً Pro مجاناً، انتهاء بدون سحب مالي، ومنع منح Pro لغير المحترفين",
                        screen:
                          "AdminCampaigns (7-Step) + AdminPromotionalPro + SubscriptionAndGrowthScreen",
                      },
                      {
                        at: "AT-61",
                        fr: "FR-A20: تحليلات الكوهورتس والأفعال المفيدة وفصل المنح المجانية عن الإيرادات المدفوعة",
                        screen: "AdminAnalyticsSection + AdminOverviewSection",
                      },
                      {
                        at: "AT-63, AT-64 (GROW-02)",
                        fr: "FR-EC01..FR-EC08: عزل Beauty Shop وPro Supply خارج V1 بالكامل مع بوابات الإطلاق المستقبلية",
                        screen: "20 — FutureCommerceRoadmap (FUTURE RELEASE — NOT INCLUDED IN V1)",
                      },
                    ].map((row) => (
                      <tr key={row.at} className="hover:bg-[#F7F3EF]/50">
                        <td className="py-3 px-4 font-mono font-bold text-[#2B2028]">{row.at}</td>
                        <td className="py-3 px-3 text-[#262124]">{row.fr}</td>
                        <td className="py-3 px-3 text-[#6E6268]">{row.screen}</td>
                        <td className="py-3 px-3">
                          <span className="px-2.5 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[10.5px] font-semibold">
                            مكتمل ومتصل
                          </span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}
      </div>
    </div>
  );
};
