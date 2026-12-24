import { beforeEach, describe, expect, it, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { LegalDocsPage } from "./LegalDocsPage";
import * as api from "./api";

vi.mock("./api", async (original) => ({
  ...(await original<typeof import("./api")>()),
  loadLegalDocuments: vi.fn(),
  loadEligibilityPolicies: vi.fn(),
}));

const auth = vi.hoisted(() => ({
  role: "OWNER_SUPERADMIN",
  permissions: ["CMS_PUBLISH"],
  requireRecentMfa: vi.fn().mockResolvedValue(true),
}));
vi.mock("../auth/useAdminAuth", () => ({
  useAdminAuth: () => ({
    adminMe: { role: auth.role, permissions: auth.permissions },
    requireRecentMfa: auth.requireRecentMfa,
  }),
}));

vi.mock("../../lib/opsCommand", async (original) => ({
  ...(await original<typeof import("../../lib/opsCommand")>()),
  sendOpsCommand: vi.fn().mockResolvedValue({ state: "APPROVED", version: 2 }),
}));

describe("LegalDocsPage (M9-14)", () => {
  beforeEach(() => {
    auth.role = "OWNER_SUPERADMIN";
    auth.permissions = ["CMS_PUBLISH"];
    vi.mocked(api.loadLegalDocuments).mockResolvedValue([
      {
        id: "doc-1",
        doc_type: "TERMS",
        version: 1,
        locale: "ar",
        body_md: "نص الشروط",
        status: "PUBLISHED",
        published_at: "2026-12-20T00:00:00Z",
        created_at: "2026-12-20T00:00:00Z",
      },
    ]);
    vi.mocked(api.loadEligibilityPolicies).mockResolvedValue([
      {
        version: 1,
        rules: {
          min_registration_age: 18,
          contract_age_rule: "UNRESOLVED_18_20_BLOCKED",
        },
        status: "APPROVED",
        approved_at: "2026-12-20T00:00:00Z",
        legal_ref: null,
        created_at: "2026-12-20T00:00:00Z",
      },
    ]);
  });

  it("AT-31 shows 18-20 blocked default and disables submit without legal reference", async () => {
    render(<LegalDocsPage />);
    await waitFor(() =>
      expect(screen.getByText("الوثائق القانونية وسياسة الأهلية")).toBeTruthy(),
    );

    fireEvent.click(screen.getByRole("tab", { name: /سياسة أهلية الموديلز/ }));
    expect(
      screen.getAllByText(/18–20: بانتظار القرار القانوني/).length,
    ).toBeGreaterThan(0);

    const submit = screen.getByRole("button", {
      name: /تسجيل إصدار السياسة/,
    }) as HTMLButtonElement;
    expect(submit.disabled).toBe(true);
  });
});
