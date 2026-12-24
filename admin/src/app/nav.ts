import type { AdminMe } from "../features/auth/types";

export type AdminPermission =
  | "MODERATION_DECIDE"
  | "CASTING_REVIEW"
  | "ACCOUNT_RESTRICT"
  | "CMS_PUBLISH"
  | "GRANTS_MANAGE"
  | "INVITES_MANAGE"
  | "FLAGS_MANAGE"
  | "AUDIT_READ"
  | "SENSITIVE_REVEAL"
  | "RECOVERY_REVIEW"
  | "STAFF_MANAGE";

export interface AdminNavItem {
  id: string;
  path: string;
  label: string;
  requiredPermission: AdminPermission;
}

export interface AdminNavGroup {
  id: string;
  label: string;
  items: readonly AdminNavItem[];
}

export const ADMIN_NAV_GROUPS: readonly AdminNavGroup[] = [
  {
    id: "overview",
    label: "نظرة عامة",
    items: [
      {
        id: "overview-home",
        path: "/",
        label: "نظرة عامة",
        requiredPermission: "AUDIT_READ",
      },
    ],
  },
  {
    id: "accounts",
    label: "الحسابات",
    items: [
      {
        id: "accounts-list",
        path: "/accounts",
        label: "الحسابات",
        requiredPermission: "ACCOUNT_RESTRICT",
      },
    ],
  },
  {
    id: "safety",
    label: "السلامة",
    items: [
      {
        id: "safety-reports",
        path: "/safety/reports",
        label: "البلاغات",
        requiredPermission: "MODERATION_DECIDE",
      },
      {
        id: "safety-first-casting",
        path: "/safety/first-casting",
        label: "مراجعة أول Casting",
        requiredPermission: "CASTING_REVIEW",
      },
      {
        id: "safety-brand-trust",
        path: "/safety/brand-trust",
        label: "ثقة البراندات",
        requiredPermission: "MODERATION_DECIDE",
      },
      {
        id: "safety-disputes",
        path: "/safety/disputes",
        label: "النزاعات",
        requiredPermission: "MODERATION_DECIDE",
      },
      {
        id: "safety-appeals",
        path: "/safety/appeals",
        label: "الاستئنافات",
        requiredPermission: "MODERATION_DECIDE",
      },
      {
        id: "safety-recovery",
        path: "/safety/recovery",
        label: "استرداد الملكية",
        requiredPermission: "RECOVERY_REVIEW",
      },
    ],
  },
  {
    id: "content",
    label: "المحتوى",
    items: [
      {
        id: "content-cms",
        path: "/content/cms",
        label: "CMS",
        requiredPermission: "CMS_PUBLISH",
      },
      {
        id: "content-categories",
        path: "/content/categories",
        label: "التصنيفات",
        requiredPermission: "CMS_PUBLISH",
      },
      {
        id: "content-areas",
        path: "/content/areas",
        label: "المناطق",
        requiredPermission: "CMS_PUBLISH",
      },
    ],
  },
  {
    id: "founder-invites",
    label: "دعوات المؤسسين",
    items: [
      {
        id: "founder-invites-list",
        path: "/founder-invites",
        label: "دعوات المؤسسين",
        requiredPermission: "INVITES_MANAGE",
      },
    ],
  },
  {
    id: "pro-grants",
    label: "منح Pro",
    items: [
      {
        id: "pro-grants-list",
        path: "/pro-grants",
        label: "منح Pro",
        requiredPermission: "GRANTS_MANAGE",
      },
    ],
  },
  {
    id: "plans",
    label: "الخطط والمزايا",
    items: [
      {
        id: "plans-list",
        path: "/plans",
        label: "الخطط والمزايا",
        requiredPermission: "GRANTS_MANAGE",
      },
    ],
  },
  {
    id: "system",
    label: "النظام",
    items: [
      {
        id: "system-health",
        path: "/system/health",
        label: "الصحة",
        requiredPermission: "AUDIT_READ",
      },
      {
        id: "system-flags",
        path: "/system/flags",
        label: "الأعلام والإعدادات",
        requiredPermission: "FLAGS_MANAGE",
      },
      {
        id: "system-emergency",
        path: "/system/emergency",
        label: "إجراءات الطوارئ",
        requiredPermission: "FLAGS_MANAGE",
      },
      {
        id: "system-legal",
        path: "/system/legal",
        label: "الوثائق القانونية",
        requiredPermission: "CMS_PUBLISH",
      },
      {
        id: "system-staff",
        path: "/system/staff",
        label: "الموظفون",
        requiredPermission: "STAFF_MANAGE",
      },
      {
        id: "system-audit",
        path: "/system/audit",
        label: "سجل التدقيق",
        requiredPermission: "AUDIT_READ",
      },
    ],
  },
];

export const ALL_ADMIN_NAV_ITEMS: readonly AdminNavItem[] =
  ADMIN_NAV_GROUPS.flatMap((group) => group.items);

export function hasAdminPermission(
  adminMe: AdminMe | null,
  permission: AdminPermission,
): boolean {
  if (!adminMe) return false;
  if (adminMe.role === "OWNER_SUPERADMIN") return true;
  return adminMe.permissions.includes(permission);
}

export type AdminEnvironmentBadge = "LOCAL" | "STAGING" | "PRODUCTION";

export function resolveEnvironmentBadge(raw?: string): AdminEnvironmentBadge {
  const value = (raw ?? import.meta.env.VITE_ENV_NAME ?? "dev")
    .trim()
    .toLowerCase();
  if (value === "prod" || value === "production") return "PRODUCTION";
  if (value === "staging") return "STAGING";
  return "LOCAL";
}

export function visibleNavGroups(adminMe: AdminMe | null): AdminNavGroup[] {
  if (!adminMe) return [];
  const groups: AdminNavGroup[] = [];
  for (const group of ADMIN_NAV_GROUPS) {
    const allowed = group.items.filter((item) =>
      hasAdminPermission(adminMe, item.requiredPermission),
    );
    if (allowed.length > 0) {
      groups.push({ ...group, items: allowed });
    }
  }
  return groups;
}
