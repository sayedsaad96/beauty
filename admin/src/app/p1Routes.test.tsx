import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../features/auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../features/auth/types";
import { AppRoutes } from "./router";

const mockLoadFlags = vi.fn<() => Promise<Record<string, boolean>>>();

vi.mock("../lib/supabase", () => ({
  getAdminSupabaseClient: () => ({
    from: (table: string) => ({
      select: () => ({
        eq: async () => {
          const flags = await mockLoadFlags();
          return {
            data: Object.entries(flags).map(([key, enabled]) => ({
              key,
              enabled,
              environment: "staging",
            })),
            error: null,
          };
        },
        order: async () => ({
          data: table === "v_admin_marketing_campaigns" ? [] : [],
          error: null,
        }),
      }),
    }),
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

const ownerMe: AdminMe = {
  role: "OWNER_SUPERADMIN",
  permissions: [
    "MODERATION_DECIDE",
    "CASTING_REVIEW",
    "ACCOUNT_RESTRICT",
    "CMS_PUBLISH",
    "GRANTS_MANAGE",
    "INVITES_MANAGE",
    "FLAGS_MANAGE",
    "AUDIT_READ",
    "SENSITIVE_REVEAL",
    "RECOVERY_REVIEW",
    "STAFF_MANAGE",
  ],
  aal: "aal2",
};

const trustSafetyMe: AdminMe = {
  role: "TRUST_SAFETY",
  permissions: ["MODERATION_DECIDE", "AUDIT_READ"],
  aal: "aal2",
};

beforeEach(() => {
  mockLoadFlags.mockReset();
});

test("AT-57 AT-60 AT-61 P1 routes enforce permissions and default to OFF when live flags are false", async () => {
  mockLoadFlags.mockResolvedValue({
    marketing_campaigns: false,
    advanced_analytics: false,
    p1_admin_roles_sso: false,
  });

  render(
    <AdminAuthProvider adapter={adapterFor(trustSafetyMe)}>
      <MemoryRouter initialEntries={["/p1/campaigns"]}>
        <AppRoutes envName="staging" />
      </MemoryRouter>
    </AdminAuthProvider>,
  );
  expect(
    await screen.findByText("ليس لديكِ صلاحية لعرض هذا القسم"),
  ).toBeInTheDocument();
});

test("AT-55 AT-60 AT-61 P1 routes enable live feature pages when OWNER has flag ON", async () => {
  mockLoadFlags.mockResolvedValue({
    marketing_campaigns: true,
    advanced_analytics: false,
    p1_admin_roles_sso: true,
  });

  render(
    <AdminAuthProvider adapter={adapterFor(ownerMe)}>
      <MemoryRouter initialEntries={["/p1/campaigns"]}>
        <AppRoutes envName="staging" />
      </MemoryRouter>
    </AdminAuthProvider>,
  );
  expect(
    await screen.findByRole("button", { name: "تشغيل معاينة تجريبية (Dry Run)" }),
  ).toBeInTheDocument();
});
