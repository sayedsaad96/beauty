import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  fireEvent,
  render,
  screen,
  waitFor,
  within,
} from "@testing-library/react";
import { EmergencyPage } from "./EmergencyPage";
import { RecoveryPage } from "./RecoveryPage";
import * as api from "./operationsApi";

const auth = vi.hoisted(() => ({
  permissions: ["RECOVERY_REVIEW", "FLAGS_MANAGE", "AUDIT_READ"],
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
  loadRecoveryQueue: vi.fn(),
  loadEmergencyTargets: vi.fn(),
  loadExportPreview: vi.fn(),
  sendOperationsCommand: vi.fn(),
  downloadRestrictedExport: vi.fn(),
}));

const id = "91300000-0000-4000-8000-000000000030";
const target: api.EmergencyTarget = {
  id,
  action: "REVOKE_PROMO_GRANT",
  label: "PRO_GRANT",
  version: 3,
  status: "ACTIVE",
};
const pending: api.RecoveryCase = {
  id,
  brand_id: "brand",
  case_id: "case",
  status: "PENDING_SECOND_REVIEW",
  version: 2,
  first_recommendation: "APPROVE",
  review_step: "SECOND",
  can_review: false,
  evidence_types: ["BRAND_OWNERSHIP"],
  created_at: "2026-12-01T12:00:00Z",
};
const link = {
  download_path: `/functions/v1/ops-command?export=${id}&signature=${"a".repeat(64)}`,
  expires_at: "2100-01-01T00:00:00Z",
};

describe("M9-13 operations", () => {
  beforeEach(() => {
    vi.resetAllMocks();
    auth.permissions = ["RECOVERY_REVIEW", "FLAGS_MANAGE", "AUDIT_READ"];
    auth.role = "OWNER_SUPERADMIN";
    auth.stepUp.mockResolvedValue(true);
    vi.mocked(api.loadRecoveryQueue).mockResolvedValue([pending]);
    vi.mocked(api.loadEmergencyTargets).mockResolvedValue([target]);
    vi.mocked(api.loadExportPreview).mockResolvedValue({
      kind: "AUDIT",
      fields: ["date", "action_code"],
      row_count: 1,
    });
    vi.mocked(api.sendOperationsCommand).mockResolvedValue({
      next_action: null,
    });
  });

  it("hides second-review controls for the first reviewer", async () => {
    auth.role = "TRUST_SAFETY";
    render(<RecoveryPage />);
    expect(await screen.findByText("يتطلب مراجع مستقل")).toBeInTheDocument();
    expect(
      screen.queryByRole("button", { name: "مراجعة تانية" }),
    ).not.toBeInTheDocument();
    expect(screen.getByText("إثبات ملكية البراند")).toBeInTheDocument();
  });

  it("blocks emergency tools for Trust Safety even with forged client permissions", () => {
    auth.role = "TRUST_SAFETY";
    render(<EmergencyPage />);
    expect(screen.getByRole("alert")).toBeInTheDocument();
    expect(api.loadEmergencyTargets).not.toHaveBeenCalled();
    expect(api.loadExportPreview).not.toHaveBeenCalled();
  });

  it("keeps a single grant target and command key when an emergency retry is uncertain", async () => {
    vi.mocked(api.sendOperationsCommand).mockRejectedValueOnce(
      new Error("Connection interrupted"),
    );
    render(<EmergencyPage />);
    fireEvent.click(
      await screen.findByRole("button", { name: "إلغاء منحة Pro" }),
    );
    const modal = screen.getByRole("dialog");
    const confirm = within(modal).getByRole("button", {
      name: "تأكيد الإجراء",
    });
    expect(confirm).toBeDisabled();
    fireEvent.change(within(modal).getByLabelText("السبب"), {
      target: { value: "Incident evidence" },
    });
    fireEvent.click(confirm);
    fireEvent.click(
      await within(modal).findByRole("button", { name: "إعادة إرسال الإجراء" }),
    );
    await waitFor(() =>
      expect(api.sendOperationsCommand).toHaveBeenCalledTimes(2),
    );
    const [first, second] = vi.mocked(api.sendOperationsCommand).mock.calls;
    expect(first[0]).toMatchObject({
      aggregate_id: id,
      expected_version: 3,
      payload: { action: "REVOKE_PROMO_GRANT" },
    });
    expect(second[0]).toEqual(first[0]);
    expect(auth.stepUp).toHaveBeenCalledTimes(2);
  });

  it("requires separate MFA on export before issue and before authenticated download", async () => {
    vi.mocked(api.sendOperationsCommand).mockResolvedValue({
      next_action: JSON.stringify(link),
    });
    render(<EmergencyPage />);
    expect(await screen.findByText("رمز الإجراء")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "اعتماد تصدير" }));
    fireEvent.change(screen.getByLabelText("غرض التصدير"), {
      target: { value: "Monthly audit" },
    });
    fireEvent.click(
      screen.getByRole("button", { name: "تأكيد وإصدار الرابط" }),
    );
    const download = await screen.findByRole("button", { name: "تنزيل الملف" });
    expect(api.downloadRestrictedExport).not.toHaveBeenCalled();
    auth.stepUp.mockResolvedValueOnce(false);
    fireEvent.click(download);
    await waitFor(() => expect(download).toBeEnabled());
    expect(api.downloadRestrictedExport).not.toHaveBeenCalled();
    fireEvent.click(download);
    await waitFor(() =>
      expect(api.downloadRestrictedExport).toHaveBeenCalledWith(link),
    );
    expect(auth.stepUp).toHaveBeenCalledTimes(3);
  });
});
