import React, { useState } from "react";
import {
  Activity,
  AlertOctagon,
  Bell,
  Building2,
  Calendar,
  Camera,
  ChevronLeft,
  ChevronRight,
  FileText,
  Gift,
  KeyRound,
  LayoutDashboard,
  Layers,
  LogOut,
  Megaphone,
  Play,
  ShieldAlert,
  ShieldCheck,
  Sliders,
  Users,
  X,
} from "lucide-react";
import { ADMIN_ROLE_META, REQUIRED_ADMIN_FLOWS } from "../../data/adminAndRetentionData";
import { usePrototype } from "../../store/PrototypeContext";
import { AdminSectionId, AdminStaffRole } from "../../types/prototype";
import { Wordmark } from "../ui/DesignSystem";
import {
  AdminAnalyticsSection,
  AdminAuditLogsSection,
  AdminNotificationsSection,
  AdminSettingsFlagsSection,
  AdminStaffPermissionsSection,
} from "./AdminAnalyticsSettingsAudit";
import { AdminAuthGateScreens } from "./AdminAuthScreens";
import { AdminCmsSection, AdminModerationSection } from "./AdminCmsAndModeration";
import {
  AdminBookingsCollabsSection,
  AdminModelsSection,
  AdminOverviewSection,
  AdminProfessionalsSection,
  AdminUsersSection,
} from "./AdminDashboardAndUsers";
import { AdminCampaignsSection, AdminPromotionalProSection } from "./AdminGrowthAndPlans";

const SIDEBAR_ITEMS: {
  id: AdminSectionId;
  num: string;
  label: string;
  group: string;
  icon: React.FC<{ className?: string }>;
}[] = [
  {
    id: "overview",
    num: "01",
    label: "نظرة عامة تنفيذية",
    group: "العمليات المركزية",
    icon: LayoutDashboard,
  },
  {
    id: "users",
    num: "02",
    label: "المستخدمون والحسابات",
    group: "العمليات المركزية",
    icon: Users,
  },
  {
    id: "professionals",
    num: "03",
    label: "المحترفون والبراندات",
    group: "العمليات المركزية",
    icon: Building2,
  },
  {
    id: "models",
    num: "04",
    label: "الموديلز (خصوصية محمية)",
    group: "العمليات المركزية",
    icon: Camera,
  },
  {
    id: "bookings_collabs",
    num: "05",
    label: "الحجوزات والتعاونات",
    group: "العمليات المركزية",
    icon: Calendar,
  },
  { id: "cms", num: "06", label: "إدارة المحتوى (CMS)", group: "المحتوى والسلامة", icon: Layers },
  {
    id: "moderation",
    num: "07",
    label: "الإشراف وأمان الـ Casting",
    group: "المحتوى والسلامة",
    icon: ShieldAlert,
  },
  {
    id: "campaigns",
    num: "08",
    label: "الحملات التسويقية والدعوات",
    group: "النمو والباقات",
    icon: Megaphone,
  },
  {
    id: "promotional_pro",
    num: "09",
    label: "منح Pro والمزايا والباقات",
    group: "النمو والباقات",
    icon: Gift,
  },
  {
    id: "analytics",
    num: "10",
    label: "التحليلات والاحتفاظ",
    group: "القياس والإشعارات",
    icon: Activity,
  },
  {
    id: "notifications",
    num: "11",
    label: "الإشعارات وإعادة التفاعل",
    group: "القياس والإشعارات",
    icon: Bell,
  },
  {
    id: "staff_permissions",
    num: "12",
    label: "فريق الإدارة والصلاحيات",
    group: "الحوكمة والتدقيق",
    icon: ShieldCheck,
  },
  {
    id: "audit_logs",
    num: "13",
    label: "سجلات التدقيق (Audit)",
    group: "الحوكمة والتدقيق",
    icon: FileText,
  },
  {
    id: "settings_flags",
    num: "14",
    label: "الإعدادات ورايات الميزات",
    group: "الحوكمة والتدقيق",
    icon: Sliders,
  },
];

