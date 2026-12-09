import { NavLink, Outlet } from "react-router-dom";
import { useAdminAuth } from "../features/auth/useAdminAuth";
import type { AdminStaffRole } from "../features/auth/types";
import { resolveEnvironmentBadge, visibleNavGroups } from "./nav";

function roleLabel(role: AdminStaffRole): string {
  return role === "OWNER_SUPERADMIN" ? "المالك الأعلى" : "الثقة والسلامة";
}

function formatSessionTimer(seconds: number): string {
  const safe = Math.max(0, Math.floor(seconds));
  const mins = String(Math.floor(safe / 60)).padStart(2, "0");
  const secs = String(safe % 60).padStart(2, "0");
  return `${mins}:${secs}`;
}

export function Layout({ envName }: { envName?: string }) {
  const {
    adminMe,
    idleWarningSecondsLeft,
    sessionSecondsRemaining,
    extendSession,
    signOut,
  } = useAdminAuth();

  const groups = visibleNavGroups(adminMe);
  const envBadge = resolveEnvironmentBadge(envName);

  return (
    <div className="app-shell" dir="rtl">
      <aside className="sidebar">
        <div className="brand">
          <span className="brand-name">بيوتي</span>
          <span
            className={`env-badge env-badge-${envBadge.toLowerCase()}`}
            aria-label={`البيئة: ${envBadge}`}
          >
            {envBadge}
          </span>
        </div>
        <nav aria-label="التنقل الرئيسي">
          {groups.map((group) => (
            <div key={group.id} className="nav-group">
              {group.items.length > 1 && (
                <p className="nav-group-title">{group.label}</p>
              )}
              <ul className="nav-list">
                {group.items.map((item) => (
                  <li key={item.id}>
                    <NavLink
                      className="nav-link"
                      to={item.path}
                      end={item.path === "/"}
                    >
                      {item.label}
                    </NavLink>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </nav>
      </aside>
      <div className="workspace">
        <header className="topbar">
          <div className="topbar-meta">
            <span className="topbar-title">لوحة الإدارة</span>
            <span className="scope-indicator">
              نطاق البيانات: حسابات الاختبار مستبعدة
            </span>
          </div>
          <div className="topbar-actions">
            {sessionSecondsRemaining !== null && (
              <span
                className="session-timer"
                aria-label="الوقت المتبقي للجلسة"
                dir="ltr"
              >
                {formatSessionTimer(sessionSecondsRemaining)}
              </span>
            )}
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
              ستنتهي جلستكِ تلقائيًا بسبب عدم النشاط خلال{" "}
              {idleWarningSecondsLeft} ثانية.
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
