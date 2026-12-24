import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { DisputesPage } from "./DisputesPage";

const mocks = vi.hoisted(() => ({
  queue: vi.fn(),
  detail: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./disputesApi", () => ({
  loadDisputesQueue: mocks.queue,
  loadDisputeDetail: mocks.detail,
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

beforeEach(() => {
  vi.clearAllMocks();
});

test("AT-16 booking dispute resolves under review with REFUND_DUE recommendation only", async () => {
  mocks.queue.mockResolvedValue([
    {
      kind: "BOOKING",
      id: "disp-1",
      aggregate_id: "book-1",
      status: "UNDER_REVIEW",
      aggregate_status: "DISPUTED",
      version: 5,
      opened_by_party: "CLIENT",
      reason_code: "NO_SHOW_DISPUTE",
      created_at: "2026-12-20T10:00:00Z",
      age_seconds: 90000,
      escalation_at: null,
      escalation_due: false,
    },
  ]);
  mocks.detail.mockResolvedValue({
    kind: "BOOKING",
    id: "disp-1",
    aggregate_id: "book-1",
    status: "UNDER_REVIEW",
    aggregate_status: "DISPUTED",
    version: 5,
    opened_by_party: "CLIENT",
    reason_code: "NO_SHOW_DISPUTE",
    parties: ["CLIENT", "BRAND"],
    payments: [],
    payment_status: "VERIFIED_MANUALLY",
    fulfillment_status: null,
    deliverables: [],
    timeline: [],
  });
  mocks.send.mockResolvedValue({ data: { state: "RESOLVED" }, error: null });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "OWNER_SUPERADMIN",
        permissions: ["MODERATION_DECIDE"],
        aal: "aal2",
      })}
    >
      <DisputesPage />
    </AdminAuthProvider>,
  );

  await userEvent.click(
    await screen.findByRole("button", { name: "عرض النزاع" }),
  );
  expect(
    screen.getByText(/لا تملك الإدارة تأكيد استلام الدفع/),
  ).toBeInTheDocument();
  expect(
    screen.queryByRole("button", { name: /RECEIVED_CONFIRMED/ }),
  ).not.toBeInTheDocument();

  await userEvent.selectOptions(
    screen.getByLabelText("قرار التسوية"),
    "REFUND_DUE",
  );
  await userEvent.type(
    screen.getByLabelText(/تبرير القرار/),
    "العربون مستحق للاسترداد بعد التحقق",
  );
  await userEvent.click(
    screen.getByRole("button", { name: "اعتماد قرار التسوية" }),
  );

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.resolveBookingDispute",
      aggregate_id: "book-1",
      expected_version: 5,
      payload: {
        dispute_id: "disp-1",
        action: "RESOLVE",
        resolution_code: "REFUND_DUE",
        reason_text: "العربون مستحق للاسترداد بعد التحقق",
      },
    }),
  );
});

test("AT-29 AT-39 collaboration dispute START_REVIEW sends exact 2-property payload", async () => {
  mocks.queue.mockResolvedValue([
    {
      kind: "COLLABORATION",
      id: "disp-2",
      aggregate_id: "agr-2",
      status: "OPEN",
      aggregate_status: "DISPUTED",
      version: 4,
      opened_by_party: "MODEL",
      reason_code: "DELIVERY_ISSUE",
      created_at: "2026-12-01T10:00:00Z",
      age_seconds: 2_000_000,
      escalation_at: "2026-12-10T10:00:00Z",
      escalation_due: true,
    },
  ]);
  mocks.detail.mockResolvedValue({
    kind: "COLLABORATION",
    id: "disp-2",
    aggregate_id: "agr-2",
    status: "OPEN",
    aggregate_status: "DISPUTED",
    version: 4,
    opened_by_party: "MODEL",
    reason_code: "DELIVERY_ISSUE",
    parties: ["MODEL", "BRAND"],
    payments: [],
    payment_status: "PENDING",
    fulfillment_status: "DISPUTED",
    deliverables: [],
    timeline: [],
  });
  mocks.send.mockResolvedValue({ data: { state: "UNDER_REVIEW" }, error: null });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "TRUST_SAFETY",
        permissions: ["MODERATION_DECIDE"],
        aal: "aal2",
      })}
    >
      <DisputesPage />
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("مستحق للتصعيد")).toBeInTheDocument();
  await userEvent.click(screen.getByRole("button", { name: "عرض النزاع" }));
  await userEvent.click(
    await screen.findByRole("button", { name: "بدء المراجعة" }),
  );

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.resolveDispute",
      aggregate_id: "agr-2",
      expected_version: 4,
      payload: {
        dispute_id: "disp-2",
        action: "START_REVIEW",
      },
    }),
  );
});