export const AdminConsoleApp: React.FC = () => {
  const {
    adminAuthStage,
    setAdminAuthStage,
    adminRole,
    setAdminRole,
    adminSection,
    setAdminSection,
    adminPermissionDeniedBanner,
    setAdminPermissionDeniedBanner,
    activeAdminFlow,
    clearAdminFlow,
    launchAdminRequiredFlow,
  } = usePrototype();

  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);
  const [flowsDrawerOpen, setFlowsDrawerOpen] = useState(false);

  if (adminAuthStage !== "authenticated") {
    return <AdminAuthGateScreens />;
  }

  const activeFlowMeta = activeAdminFlow
    ? REQUIRED_ADMIN_FLOWS.find((f) => f.id === activeAdminFlow)
    : undefined;

  const renderSection = () => {
    switch (adminSection) {
      case "overview":
        return <AdminOverviewSection />;
      case "users":
        return <AdminUsersSection />;
      case "professionals":
        return <AdminProfessionalsSection />;
      case "models":
        return <AdminModelsSection />;
      case "bookings_collabs":
        return <AdminBookingsCollabsSection />;
      case "cms":
        return <AdminCmsSection />;
      case "moderation":
        return <AdminModerationSection />;
      case "campaigns":
        return <AdminCampaignsSection />;
      case "promotional_pro":
        return <AdminPromotionalProSection />;
      case "analytics":
        return <AdminAnalyticsSection />;
      case "notifications":
        return <AdminNotificationsSection />;
      case "staff_permissions":
        return <AdminStaffPermissionsSection />;
      case "audit_logs":
        return <AdminAuditLogsSection />;
      case "settings_flags":
        return <AdminSettingsFlagsSection />;
    }
  };

  const groups = Array.from(new Set(SIDEBAR_ITEMS.map((i) => i.group)));

  return (
    <div dir="rtl" className="min-h-[calc(100dvh-56px)] bg-[#EFE8E2] flex">
      {/* Collapsible Deep Plum RTL Sidebar (14 Sections) */}
      <aside
        className={`shrink-0 bg-[#2B2028] text-[#F7F3EF] border-l border-white/10 flex flex-col transition-all duration-300 ${
          sidebarCollapsed ? "w-[78px]" : "w-[280px]"
        }`}
      >
        <div className="p-4 border-b border-white/10 flex items-center justify-between gap-2">
          {!sidebarCollapsed && (
            <div>
              <Wordmark size="sm" foil />
              <p className="text-[10.5px] text-[#DFD2CB] mt-1">
                لوحة التحكم والنمو المكتبية • ١٤ قسماً
              </p>
            </div>
          )}
          <button
            type="button"
            onClick={() => setSidebarCollapsed(!sidebarCollapsed)}
            title={sidebarCollapsed ? "توسيع القائمة" : "طي القائمة"}
            className="w-9 h-9 rounded-xl bg-white/10 hover:bg-white/20 flex items-center justify-center text-[#E8CDB8] mx-auto shrink-0"
          >
            {sidebarCollapsed ? (
              <ChevronLeft className="w-4 h-4" />
            ) : (
              <ChevronRight className="w-4 h-4" />
            )}
          </button>
        </div>

        <nav className="flex-1 overflow-y-auto thin-scrollbar p-3 space-y-4">
          {groups.map((grp) => (
            <div key={grp} className="space-y-1">
              {!sidebarCollapsed && (
                <p className="px-2.5 text-[10px] font-semibold tracking-wider text-[#E8CDB8]/75">
                  {grp}
                </p>
              )}
              {SIDEBAR_ITEMS.filter((it) => it.group === grp).map((item) => {
                const Icon = item.icon;
                const active = adminSection === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      setAdminSection(item.id);
                      setAdminPermissionDeniedBanner(null);
                    }}
                    title={item.label}
                    className={`w-full px-3 py-2.5 rounded-2xl flex items-center gap-2.5 text-right transition ${
                      active
                        ? "bg-[#AA8065] text-white font-semibold shadow-sm"
                        : "text-[#DFD2CB] hover:bg-white/10 hover:text-white"
                    }`}
                  >
                    <Icon className="w-4 h-4 shrink-0" />
                    {!sidebarCollapsed && (
                      <>
                        <span className="flex-1 text-[12.5px] truncate">{item.label}</span>
                        <span className="text-[10px] font-mono opacity-75">{item.num}</span>
                      </>
                    )}
                  </button>
                );
              })}
            </div>
          ))}
        </nav>

        {/* Sidebar Footer Security Quick Triggers */}
        <div className="p-3 border-t border-white/10 space-y-1.5">
          <button
            type="button"
            onClick={() => setAdminAuthStage("mfa")}
            className="w-full px-3 py-2 rounded-xl bg-white/10 hover:bg-white/15 text-[11.5px] text-[#E8CDB8] flex items-center justify-center gap-1.5"
          >
            <KeyRound className="w-3.5 h-3.5 shrink-0" />
            {!sidebarCollapsed && <span>إعادة فحص رمز MFA</span>}
          </button>
          <button
            type="button"
            onClick={() => setAdminAuthStage("login")}
            className="w-full px-3 py-2 rounded-xl bg-white/5 hover:bg-white/15 text-[11.5px] text-[#DFD2CB] flex items-center justify-center gap-1.5"
          >
            <LogOut className="w-3.5 h-3.5 shrink-0" />
            {!sidebarCollapsed && <span>شاشة دخول الإدارة</span>}
          </button>
        </div>
      </aside>

      {/* Main Operational Workspace (Designed for 1280px–1440px+ Desktop) */}
      <div className="flex-1 min-w-0 flex flex-col">
        {/* Top Admin Control Header */}
        <header className="bg-[#F7F3EF] border-b border-[#DFD2CB] px-6 py-3 flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-3 flex-wrap">
            <span className="px-2.5 py-1 rounded-xl bg-[#2B2028] text-[#E8CDB8] text-[11px] font-semibold">
              ADMIN & GROWTH CONSOLE • DESKTOP RTL
            </span>
            <button
              type="button"
              onClick={() => setFlowsDrawerOpen(!flowsDrawerOpen)}
              className="px-3 py-1.5 rounded-xl bg-[#AA8065] text-white text-[12px] font-semibold flex items-center gap-1.5 hover:brightness-105 transition"
            >
              <Play className="w-3.5 h-3.5" />
              مسارات الإدارة التفاعلية (١–١٢)
            </button>
          </div>

          {/* Live Admin Role Persona Switcher */}
          <div className="flex items-center gap-2 flex-wrap">
            <span className="text-[11.5px] text-[#6E6268]">تبديل صلاحية الموظف الحالي:</span>
            <select
              value={adminRole}
              onChange={(e) => {
                setAdminRole(e.target.value as AdminStaffRole);
                setAdminPermissionDeniedBanner(null);
              }}
              className="min-h-[36px] px-3 rounded-xl bg-white border border-[#2B2028]/30 text-[12px] font-semibold text-[#2B2028]"
            >
              {(Object.keys(ADMIN_ROLE_META) as AdminStaffRole[]).map((r) => (
                <option key={r} value={r}>
                  {ADMIN_ROLE_META[r].labelAr}
                </option>
              ))}
            </select>
            <span className="px-2.5 py-1 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[11px] font-semibold">
              MFA نشط (aal2)
            </span>
          </div>
        </header>

        {/* Collapsible 12 Required Admin Flows Bar */}
        {flowsDrawerOpen && (
          <div className="bg-white border-b border-[#DFD2CB] px-6 py-4 space-y-3">
            <div className="flex items-center justify-between">
              <p className="text-[13px] font-bold text-[#2B2028]">
                اختر مساراً تفاعلياً من مسارات الإدارة الـ ١٢ المطلوبة (Section 25):
              </p>
              <button
                type="button"
                onClick={() => setFlowsDrawerOpen(false)}
                className="text-[12px] text-[#6E6268]"
              >
                إغلاق ×
              </button>
            </div>
            <div className="grid md:grid-cols-3 lg:grid-cols-4 gap-2.5">
              {REQUIRED_ADMIN_FLOWS.map((fl) => (
                <button
                  key={fl.id}
                  type="button"
                  onClick={() => {
                    launchAdminRequiredFlow(fl.id);
                    setFlowsDrawerOpen(false);
                  }}
                  className={`p-3 rounded-2xl border text-right space-y-1 transition ${
                    activeAdminFlow === fl.id
                      ? "bg-[#F4ECE5] border-[#2B2028]"
                      : "bg-[#F7F3EF] border-[#DFD2CB] hover:bg-white"
                  }`}
                >
                  <p className="text-[12px] font-bold text-[#262124]">{fl.title}</p>
                  <p className="text-[10.5px] text-[#6E6268] line-clamp-2">{fl.desc}</p>
                </button>
              ))}
            </div>
          </div>
        )}

        {/* Active Admin Guided Flow Helper Strip */}
        {activeFlowMeta && (
          <div className="px-6 py-2.5 bg-[#F4ECE5] border-b border-[#AA8065]/40 flex items-center justify-between gap-3">
            <div className="text-[12px]">
              <strong className="text-[#2B2028]">{activeFlowMeta.title}: </strong>
              <span className="text-[#262124]">{activeFlowMeta.desc}</span>
              <span className="mr-2 text-[10.5px] font-mono text-[#AA8065]">
                ({activeFlowMeta.prdRef})
              </span>
            </div>
            <button
              type="button"
              onClick={clearAdminFlow}
              className="w-7 h-7 rounded-full bg-white flex items-center justify-center text-[#262124] shrink-0"
            >
              <X className="w-3.5 h-3.5" />
            </button>
          </div>
        )}

        {/* Permission Denied / Safeguard Enforcement Alert Banner (Admin Flow 11!) */}
        {adminPermissionDeniedBanner && (
          <div className="mx-6 mt-4 p-4 rounded-2xl bg-[#FAEDED] border-2 border-[#9B3737]/40 text-[#9B3737] flex items-start justify-between gap-3 shadow-sm">
            <div className="flex items-start gap-2.5 text-[13px]">
              <AlertOctagon className="w-5 h-5 shrink-0 mt-0.5" />
              <div>
                <p className="font-bold">تم رفض الإجراء بواسطة حارس الصلاحيات (Server RBAC Guard)</p>
                <p className="text-[#262124] mt-0.5">{adminPermissionDeniedBanner}</p>
              </div>
            </div>
            <button
              type="button"
              onClick={() => setAdminPermissionDeniedBanner(null)}
              className="px-2.5 py-1 rounded-lg bg-white text-[#9B3737] text-[11.5px] font-semibold shrink-0"
            >
              إغلاق
            </button>
          </div>
        )}

        {/* Main Section Body */}
        <main className="flex-1 p-6 max-w-[1440px] w-full mx-auto">{renderSection()}</main>
      </div>
    </div>
  );
};
