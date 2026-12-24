import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter, Route, Routes } from "react-router-dom";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { Account360Page } from "./Account360Page";
import { AccountsPage } from "./AccountsPage";

const mocks = vi.hoisted(() => ({
  search: vi.fn(),
  detail: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./accountsApi", () => ({
  searchAdminAccounts: mocks.search,
  loadAdminAccountDetail: mocks.detail,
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

const sampleAccount = {
  id: "00000000-0000-4000-8000-0000000000aa",
  display_name: "سارة أحمد",
  masked_phone: "••••45",
  phone_verified: true,
  account_status: "ACTIVE" as const,
  created_at: "2026-12-01T10:00:00Z",
  version: 2,
  is_test: false,
  roles: ["CLIENT"],
  area_ids: [],
};

beforeEach(() => {
  vi.clearAllMocks();
});

test("AT-57 searches accounts and renders masked phone and Account 360 link", async () => {
  mocks.search.mockResolvedValue([sampleAccount]);
  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "OWNER_SUPERADMIN",
        permissions: ["ACCOUNT_RESTRICT", "SENSITIVE_REVEAL"],
        aal: "aal2",
      })}
    >
      <MemoryRouter>
        <AccountsPage />
      </MemoryRouter>
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("سارة أحمد")).toBeInTheDocument();
  expect(screen.getByText(/••••45/)).toBeInTheDocument();
  expect(screen.getByRole("link", { name: "عرض الحساب 360" })).toHaveAttribute(
    "href",
    `/accounts/${sampleAccount.id}`,
  );
});

test("AT-57 AT-42 TRUST_SAFETY without SENSITIVE_REVEAL cannot see reveal button and restricts with blank reason", async () => {
  mocks.detail.mockResolvedValue({
    account: sampleAccount,
    restrictions: [],
    brands: [],
    model: null,
    booking_counts: { CONFIRMED: 3 },
    collaboration_counts: {},
    moderation: [],
    audit: [],
  });
  mocks.send.mockResolvedValue({
    data: { state: "RESTRICTED", version: 3 },
    error: null,
  });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "TRUST_SAFETY",
        permissions: ["ACCOUNT_RESTRICT"],
        aal: "aal2",
      })}
    >
      <MemoryRouter initialEntries={[`/accounts/${sampleAccount.id}`]}>
        <Routes>
          <Route path="/accounts/:accountId" element={<Account360Page />} />
        </Routes>
      </MemoryRouter>
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("سارة أحمد")).toBeInTheDocument();
  expect(
    screen.queryByRole("button", { name: "كشف الرقم (مُدقّق)" }),
  ).not.toBeInTheDocument();

  await userEvent.click(
    screen.getByRole("button", { name: "تقييد أو إيقاف الحساب" }),
  );
  expect(screen.getByRole("button", { name: "تأكيد التقييد" })).toBeDisabled();

  await userEvent.selectOptions(
    screen.getByLabelText("رمز السبب"),
    "POLICY_VIOLATION",
  );
  await userEvent.type(
    screen.getByLabelText(/تبرير الإجراء/),
    "مخالفة سياسة المحتوى",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد التقييد" }));

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.restrictAccount",
      aggregate_id: sampleAccount.id,
      expected_version: 2,
      payload: expect.objectContaining({
        scope: "CONTENT_PUBLISH",
        reason_code: "POLICY_VIOLATION",
        reason_text: "مخالفة سياسة المحتوى",
      }),
    }),
  );
});

test("AT-42 audited phone reveal displays number temporarily when permitted", async () => {
  mocks.detail.mockResolvedValue({
    account: sampleAccount,
    restrictions: [],
    brands: [],
    model: null,
    booking_counts: {},
    collaboration_counts: {},
    moderation: [],
    audit: [],
  });
  mocks.send.mockResolvedValue({
    data: {
      state: "REVEALED",
      next_action: JSON.stringify({
        kind: "ACCOUNT_PHONE",
        value: "+201001234545",
        expires_at: new Date(Date.now() + 60_000).toISOString(),
      }),
    },
    error: null,
  });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "OWNER_SUPERADMIN",
        permissions: ["ACCOUNT_RESTRICT", "SENSITIVE_REVEAL"],
        aal: "aal2",
      })}
    >
      <MemoryRouter initialEntries={[`/accounts/${sampleAccount.id}`]}>
        <Routes>
          <Route path="/accounts/:accountId" element={<Account360Page />} />
        </Routes>
      </MemoryRouter>
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("سارة أحمد")).toBeInTheDocument();
  await userEvent.click(
    screen.getByRole("button", { name: "كشف الرقم (مُدقّق)" }),
  );
  await userEvent.selectOptions(
    screen.getByLabelText("رمز السبب"),
    "SAFETY_INVESTIGATION",
  );
  await userEvent.type(
    screen.getByLabelText(/تبرير الإجراء/),
    "مراجعة بلاغ سلامة موثق",
  );
  await userEvent.click(screen.getByRole("button", { name: "كشف مؤقت" }));

  expect(await screen.findByText(/\+201001234545/)).toBeInTheDocument();
});
