import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { AdminAuthProvider } from "../features/auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../features/auth/types";
import { AppRoutes } from "./router";

function adapterFor(adminMe: AdminMe): AdminAuthAdapter {
  return {
    hasActiveSession: async () => true,
    signInWithPassword: async () => ({ ok: true, data: undefined }),
    getAssuranceLevel: async () => ({
      currentLevel: "aal2",
      nextLevel: "aal2",
      lastTotpVerifiedAtMs: Date.now(),
    }),
    listTotpFactors: async () => [{ id: "f-1", status: "verified" }],
    enrollTotp: async () => ({ ok: false, error: "ENROLL_FAILED" }),
    verifyTotp: async () => ({ ok: true, data: undefined }),
    fetchAdminMe: async () => adminMe,
    signOut: async () => undefined,
    subscribeAuthChanges: () => () => undefined,
  };
}

test("AT-57 OWNER_SUPERADMIN sees all P0 groups, environment badge, scope indicator, timer, and zero P1 items", async () => {
  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "OWNER_SUPERADMIN",
        permissions: [
          "MODERATION_DECIDE",
          "CASTING_REVIEW",
          "ACCOUNT_RESTRICT",
          "CMS_PUBLISH",
          "GRANTS_MANAGE",
          "INVITES_MANAGE",
          "FLAGS_MANAGE",
          "AUDIT_READ",
          "SENSITIVE_REVEAL",
          "RECOVERY_REVIEW",
          "STAFF_MANAGE",
        ],
        aal: "aal2",
      })}
    >
      <MemoryRouter initialEntries={["/"]}>
        <AppRoutes envName="staging" />
      </MemoryRouter>
    </AdminAuthProvider>,
  );

  const navigation = await screen.findByRole("navigation", {
    name: "التنقل الرئيسي",
  });
  expect(navigation.closest('[dir="rtl"]')).not.toBeNull();
  expect(screen.getByText("STAGING")).toBeInTheDocument();
  expect(
    screen.getByText("نطاق البيانات: حسابات الاختبار مستبعدة"),
  ).toBeInTheDocument();
  expect(screen.getByLabelText("الوقت المتبقي للجلسة")).toBeInTheDocument();
  expect(screen.getByText("المالك الأعلى")).toBeInTheDocument();

  for (const label of [
    "نظرة عامة",
    "الحسابات",
    "البلاغات",
    "مراجعة أول Casting",
    "ثقة البراندات",
    "النزاعات",
    "الاستئنافات",
    "استرداد الملكية",
    "CMS",
    "التصنيفات",
    "المناطق",
    "دعوات المؤسسين",
    "منح Pro",
    "الخطط والمزايا",
    "الصحة",
    "الأعلام والإعدادات",
    "الوثائق القانونية",
    "الموظفون",
    "سجل التدقيق",
  ]) {
    expect(
      within(navigation).getByRole("link", { name: label }),
    ).toBeInTheDocument();
  }

  expect(
    within(navigation).queryByRole("link", {
      name: /الحملات|الشرائح|الرسائل المجدولة|المنح الجماعية/,
    }),
  ).not.toBeInTheDocument();

  await userEvent.click(
    within(navigation).getByRole("link", { name: "الحسابات" }),
  );
  expect(screen.getByRole("heading", { name: "الحسابات" })).toBeInTheDocument();
});

test("AT-57 TRUST_SAFETY does not see grants, invites, CMS, flags, legal, or staff items and is blocked by direct route", async () => {
  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "TRUST_SAFETY",
        permissions: [
          "MODERATION_DECIDE",
          "CASTING_REVIEW",
          "ACCOUNT_RESTRICT",
          "AUDIT_READ",
          "RECOVERY_REVIEW",
        ],
        aal: "aal2",
      })}
    >
      <MemoryRouter initialEntries={["/pro-grants"]}>
        <AppRoutes envName="prod" />
      </MemoryRouter>
    </AdminAuthProvider>,
  );

  const navigation = await screen.findByRole("navigation", {
    name: "التنقل الرئيسي",
  });
  expect(screen.getByText("PRODUCTION")).toBeInTheDocument();
  expect(screen.getByText("الثقة والسلامة")).toBeInTheDocument();

  // Allowed items visible
  for (const allowed of [
    "نظرة عامة",
    "الحسابات",
    "البلاغات",
    "مراجعة أول Casting",
    "استرداد الملكية",
    "سجل التدقيق",
  ]) {
    expect(
      within(navigation).getByRole("link", { name: allowed }),
    ).toBeInTheDocument();
  }

  // Owner-only items hidden
  for (const hidden of [
    "منح Pro",
    "الخطط والمزايا",
    "دعوات المؤسسين",
    "CMS",
    "الأعلام والإعدادات",
    "الوثائق القانونية",
    "الموظفون",
  ]) {
    expect(
      within(navigation).queryByRole("link", { name: hidden }),
    ).not.toBeInTheDocument();
  }

  // Direct navigation to /pro-grants shows permission-denied PageState
  expect(
    screen.getByText("ليس لديكِ صلاحية لعرض هذا القسم"),
  ).toBeInTheDocument();
});
