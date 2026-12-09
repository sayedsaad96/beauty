import { useRoutes } from "react-router-dom";
import { PageState } from "../design/components";
import { ForbiddenPage } from "../features/auth/ForbiddenPage";
import { LoginPage } from "../features/auth/LoginPage";
import { MfaPage } from "../features/auth/MfaPage";
import { SessionExpiredPage } from "../features/auth/SessionExpiredPage";
import { useAdminAuth } from "../features/auth/useAdminAuth";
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
              element: (
                <PermissionGuardedSection
                  title={item.label}
                  requiredPermission={item.requiredPermission}
                />
              ),
            })),
            { path: "*", element: <NotFound /> },
          ],
        },
      ],
    },
  ]);
}
