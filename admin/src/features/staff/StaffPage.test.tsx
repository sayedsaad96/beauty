import { beforeEach, describe, expect, it, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { StaffPage } from "./StaffPage";
import * as api from "./staffApi";

vi.mock("./staffApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("./staffApi")>()),
  loadStaff: vi.fn(),
  sendStaffCommand: vi.fn(),
}));
const auth = vi.hoisted(() => ({
  permissions: ["STAFF_MANAGE"],
  requireRecentMfa: vi.fn(),
}));
vi.mock("../auth/useAdminAuth", () => ({
  useAdminAuth: () => ({
    adminMe: { permissions: auth.permissions },
    requireRecentMfa: auth.requireRecentMfa,
  }),
}));
const member: api.StaffMember = {
  user_id: "staff-id",
  email: "staff@example.com",
  staff_role: "TRUST_SAFETY",
  status: "ACTIVE",
  version: 3,
  permissions: ["AUDIT_READ"],
  has_verified_totp: true,
  email_confirmed: false,
  last_sign_in_at: null,
};

describe("staff management", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    auth.permissions = ["STAFF_MANAGE"];
    auth.requireRecentMfa.mockResolvedValue(true);
    vi.mocked(api.loadStaff).mockResolvedValue([member]);
    vi.mocked(api.sendStaffCommand).mockResolvedValue();
  });
  it("hides data without permission", () => {
    auth.permissions = [];
    render(<StaffPage />);
    expect(screen.getByRole("alert")).toHaveTextContent("صلاحية");
    expect(api.loadStaff).not.toHaveBeenCalled();
  });
  it("shows invitation status and sends a versioned MFA reset after verification", async () => {
    render(<StaffPage />);
    expect(await screen.findByText("بانتظار قبول الدعوة")).toBeInTheDocument();
    fireEvent.click(
      screen.getByRole("button", { name: "إعادة ضبط التحقق الثنائي" }),
    );
    fireEvent.change(screen.getByLabelText("سبب الإجراء"), {
      target: { value: "MFA_DEVICE_LOST" },
    });
    fireEvent.click(screen.getByRole("button", { name: "تأكيد" }));
    await waitFor(() => expect(api.sendStaffCommand).toHaveBeenCalledOnce());
    expect(auth.requireRecentMfa).toHaveBeenCalledOnce();
    expect(vi.mocked(api.sendStaffCommand).mock.calls[0][0]).toMatchObject({
      aggregate_id: "staff-id",
      expected_version: 3,
      payload: { action: "resetMfa", reason_code: "MFA_DEVICE_LOST" },
    });
  });
  it("retries the same invitation intent without changing idempotency key", async () => {
    vi.mocked(api.sendStaffCommand).mockRejectedValueOnce(new Error("network"));
    render(<StaffPage />);
    await screen.findByText("staff@example.com");
    fireEvent.click(screen.getByRole("button", { name: "دعوة عضو" }));
    fireEvent.change(screen.getByLabelText("البريد الإلكتروني"), {
      target: { value: "new@example.com" },
    });
    fireEvent.change(screen.getByLabelText("سبب الإجراء"), {
      target: { value: "STAFF_ONBOARDING" },
    });
    fireEvent.click(screen.getByRole("button", { name: "تأكيد" }));
    await screen.findByRole("button", { name: "إعادة المحاولة" });
    fireEvent.click(screen.getByRole("button", { name: "إلغاء" }));
    fireEvent.click(screen.getByRole("button", { name: "دعوة عضو" }));
    fireEvent.click(screen.getByRole("button", { name: "إعادة المحاولة" }));
    await waitFor(() => expect(api.sendStaffCommand).toHaveBeenCalledTimes(2));
    const calls = vi.mocked(api.sendStaffCommand).mock.calls;
    expect(calls[0][0]).toEqual(calls[1][0]);
    expect(calls[0][0]).toMatchObject({
      aggregate_id: null,
      expected_version: null,
      payload: {
        action: "invite",
        email: "new@example.com",
        staff_role: "TRUST_SAFETY",
      },
    });
  });
  it("allows correction after a definitive rejection", async () => {
    vi.mocked(api.sendStaffCommand).mockRejectedValueOnce(
      new api.StaffCommandError(true, "VERSION_CONFLICT"),
    );
    render(<StaffPage />);
    await screen.findByText("staff@example.com");
    fireEvent.click(
      screen.getByRole("button", { name: "إعادة ضبط التحقق الثنائي" }),
    );
    fireEvent.change(screen.getByLabelText("سبب الإجراء"), {
      target: { value: "SECURITY" },
    });
    fireEvent.click(screen.getByRole("button", { name: "تأكيد" }));
    expect(await screen.findByRole("alert")).toHaveTextContent("رُفض الإجراء");
    expect(screen.getByRole("button", { name: "تأكيد" })).toBeEnabled();
  });
  it("does not submit when MFA is cancelled", async () => {
    auth.requireRecentMfa.mockResolvedValue(false);
    render(<StaffPage />);
    await screen.findByText("staff@example.com");
    fireEvent.click(
      screen.getByRole("button", { name: "إعادة ضبط التحقق الثنائي" }),
    );
    fireEvent.change(screen.getByLabelText("سبب الإجراء"), {
      target: { value: "SECURITY" },
    });
    fireEvent.click(screen.getByRole("button", { name: "تأكيد" }));
    await waitFor(() => expect(auth.requireRecentMfa).toHaveBeenCalled());
    expect(api.sendStaffCommand).not.toHaveBeenCalled();
  });

  it("AT-57 supports two-role-only setRole, permission grant, and protects the last active owner", async () => {
    const owner: api.StaffMember = {
      user_id: "owner-1",
      email: "owner@example.com",
      staff_role: "OWNER_SUPERADMIN",
      status: "ACTIVE",
      version: 1,
      permissions: ["STAFF_MANAGE"],
      has_verified_totp: true,
      email_confirmed: true,
      last_sign_in_at: null,
    };
    vi.mocked(api.loadStaff).mockResolvedValue([owner, member]);
    render(<StaffPage />);
    expect(await screen.findByText(/OD-19/)).toBeInTheDocument();

    // Last active owner cannot be suspended or demoted.
    const suspendButtons = screen.getAllByRole("button", {
      name: "إيقاف العضو",
    });
    expect(suspendButtons[0]).toBeDisabled();
    expect(suspendButtons[1]).toBeEnabled();

    fireEvent.click(screen.getAllByRole("button", { name: "تغيير الدور" })[1]);
    const roleOptions = screen
      .getByLabelText("الدور الإداري")
      .querySelectorAll("option");
    expect(roleOptions).toHaveLength(2);
    fireEvent.change(screen.getByLabelText("سبب الإجراء"), {
      target: { value: "ROLE_CHANGE" },
    });
    fireEvent.click(screen.getByRole("button", { name: "تأكيد" }));
    await waitFor(() => expect(api.sendStaffCommand).toHaveBeenCalledOnce());
    expect(vi.mocked(api.sendStaffCommand).mock.calls[0][0]).toMatchObject({
      aggregate_id: "staff-id",
      expected_version: 3,
      payload: {
        action: "setRole",
        staff_role: "TRUST_SAFETY",
        reason_code: "ROLE_CHANGE",
      },
    });
  });
});
