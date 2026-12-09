import { NavLink, Outlet } from "react-router-dom";
import { useAdminAuth } from "../features/auth/useAdminAuth";
import type { AdminStaffRole } from "../features/auth/types";

function roleLabel(role: AdminStaffRole): string {
  return role === "OWNER_SUPERADMIN" ? "المالك الأعلى" : "الثقة والسلامة";
}

export function Layout({
  sections,
}: {
  sections: readonly { path: string; label: string }[];
}) {
  const { adminMe, idleWarningSecondsLeft, extendSession, signOut } =
    useAdminAuth();

  return (
    <div className="app-shell" dir="rtl">
      <aside className="sidebar">
        <div className="brand">
          <span className="brand-name">بيوتي</span>
        </div>
        <nav aria-label="التنقل الرئيسي">
          <ul className="nav-list">
            {sections.map((item) => (
              <li key={item.path}>
                <NavLink className="nav-link" to={item.path} end>
                  {item.label}
                </NavLink>
              </li>
            ))}
          </ul>
        </nav>
      </aside>
      <div className="workspace">
        <header className="topbar">
          <span>لوحة الإدارة</span>
          <div className="topbar-actions">
            {adminMe && (
              <span className="role-pill">{roleLabel(adminMe.role)}</span>
            )}
            <button
              type="button"
              className="btn btn-ghost btn-sm"
              onClick={() => void signOut()}
            >
              تسجيل الخروج
            </button>
          </div>
        </header>
        {idleWarningSecondsLeft !== null && (
          <div className="idle-banner" role="alert">
            <span>
              ستنتهي جلستكِ تلقائيًا بسبب عدم النشاط خلال {idleWarningSecondsLeft}{" "}
              ثانية.
            </span>
            <button
              type="button"
              className="btn btn-primary btn-sm"
              onClick={extendSession}
            >
              متابعة الجلسة
            </button>
          </div>
        )}
        <main className="content" id="main-content">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
