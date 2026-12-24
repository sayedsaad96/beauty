import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { GrantsPage } from "./GrantsPage";

const mocks = vi.hoisted(() => ({
  grants: vi.fn(),
  bundles: vi.fn(),
  detail: vi.fn(),
  preview: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./grantsApi", () => ({
  loadPromoGrants: mocks.grants,
  loadApprovedProBundles: mocks.bundles,
  loadPromoGrantDetail: mocks.detail,
  previewPromoGrant: mocks.preview,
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

test("AT-59 AT-60 AT-62 shows expiring grant, disables USER target, previews 0 EGP, and revokes grant", async () => {
  mocks.grants.mockResolvedValue([
    {
      id: "gr-1",
      brand_id: "brand-1",
      brand_name: "استوديو نور",
      benefit_bundle_id: "bun-1",
      bundle_version: 2,
      limits: { branches_max: 3 },
      starts_at: "2026-12-01T00:00:00Z",
      expires_at: "2027-01-01T00:00:00Z",
      grant_status: "ACTIVE",
      effective_status: "EXPIRING_SOON",
      source: "MANUAL_ADMIN",
      invite_claim_id: null,
      version: 1,
      created_at: "2026-12-01T00:00:00Z",
      revoked_at: null,
    },
  ]);
  mocks.bundles.mockResolvedValue([
    {
      id: "bun-1",
      code: "PRO",
      version: 2,
      status: "APPROVED",
      limits: { branches_max: 3 },
    },
  ]);
  mocks.preview.mockResolvedValue({
    brand_id: "brand-2",
    benefit_bundle_id: "bun-1",
    bundle_version: 2,
    limits: { branches_max: 3 },
    starts_at: "2026-12-24T00:00:00Z",
    expires_at: "2027-03-24T00:00:00Z",
    price_amount: 0,
    currency: "EGP",
    overlap: false,
  });
  mocks.detail.mockResolvedValue({
    id: "gr-1",
    brand_id: "brand-1",
    brand_name: "استوديو نور",
    benefit_bundle_id: "bun-1",
    bundle_version: 2,
    limits: { branches_max: 3 },
    starts_at: "2026-12-01T00:00:00Z",
    expires_at: "2027-01-01T00:00:00Z",
    grant_status: "ACTIVE",
    effective_status: "EXPIRING_SOON",
    source: "MANUAL_ADMIN",
    invite_claim_id: null,
    version: 1,
    created_at: "2026-12-01T00:00:00Z",
    revoked_at: null,
    history: [
      {
        id: "h-1",
        action_code: "admin.grantPromo",
        actor_user_id: "owner-1",
        reason_text: "مؤسسة",
        created_at: "2026-12-01T00:00:00Z",
      },
    ],
  });
  mocks.send.mockResolvedValue({ data: { state: "REVOKED" }, error: null });

  render(
    <AdminAuthProvider adapter={ownerAdapter}>
      <GrantsPage />
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("تنتهي قريبًا")).toBeInTheDocument();
  expect(
    screen.queryByRole("button", { name: /منح جماعية/ }),
  ).not.toBeInTheDocument();

  await userEvent.click(
    screen.getByRole("button", { name: "إصدار منحة Pro فردية" }),
  );
  expect(
    screen.getByRole("option", { name: /DOC-17/ }),
  ).toBeDisabled();
  await userEvent.type(screen.getByLabelText(/معرّف البراند/), "brand-2");
  await userEvent.click(
    screen.getByRole("button", { name: "معاينة المنحة قبل التأكيد" }),
  );
  expect(
    await screen.findByText(/0 ج\.م — ليست إيرادًا ولا يوجد خصم تلقائي \(الإصدار/),
  ).toBeInTheDocument();
  await userEvent.click(screen.getByRole("button", { name: "إلغاء" }));

  await userEvent.click(screen.getByRole("button", { name: "عرض السجل" }));
  await userEvent.click(
    await screen.findByRole("button", { name: "إلغاء المنحة" }),
  );
  await userEvent.type(
    screen.getByLabelText(/السبب/),
    "إيقاف المنحة بناءً على مراجعة",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد الإجراء" }));

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.revokePromo",
      aggregate_id: "gr-1",
      expected_version: 1,
    }),
  );
});
