import { useRoutes } from "react-router-dom";
import { Layout } from "./Layout";

const sections = [
  { path: "/", label: "نظرة عامة" },
  { path: "/accounts", label: "الحسابات" },
  { path: "/safety", label: "السلامة" },
  { path: "/content", label: "المحتوى" },
  { path: "/founder-invites", label: "دعوات المؤسسين" },
  { path: "/pro-grants", label: "منح الاحتراف" },
  { path: "/plans", label: "الخطط" },
  { path: "/system-audit", label: "النظام والتدقيق" },
] as const;

function Placeholder({ title }: { title: string }) {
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

export function AppRoutes() {
  return useRoutes([
    {
      element: <Layout sections={sections} />,
      children: [
        ...sections.map(({ path, label }) => ({
          path,
          element: <Placeholder title={label} />,
        })),
        { path: "*", element: <NotFound /> },
      ],
    },
  ]);
}
