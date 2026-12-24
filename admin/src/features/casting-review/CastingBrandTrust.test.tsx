import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { BrandTrustPage } from "../brand-trust/BrandTrustPage";
import { CastingReviewPage } from "./CastingReviewPage";

const mocks = vi.hoisted(() => ({
  loadCastings: vi.fn(),
  loadTrust: vi.fn(),
  loadChecks: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./castingReviewApi", () => ({
  loadCastingsForReview: mocks.loadCastings,
}));
vi.mock("../brand-trust/brandTrustApi", () => ({
  loadBrandTrustQueue: mocks.loadTrust,
  loadBrandTrustChecks: mocks.loadChecks,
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

test("AT-23 casting review shows guard and locked-flag banners and approves casting", async () => {
  mocks.loadCastings.mockResolvedValue([
    {
      id: "cast-1",
      brand_id: "brand-1",
      branch_id: "branch-1",
      title: "جلسة تصوير زفاف",
      description: "تفاصيل الجلسة",
      work_type: "BRIDAL",
      venue_type: "STUDIO",
      venue_name: "استوديو القاهرة",
      venue_address_text: "المعادي",
      area_id: "area-1",
      starts_at: "2026-12-28T10:00:00Z",
      ends_at: "2026-12-28T14:00:00Z",
      model_slots: 2,
      compensation_type: "PAID",
      compensation_summary: "1500 ج.م",
      visibility: "PUBLIC_PROFESSIONAL",
      casting_status: "PUBLISHED",
      casting_review_state: "PENDING",
      revision: 1,
      version: 3,
      published_at: null,
    },
  ]);
  mocks.send.mockResolvedValue({ data: { state: "APPROVED" }, error: null });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "TRUST_SAFETY",
        permissions: ["CASTING_REVIEW", "MODERATION_DECIDE"],
        aal: "aal2",
      })}
    >
      <CastingReviewPage />
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("جلسة تصوير زفاف")).toBeInTheDocument();
  expect(
    screen.getByText(/الموافقة على الـ Casting لا تعني أهلية الموديل/),
  ).toBeInTheDocument();
  expect(
    screen.getByText(/مراجعة أول Casting مقفلة مفعّلة ولا يمكن تعطيلها/),
  ).toBeInTheDocument();
  expect(screen.queryByRole("switch")).not.toBeInTheDocument();

  await userEvent.click(screen.getByRole("button", { name: "مراجعة" }));
  await userEvent.selectOptions(screen.getByLabelText("القرار"), "APPROVE");
  await userEvent.selectOptions(
    screen.getByLabelText("رمز السبب"),
    "SAFE_AND_COMPLETE",
  );
  await userEvent.type(
    screen.getByLabelText(/تبرير الإجراء/),
    "بيانات المكان والتعويض واضحة",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد القرار" }));

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.reviewCasting",
      aggregate_id: "cast-1",
      expected_version: 3,
      payload: expect.objectContaining({ decision: "APPROVE" }),
    }),
  );
});

test("AT-32 brand trust displays checklist results and restricts brand with reason", async () => {
  mocks.loadTrust.mockResolvedValue([
    {
      brand_id: "brand-9",
      brand_status: "PUBLISHED",
      trust_status: "PENDING_REVIEW",
      version: 4,
    },
  ]);
  mocks.loadChecks.mockResolvedValue([
    {
      id: "chk-1",
      brand_id: "brand-9",
      check_type: "PHONE_VERIFIED",
      result: "PASS",
      evidence: {},
      checked_at: "2026-12-20T10:00:00Z",
    },
    {
      id: "chk-2",
      brand_id: "brand-9",
      check_type: "PORTFOLIO_MIN",
      result: "FAIL",
      evidence: {},
      checked_at: "2026-12-20T10:00:00Z",
    },
  ]);
  mocks.send.mockResolvedValue({ data: { state: "RESTRICTED" }, error: null });

  render(
    <AdminAuthProvider
      adapter={adapterFor({
        role: "TRUST_SAFETY",
        permissions: ["MODERATION_DECIDE"],
        aal: "aal2",
      })}
    >
      <BrandTrustPage />
    </AdminAuthProvider>,
  );

  await userEvent.click(
    await screen.findByRole("button", { name: "عرض الفحوصات والقرار" }),
  );
  expect(await screen.findByText("PHONE_VERIFIED")).toBeInTheDocument();
  expect(screen.getByText("PORTFOLIO_MIN")).toBeInTheDocument();

  await userEvent.selectOptions(screen.getByLabelText("القرار"), "RESTRICT");
  await userEvent.selectOptions(
    screen.getByLabelText("رمز السبب"),
    "CHECKS_FAILED",
  );
  await userEvent.type(
    screen.getByLabelText(/تبرير الإجراء/),
    "عدد أعمال البورتفوليو غير كافٍ",
  );
  await userEvent.click(screen.getByRole("button", { name: "تأكيد القرار" }));

  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.reviewBrandTrust",
      aggregate_id: "brand-9",
      expected_version: 4,
      payload: expect.objectContaining({ decision: "RESTRICT" }),
    }),
  );
});
