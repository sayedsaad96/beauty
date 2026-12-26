import type { ReactNode } from "react";
import { useRoutes } from "react-router-dom";
import { PageState } from "../design/components";
import { AcceptStaffInvitePage } from "../features/auth/AcceptStaffInvitePage";
import { ForbiddenPage } from "../features/auth/ForbiddenPage";
import { LoginPage } from "../features/auth/LoginPage";
import { MfaPage } from "../features/auth/MfaPage";
import { SessionExpiredPage } from "../features/auth/SessionExpiredPage";
import { useAdminAuth } from "../features/auth/useAdminAuth";
import { StaffPage } from "../features/staff/StaffPage";
import { FlagsConfigPage } from "../features/flags-config/FlagsConfigPage";
import { Account360Page } from "../features/accounts/Account360Page";
import { AccountsPage } from "../features/accounts/AccountsPage";
import { AuditHealthPage } from "../features/audit-health/AuditHealthPage";
import { BrandTrustPage } from "../features/brand-trust/BrandTrustPage";
import { CastingReviewPage } from "../features/casting-review/CastingReviewPage";
import { CmsPage } from "../features/cms/CmsPage";
import { DisputesPage } from "../features/disputes/DisputesPage";
import { GrantsPage } from "../features/grants/GrantsPage";
import { FounderInvitesPage } from "../features/invites/FounderInvitesPage";
import { ModerationPage } from "../features/moderation/ModerationPage";
import { OverviewPage } from "../features/overview/OverviewPage";
import { PlansPage } from "../features/plans/PlansPage";
import { AreasPage } from "../features/reference-data/AreasPage";
import { CategoriesPage } from "../features/reference-data/CategoriesPage";
import { RecoveryPage } from "../features/recovery-emergency/RecoveryPage";
import { EmergencyPage } from "../features/recovery-emergency/EmergencyPage";
import { LegalDocsPage } from "../features/legal-docs/LegalDocsPage";
import { AdvancedAnalyticsPage } from "../features/p1-analytics/AdvancedAnalyticsPage";
import { MarketingCampaignsPage } from "../features/p1-campaigns/MarketingCampaignsPage";
import { AdminGovernanceP1Page } from "../features/p1-governance/AdminGovernanceP1Page";
import { AuthGuard } from "./AuthGuard";
import { Layout } from "./Layout";
import {
  ALL_ADMIN_NAV_ITEMS,
  hasAdminPermission,
  type AdminPermission,
} from "./nav";

function PermissionGuardedSection({
  title,
  requiredPermission,
}: {
  title: string;
  requiredPermission: AdminPermission;
}) {
  const { adminMe } = useAdminAuth();
  if (!hasAdminPermission(adminMe, requiredPermission)) {
    return <PageState status="forbidden" />;
  }
  return (
    <>
      <h1>{title}</h1>
      <section className="placeholder" aria-label="حالة القسم">
        <span className="placeholder-mark" aria-hidden="true" />
        <p>قريبًا</p>
      </section>
    </>
  );
}

function PermissionGuardedP1Route({
  requiredPermission,
  children,
}: {
  requiredPermission: AdminPermission;
  children: ReactNode;
}) {
  const { adminMe } = useAdminAuth();
  if (!hasAdminPermission(adminMe, requiredPermission)) {
    return <PageState status="forbidden" />;
  }
  return <>{children}</>;
}

function NotFound() {
  return (
    <>
      <h1>الصفحة غير موجودة</h1>
      <p className="intro">تحققي من عنوان الصفحة أو اختاري قسمًا من القائمة.</p>
    </>
  );
}

export function AppRoutes({ envName }: { envName?: string }) {
  return useRoutes([
    { path: "/login", element: <LoginPage /> },
    { path: "/accept-staff", element: <AcceptStaffInvitePage /> },
    { path: "/mfa", element: <MfaPage /> },
    { path: "/403", element: <ForbiddenPage /> },
    { path: "/session-expired", element: <SessionExpiredPage /> },
    {
      element: <AuthGuard />,
      children: [
        {
          element: <Layout envName={envName} />,
          children: [
            ...ALL_ADMIN_NAV_ITEMS.map((item) => ({
              path: item.path,
              element:
                item.id === "overview-home" ? (
                  <OverviewPage />
                ) : item.id === "accounts-list" ? (
                  <AccountsPage />
                ) : item.id === "safety-reports" ? (
                  <ModerationPage mode="reports" />
                ) : item.id === "safety-first-casting" ? (
                  <CastingReviewPage />
                ) : item.id === "safety-brand-trust" ? (
                  <BrandTrustPage />
                ) : item.id === "safety-disputes" ? (
                  <DisputesPage />
                ) : item.id === "safety-appeals" ? (
                  <ModerationPage mode="appeals" />
                ) : item.id === "content-cms" ? (
                  <CmsPage envName={envName} />
                ) : item.id === "content-categories" ? (
                  <CategoriesPage />
                ) : item.id === "content-areas" ? (
                  <AreasPage />
                ) : item.id === "founder-invites-list" ? (
                  <FounderInvitesPage />
                ) : item.id === "pro-grants-list" ? (
                  <GrantsPage />
                ) : item.id === "plans-list" ? (
                  <PlansPage />
                ) : item.id === "system-staff" ? (
                  <StaffPage />
                ) : item.id === "system-flags" ? (
                  <FlagsConfigPage />
                ) : item.id === "system-audit" ? (
                  <AuditHealthPage kind="audit" />
                ) : item.id === "system-health" ? (
                  <AuditHealthPage kind="health" />
                ) : item.id === "safety-recovery" ? (
                  <RecoveryPage />
                ) : item.id === "system-emergency" ? (
                  <EmergencyPage />
                ) : item.id === "system-legal" ? (
                  <LegalDocsPage />
                ) : (
                  <PermissionGuardedSection
                    title={item.label}
                    requiredPermission={item.requiredPermission}
                  />
                ),
            })),
            { path: "/accounts/:accountId", element: <Account360Page /> },
            {
              path: "/p1/campaigns",
              element: (
                <PermissionGuardedP1Route requiredPermission="CMS_PUBLISH">
                  <MarketingCampaignsPage envName={envName} />
                </PermissionGuardedP1Route>
              ),
            },
            {
              path: "/p1/analytics",
              element: (
                <PermissionGuardedP1Route requiredPermission="AUDIT_READ">
                  <AdvancedAnalyticsPage envName={envName} />
                </PermissionGuardedP1Route>
              ),
            },
            {
              path: "/p1/governance",
              element: (
                <PermissionGuardedP1Route requiredPermission="GRANTS_MANAGE">
                  <AdminGovernanceP1Page envName={envName} />
                </PermissionGuardedP1Route>
              ),
            },
            { path: "*", element: <NotFound /> },
          ],
        },
      ],
    },
  ]);
}
