import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { OverviewPage } from "./OverviewPage";

const { loadOwnerOverviewMock } = vi.hoisted(() => ({
  loadOwnerOverviewMock: vi.fn(),
}));

vi.mock("./overviewApi", () => ({
  loadOwnerOverview: loadOwnerOverviewMock,
}));

function makeAdapter(adminMe: AdminMe): AdminAuthAdapter {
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

const ownerAdmin: AdminMe = {
  role: "OWNER_SUPERADMIN",
  permissions: ["AUDIT_READ", "MODERATION_DECIDE", "GRANTS_MANAGE"],
  aal: "aal2",
};

beforeEach(() => {
  vi.clearAllMocks();
});

test("AT-21 AT-57 renders owner aggregate metrics, test-data-excluded note, queue links, and zero MRR cards", async () => {
  loadOwnerOverviewMock.mockResolvedValue({
    refreshed_at: "2026-12-24T10:00:00Z",
    metrics: {
      accounts: {
        CLIENT: { registered: 12, activated: 9 },
        MODEL: { registered: 5, activated: 4 },
      },
      brands: { PUBLISHED: 3, DRAFT: 1 },
      branches: { ACTIVE: 4 },
      models: { ELIGIBLE: 3, PENDING_POLICY: 2 },
      bookings_7d: { CONFIRMED: 7 },
      bookings_30d: { CONFIRMED: 19 },
      castings: { open: 6, first_review_pending: 2 },
      open_reports: { HIGH: 1, NORMAL: 4 },
      otp_24h: { sent: 20, failed: 2, rate_limited: 1 },
      outbox: { ready: 3, dead: 1, lag_seconds: 15 },
      grants: { active: 4, expiring: 1 },
      founder_invites: {
        issued: 10,
        claimed: 6,
        activated: 4,
        granted: 2,
        expired: 1,
      },
    },
  });

  render(
    <AdminAuthProvider adapter={makeAdapter(ownerAdmin)}>
      <MemoryRouter>
        <OverviewPage />
      </MemoryRouter>
    </AdminAuthProvider>,
  );

  expect(await screen.findByText(/12 مسجّل · 9 مفعّل/)).toBeInTheDocument();
  expect(screen.getByText(/تم استبعاد بيانات الاختبار/)).toBeInTheDocument();
  expect(screen.getByText("v_admin_overview")).toBeInTheDocument();
  expect(screen.getByRole("link", { name: "فتح طابور البلاغات" })).toHaveAttribute(
    "href",
    "/safety/reports",
  );
  expect(screen.getByRole("link", { name: "مراجعة أول Casting" })).toHaveAttribute(
    "href",
    "/safety/first-casting",
  );
  expect(screen.getByRole("link", { name: "صحة النظام" })).toHaveAttribute(
    "href",
    "/system/health",
  );
  expect(screen.getByRole("link", { name: "إدارة المنح" })).toHaveAttribute(
    "href",
    "/pro-grants",
  );
  expect(screen.getByRole("link", { name: "دعوات المؤسسين" })).toHaveAttribute(
    "href",
    "/founder-invites",
  );
  expect(screen.queryByText(/MRR|الإيرادات|إيراد شهري/)).not.toBeInTheDocument();

  await userEvent.click(screen.getByRole("tab", { name: "آخر 30 يومًا" }));
  expect(screen.getByText("19")).toBeInTheDocument();
});

test("AT-57 TRUST_SAFETY sees scoped queue shortcuts without calling owner overview view", async () => {
  render(
    <AdminAuthProvider
      adapter={makeAdapter({
        role: "TRUST_SAFETY",
        permissions: ["AUDIT_READ", "MODERATION_DECIDE", "CASTING_REVIEW"],
        aal: "aal2",
      })}
    >
      <MemoryRouter>
        <OverviewPage />
      </MemoryRouter>
    </AdminAuthProvider>,
  );

  expect(
    await screen.findByText(/ملخص الوصول السريع لطوابير الثقة والسلامة/),
  ).toBeInTheDocument();
  expect(loadOwnerOverviewMock).not.toHaveBeenCalled();
  const links = screen.getAllByRole("link", { name: "فتح القائمة" });
  expect(links[0]).toHaveAttribute("href", "/safety/reports");
  expect(links.length).toBeGreaterThanOrEqual(3);
});
