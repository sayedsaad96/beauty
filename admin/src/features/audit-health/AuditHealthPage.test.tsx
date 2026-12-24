import { beforeEach, describe, expect, it, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { AuditHealthPage } from "./AuditHealthPage";
import * as api from "./operationsApi";

const auth = vi.hoisted(() => ({
  permissions: ["AUDIT_READ"],
  role: "OWNER_SUPERADMIN",
  stepUp: vi.fn(),
}));
vi.mock("../auth/useAdminAuth", () => ({
  useAdminAuth: () => ({
    adminMe: { permissions: auth.permissions, role: auth.role },
    requireRecentMfa: auth.stepUp,
  }),
}));
vi.mock("./operationsApi", async (original) => ({
  ...(await original<typeof import("./operationsApi")>()),
  loadAudit: vi.fn(),
  loadHealth: vi.fn(),
  retryOutbox: vi.fn(),
}));

const event: api.AuditEvent = {
  id: "91200000-0000-4000-8000-000000000001",
  request_id: "91200000-0000-4000-8000-000000000002",
  action_code: "admin.setFlag",
  target_type: "feature_flag",
  target_id: "91200000-0000-4000-8000-000000000003",
  actor_kind: "ADMIN",
  actor_user_id: "91200000-0000-4000-8000-000000000004",
  created_at: "2026-12-02T11:00:00Z",
  has_reason: true,
  before: { enabled: true },
  after: { enabled: false },
};
const dead: api.DeadLetter = {
  id: "91200000-0000-4000-8000-000000000012",
  event_type: "booking.completed",
  attempts: 8,
  occurred_at: event.created_at,
};
const period: api.SafetyPeriod = {
  period_start: "2026-11-30",
  period_end: "2026-12-07",
  metrics: {
    reports_opened_by_severity: { HIGH: 4 },
    reports_closed_by_severity: {},
    mean_time_to_action_hours: null,
    cases_actioned: 0,
    first_casting_approvals: 0,
    first_casting_rejections: 0,
    founder_activations: 0,
    completed_bookings: 0,
    grants_issued: 0,
    grants_expired: 0,
    action_return_30d: { cohort_size: 0, matured_30d: 0, returned_30d: 0 },
  },
};

describe("audit and operations", () => {
  beforeEach(() => {
    vi.resetAllMocks();
    auth.permissions = ["AUDIT_READ"];
    auth.role = "OWNER_SUPERADMIN";
    auth.stepUp.mockResolvedValue(true);
    vi.mocked(api.loadAudit).mockResolvedValue([event]);
    vi.mocked(api.loadHealth).mockResolvedValue({
      observedAt: Date.parse(event.created_at),
      health: {
        otp_24h: { sent: 4, failed: 2, rate_limited: 1 },
        outbox: {
          pending_count: 1,
          processing_count: 0,
          dead_count: 1,
          oldest_due_lag_seconds: 240,
        },
        booking_conflicts_24h: 3,
        recorded_command_outcomes_24h: 6,
        storage: { tracked_assets: 0, estimated_bytes: 0 },
        cost_estimates_egp: { otp_24h: null, tracked_storage_month: null },
        thresholds: { outbox_lag_seconds: 180 },
      },
      cron: [],
      dead: [dead],
      weekly: [period],
      monthly: [
        { ...period, period_start: "2026-12-01", period_end: "2027-01-01" },
      ],
    });
    vi.mocked(api.retryOutbox).mockResolvedValue();
  });

  it("uses audit filters and renders the projected M9-11 before and after", async () => {
    render(<AuditHealthPage kind="audit" />);
    expect(await screen.findByText("admin.setFlag")).toBeInTheDocument();
    expect(screen.getByText('{"enabled":true}')).toBeInTheDocument();
    expect(screen.getByText('{"enabled":false}')).toBeInTheDocument();
    fireEvent.change(screen.getByLabelText("معرّف المنفّذ"), {
      target: { value: event.actor_user_id },
    });
    fireEvent.change(screen.getByLabelText("معرّف الهدف"), {
      target: { value: event.target_id },
    });
    fireEvent.change(screen.getByLabelText("معرّف الطلب"), {
      target: { value: event.request_id },
    });
    fireEvent.change(screen.getByLabelText("رمز الإجراء"), {
      target: { value: event.action_code },
    });
    fireEvent.click(screen.getByRole("button", { name: "بحث" }));
    await waitFor(() =>
      expect(api.loadAudit).toHaveBeenLastCalledWith({
        p_actor: event.actor_user_id,
        p_action: event.action_code,
        p_target: event.target_id,
        p_request: event.request_id,
      }),
    );
  });

  it("denies access before making any queries without AUDIT_READ", () => {
    auth.permissions = [];
    render(<AuditHealthPage kind="health" />);
    expect(screen.getByRole("alert")).toBeInTheDocument();
    expect(api.loadHealth).not.toHaveBeenCalled();
    expect(api.loadAudit).not.toHaveBeenCalled();
  });

  it("lets Trust Safety switch reporting periods and omits retry controls", async () => {
    auth.role = "TRUST_SAFETY";
    render(<AuditHealthPage kind="health" />);
    await screen.findByText("تقرير السلامة والأداء");
    expect(api.loadHealth).toHaveBeenCalledWith(false);
    expect(
      screen.queryByRole("button", { name: "إعادة المحاولة" }),
    ).not.toBeInTheDocument();
    expect(screen.getByText(/بلغ حد التنبيه/)).toBeInTheDocument();
    fireEvent.change(screen.getByLabelText("الفترة", { exact: true }), {
      target: { value: "month" },
    });
    expect(
      screen.getByRole("option", { name: "2026-12-01" }),
    ).toBeInTheDocument();
  });

  it("reuses the Owner's retry request after an uncertain response", async () => {
    vi.mocked(api.retryOutbox).mockRejectedValueOnce(
      new Error("Network failure"),
    );
    render(<AuditHealthPage kind="health" />);
    fireEvent.click(
      await screen.findByRole("button", { name: "إعادة المحاولة" }),
    );
    expect(
      screen.getByRole("button", { name: "تأكيد إعادة التنفيذ" }),
    ).toBeDisabled();
    fireEvent.change(screen.getByLabelText("السبب"), {
      target: { value: "Dispatch recovered" },
    });
    fireEvent.click(
      screen.getByRole("button", { name: "تأكيد إعادة التنفيذ" }),
    );
    fireEvent.click(
      await screen.findByRole("button", { name: "إعادة إرسال الطلب" }),
    );
    await waitFor(() => expect(api.retryOutbox).toHaveBeenCalledTimes(2));
    const [first, second] = vi.mocked(api.retryOutbox).mock.calls;
    expect(auth.stepUp).toHaveBeenCalledTimes(2);
    expect(first[0]).toMatchObject({
      command: "admin.retryOutbox",
      aggregate_id: dead.id,
      payload: { reason_text: "Dispatch recovered" },
    });
    expect(second[0]).toEqual(first[0]);
  });
});
