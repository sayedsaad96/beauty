import { NavLink, Outlet } from "react-router-dom";

export function Layout({
  sections,
}: {
  sections: readonly { path: string; label: string }[];
}) {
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
        <header className="topbar">لوحة الإدارة</header>
        <main className="content" id="main-content">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
