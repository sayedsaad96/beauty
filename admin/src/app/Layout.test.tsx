import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { AdminAuthProvider } from "../features/auth/AuthContext";
import type { AdminAuthAdapter } from "../features/auth/types";
import { AppRoutes } from "./router";

const labels = [
  "نظرة عامة",
  "الحسابات",
  "السلامة",
  "المحتوى",
  "دعوات المؤسسين",
  "منح الاحتراف",
  "الخطط",
  "النظام والتدقيق",
];

function authorizedAdapter(): AdminAuthAdapter {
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
    fetchAdminMe: async () => ({
      role: "OWNER_SUPERADMIN",
      permissions: ["AUDIT_READ"],
      aal: "aal2",
    }),
    signOut: async () => undefined,
    subscribeAuthChanges: () => () => undefined,
  };
}

test("renders the Arabic RTL shell with all P0 sections for an aal2 admin", async () => {
  render(
    <AdminAuthProvider adapter={authorizedAdapter()}>
      <MemoryRouter initialEntries={["/"]}>
        <AppRoutes />
      </MemoryRouter>
    </AdminAuthProvider>,
  );
  const navigation = await screen.findByRole("navigation", {
    name: "التنقل الرئيسي",
  });
  expect(navigation.closest('[dir="rtl"]')).not.toBeNull();
  for (const label of labels)
    expect(
      within(navigation).getByRole("link", { name: label }),
    ).toBeInTheDocument();
  expect(within(navigation).getAllByRole("link")).toHaveLength(8);
  expect(
    within(navigation).queryByRole("link", {
      name: /الحملات|الشرائح|الرسائل المجدولة/,
    }),
  ).not.toBeInTheDocument();
  expect(screen.getByText("المالك الأعلى")).toBeInTheDocument();
  expect(screen.getByText("قريبًا")).toBeInTheDocument();
  await userEvent.click(
    within(navigation).getByRole("link", { name: "الحسابات" }),
  );
  expect(screen.getByRole("heading", { name: "الحسابات" })).toBeInTheDocument();
});
