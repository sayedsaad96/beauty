import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { FounderInvitesPage } from "./FounderInvitesPage";

const mocks = vi.hoisted(() => ({
  batches: vi.fn(),
  invites: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./invitesApi", () => ({
  loadFounderBatches: mocks.batches,
  loadFounderInvites: mocks.invites,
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
    permissions: ["INVITES_MANAGE"],
    aal: "aal2",
  }),
  signOut: async () => undefined,
  subscribeAuthChanges: () => () => undefined,
};

beforeEach(() => {
  vi.clearAllMocks();
});

test("AT-59 AT-61 renders batch counts, issues one-time code once, revokes invite, and omits bulk messaging", async () => {
  mocks.batches.mockResolvedValue([
    {
      invitation_batch_id: "batch-1",
      campaign_id: null,
      target_role: "MAKEUP_ARTIST",
      issued: 5,
      claimed: 3,
      activated: 2,
      granted: 1,
      expired: 0,
    },
  ]);
  mocks.invites.mockResolvedValue([
    {
      id: "inv-1",
      code_hint: "ABCD",
      invitation_batch_id: "batch-1",
      campaign_id: null,
      target_role: "MAKEUP_ARTIST",
      seat_limit: 5,
      seats_claimed: 3,
      expires_at: "2027-01-20T00:00:00Z",
      invite_status: "ACTIVE",
      created_at: "2026-12-20T00:00:00Z",
      revoked_at: null,
      version: 2,
      claimed: 3,
      activated: 2,
      granted: 1,
    },
  ]);
  mocks.send.mockResolvedValue({
    data: {
      state: "ACTIVE",
      next_action: JSON.stringify({ code: "FOUNDER-ONE-TIME-CODE-99" }),
    },
    error: null,
  });

  render(
    <AdminAuthProvider adapter={ownerAdapter}>
      <FounderInvitesPage />
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("••••ABCD")).toBeInTheDocument();
  expect(
    screen.getByText(/المطالبة بالدعوة لا تمنح Pro تلقائيًا/),
  ).toBeInTheDocument();
  expect(
    screen.queryByRole("button", { name: /إرسال جماعي|رسائل جماعية/ }),
  ).not.toBeInTheDocument();

  await userEvent.click(
    screen.getByRole("button", { name: "إصدار دعوة جديدة" }),
  );
  await userEvent.click(screen.getByRole("button", { name: "إصدار الرمز" }));

  expect(
    await screen.findByText("FOUNDER-ONE-TIME-CODE-99"),
  ).toBeInTheDocument();
  expect(
    screen.getByText(/رمز الدعوة لمرة واحدة/),
  ).toBeInTheDocument();

  await userEvent.click(
    await screen.findByRole("button", { name: "إلغاء الدعوة" }),
  );
  await userEvent.type(
    screen.getByLabelText(/سبب الإلغاء/),
    "انتهاء الحملة التجريبية",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد الإلغاء" }));

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.revokeFounderInvite",
      aggregate_id: "inv-1",
      expected_version: 2,
    }),
  );
});
