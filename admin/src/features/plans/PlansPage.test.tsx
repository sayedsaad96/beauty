import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { PlansPage } from "./PlansPage";

const mocks = vi.hoisted(() => ({
  plans: vi.fn(),
  bundles: vi.fn(),
  impact: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./plansApi", () => ({
  loadPricingPlans: mocks.plans,
  loadBenefitBundles: mocks.bundles,
  loadBenefitBundleImpact: mocks.impact,
}));
vi.mock("../../lib/supabase", () => ({
  getAdminSupabaseClient: () => ({
    auth: {
      getSession: async () => ({
        data: { session: { access_token: "test-token" } },
        error: null,
      }),
    },
    functions: {
      invoke: async (_fn: string, opts: { body: unknown }) =>
        mocks.send(opts.body),
    },
  }),
}));

const ownerAdapter: AdminAuthAdapter = {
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
  fetchAdminMe: async (): Promise<AdminMe> => ({
    role: "OWNER_SUPERADMIN",
    permissions: ["GRANTS_MANAGE"],
    aal: "aal2",
  }),
  signOut: async () => undefined,
  subscribeAuthChanges: () => () => undefined,
};

beforeEach(() => {
  vi.clearAllMocks();
});

test("AT-43 AT-46 shows Billing OFF, disables trial duration, hides edit on APPROVED bundle, previews impact, and handles OD11_APPROVAL_REQUIRED", async () => {
  mocks.plans.mockResolvedValue([
    {
      id: "plan-1",
      code: "FREE",
      audience: "BRAND",
      status: "ACTIVE",
      bundle_id: "b-approved",
      bundle_version: 1,
      bundle_status: "APPROVED",
      billing_enabled: false,
    },
  ]);
  mocks.bundles.mockResolvedValue([
    {
      id: "b-approved",
      code: "FREE",
      version: 1,
      revision: 2,
      status: "APPROVED",
      limits: {
        portfolio_published_max: 5,
        branches_max: 1,
        managers_max: 1,
        castings_published_per_month: 2,
        insights_level: "BASIC",
      },
      approved_by: "owner-1",
      approved_at: "2026-12-01T00:00:00Z",
      approval_ref: null,
    },
    {
      id: "b-draft",
      code: "PRO",
      version: 2,
      revision: 1,
      status: "DRAFT",
      limits: {
        portfolio_published_max: 25,
        branches_max: 3,
        managers_max: 5,
        castings_published_per_month: 10,
        insights_level: "EXTENDED_90D",
      },
      approved_by: null,
      approved_at: null,
      approval_ref: null,
    },
  ]);
  mocks.impact.mockResolvedValue({
    bundle_id: "b-draft",
    bundle_version: 2,
    limits: {
      portfolio_published_max: 25,
      branches_max: 3,
      managers_max: 5,
      castings_published_per_month: 10,
      insights_level: "EXTENDED_90D",
    },
    brands_above_any_limit: 2,
    over_limit_counts: { branches_max: 1, managers_max: 1 },
  });
  mocks.send.mockResolvedValue({
    data: { error: { code: "OD11_APPROVAL_REQUIRED", retryable: false } },
    error: null,
  });

  render(
    <AdminAuthProvider adapter={ownerAdapter}>
      <PlansPage />
    </AdminAuthProvider>,
  );

  expect(await screen.findByText(/Billing OFF/)).toBeInTheDocument();
  expect(screen.getByLabelText(/مدة الفترة التجريبية/)).toBeDisabled();
  // Only the single DRAFT bundle shows an edit button; APPROVED has none.
  expect(
    await screen.findAllByRole("button", { name: "تعديل المسودة" }),
  ).toHaveLength(1);

  await userEvent.click(
    screen.getAllByRole("button", { name: "معاينة الأثر" })[1],
  );
  expect(
    await screen.findByText(/لا تُحذف بيانات البراندات الحالية/),
  ).toBeInTheDocument();
  await userEvent.click(screen.getAllByRole("button", { name: "إغلاق" })[0]);

  await userEvent.click(screen.getByRole("button", { name: "اعتماد" }));
  await userEvent.type(
    screen.getByLabelText(/السبب/),
    "محاولة اعتماد قبل OD-11",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد" }));

  expect(
    await screen.findByText(/اعتماد حزمة Pro يتطلب سجل موافقة OD-11/),
  ).toBeInTheDocument();
});
