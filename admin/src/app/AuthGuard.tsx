import { Navigate, Outlet, useLocation } from "react-router-dom";
import { useAdminAuth } from "../features/auth/useAdminAuth";
import { ForbiddenPage } from "../features/auth/ForbiddenPage";
import { StepUpMfaModal } from "../features/auth/StepUpMfaModal";

/**
 * Enforces verified aal2 + active server staff membership (`v_admin_me`)
 * before mounting any protected admin route or data query.
 */
export function AuthGuard() {
  const { status, adminMe } = useAdminAuth();
  const location = useLocation();

  if (status === "loading") {
    return (
      <div className="auth-page" dir="rtl" aria-busy="true">
        <main className="auth-card">
          <p className="intro">جاري التحقق من الجلسة والصلاحيات...</p>
        </main>
      </div>
    );
  }

  if (status === "unauthenticated") {
    return (
      <Navigate
        to="/login"
        replace
        state={{ from: `${location.pathname}${location.search}` }}
      />
    );
  }

  if (status === "session_expired") {
    return <Navigate to="/session-expired" replace />;
  }

  if (status === "needs_mfa_enroll" || status === "needs_mfa_challenge") {
    return <Navigate to="/mfa" replace />;
  }

  if (status === "forbidden" || !adminMe || adminMe.aal !== "aal2") {
    return <ForbiddenPage />;
  }

  return (
    <>
      <Outlet />
      <StepUpMfaModal />
    </>
  );
}
