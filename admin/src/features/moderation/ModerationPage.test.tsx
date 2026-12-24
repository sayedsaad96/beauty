import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { ModerationPage } from "./ModerationPage";

const mocks = vi.hoisted(() => ({
  queue: vi.fn(),
  detail: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./moderationApi", () => ({
  loadModerationQueue: mocks.queue,
  loadModerationCaseDetail: mocks.detail,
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

test("AT-35 AT-42 opens masked report case detail and submits decision without editing content", async () => {
  mocks.queue.mockResolvedValue([
    {
      id: "case-1",
      entry_type: "CASE",
      category: "REPORT",
      severity: "HIGH",
      status: "OPEN",
      target_type: "PORTFOLIO_ITEM",
      target_id: "item-1",
      assigned_to: null,
      version: 1,
      created_at: "2026-12-20T10:00:00Z",
      sla_due_at: null,
    },
  ]);
  mocks.detail.mockResolvedValue({
    id: "case-1",
    case_code: "RPT-101",
    category: "REPORT",
    severity: "HIGH",
    status: "OPEN",
    version: 1,
    created_at: "2026-12-20T10:00:00Z",
    assigned_to: null,
    decided_by: null,
    decided_at: null,
    decision_code: null,
    decision_reason: null,
    target_type: "PORTFOLIO_ITEM",
    target_id: "item-1",
    target_snapshot: { title: "إطلالة عروس", status: "PUBLISHED" },
    appeal_of_case_id: null,
    appeal_statement: null,
    original_decision: null,
    content_hidden: false,
    reports: [
      {
        id: "r-1",
        reason_code: "SPAM",
        report_status: "LINKED_TO_CASE",
        created_at: "2026-12-20T10:00:00Z",
        reporter_masked: true,
      },
    ],
    evidence: [],
    timeline: [],
  });
  mocks.send.mockResolvedValue({ data: { state: "DECIDED" }, error: null });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "TRUST_SAFETY",
        permissions: ["MODERATION_DECIDE"],
        aal: "aal2",
      })}
    >
      <ModerationPage mode="reports" />
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("PORTFOLIO_ITEM")).toBeInTheDocument();
  await userEvent.click(screen.getByRole("button", { name: "عرض التفاصيل" }));

  expect(
    await screen.findByText(/مُبلِّغ محجوب \(1 بلاغ\)/),
  ).toBeInTheDocument();
  expect(screen.getByText(/إطلالة عروس/)).toBeInTheDocument();
  // Without ACCOUNT_RESTRICT, account suspension is hidden
  expect(
    screen.queryByRole("option", { name: /SUSPEND_ACCOUNT/ }),
  ).not.toBeInTheDocument();

  await userEvent.selectOptions(
    screen.getByLabelText("القرار"),
    "HIDE_CONTENT",
  );
  await userEvent.selectOptions(
    screen.getByLabelText("رمز السبب"),
    "SAFETY_POLICY",
  );
  await userEvent.type(
    screen.getByLabelText(/تبرير الإجراء/),
    "صورة مخالفة لمعايير النشر",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد القرار" }));

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.decideCase",
      aggregate_id: "case-1",
      expected_version: 1,
      payload: {
        decision: "HIDE_CONTENT",
        reason_code: "SAFETY_POLICY",
        reason_text: "صورة مخالفة لمعايير النشر",
      },
    }),
  );
});

test("AT-30 appeals view filters appeal cases and shows original decision", async () => {
  mocks.queue.mockResolvedValue([
    {
      id: "appeal-1",
      entry_type: "CASE",
      category: "APPEAL",
      severity: "NORMAL",
      status: "OPEN",
      target_type: "PORTFOLIO_ITEM",
      target_id: "item-2",
      assigned_to: null,
      version: 2,
      created_at: "2026-12-21T10:00:00Z",
      sla_due_at: null,
    },
  ]);
  mocks.detail.mockResolvedValue({
    id: "appeal-1",
    case_code: "APL-201",
    category: "APPEAL",
    severity: "NORMAL",
    status: "OPEN",
    version: 2,
    created_at: "2026-12-21T10:00:00Z",
    assigned_to: null,
    decided_by: null,
    decided_at: null,
    decision_code: null,
    decision_reason: null,
    target_type: "PORTFOLIO_ITEM",
    target_id: "item-2",
    target_snapshot: { title: "عمل تجميل" },
    appeal_of_case_id: "case-orig",
    appeal_statement: "تم توثيق الموافقة",
    original_decision: {
      decision_code: "HIDE_CONTENT",
      reason: "مراجعة حقوق",
      decided_by: "staff-a",
    },
    content_hidden: true,
    reports: [],
    evidence: [],
    timeline: [],
  });
  mocks.send.mockResolvedValue({ data: { state: "DECIDED" }, error: null });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "OWNER_SUPERADMIN",
        permissions: ["MODERATION_DECIDE", "ACCOUNT_RESTRICT"],
        aal: "aal2",
      })}
    >
      <ModerationPage mode="appeals" />
    </AdminAuthProvider>,
  );

  await userEvent.click(
    await screen.findByRole("button", { name: "عرض التفاصيل" }),
  );
  expect(await screen.findByText(/تم توثيق الموافقة/)).toBeInTheDocument();
  await userEvent.selectOptions(screen.getByLabelText("القرار"), "REVERSE");
  await userEvent.selectOptions(
    screen.getByLabelText("رمز السبب"),
    "APPEAL_REVIEWED",
  );
  await userEvent.type(
    screen.getByLabelText(/تبرير الإجراء/),
    "مراجعة مستقلة أثبتت الحقوق",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد القرار" }));

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.decideCase",
      payload: expect.objectContaining({ decision: "REVERSE" }),
    }),
  );
});
