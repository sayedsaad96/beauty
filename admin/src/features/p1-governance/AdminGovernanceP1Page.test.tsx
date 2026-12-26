import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminGovernanceP1Page } from "./AdminGovernanceP1Page";

const mockLoadFlags = vi.fn<() => Promise<Record<string, boolean>>>();
const mockSendOpsCommand = vi.fn();

vi.mock("../../lib/supabase", () => ({
  getAdminSupabaseClient: () => ({
    from: () => ({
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
      }),
    }),
  }),
}));

vi.mock("../../lib/opsCommand", async (importOriginal) => {
  const actual =
    await importOriginal<typeof import("../../lib/opsCommand")>();
  return {
    ...actual,
    sendOpsCommand: (cmd: unknown) => mockSendOpsCommand(cmd),
  };
});

beforeEach(() => {
  mockLoadFlags.mockReset();
  mockSendOpsCommand.mockReset();
});

test("AT-60 shows disabled banner when p1_admin_roles_sso flag is OFF", () => {
  render(<AdminGovernanceP1Page enabled={false} />);
  expect(screen.getByText("ميزة معطّلة")).toBeInTheDocument();
});

test("AT-60 lists 4 P1 roles and enforces dual-approval & cost cap on bulk grants", async () => {
  const onApprove = vi.fn();
  render(
    <AdminGovernanceP1Page
      enabled
      currentAdminId="owner-2"
      costCapEgp={5000}
      onApproveRequest={onApprove}
      requests={[
        {
          id: "req-self",
          requestedBy: "owner-2",
          targetCount: 5,
          estimatedCostEgp: 1000,
          status: "PENDING_DUAL_APPROVAL",
        },
        {
          id: "req-cap",
          requestedBy: "owner-1",
          targetCount: 50,
          estimatedCostEgp: 9000,
          status: "PENDING_DUAL_APPROVAL",
        },
        {
          id: "req-ok",
          requestedBy: "owner-1",
          targetCount: 10,
          estimatedCostEgp: 2000,
          status: "PENDING_DUAL_APPROVAL",
        },
      ]}
    />,
  );

  for (const role of [
    "CONTENT_MANAGER",
    "GROWTH_MARKETER",
    "SUPPORT",
    "FINANCE_READ",
  ]) {
    expect(screen.getByText(role)).toBeInTheDocument();
  }

  await userEvent.click(
    screen.getByRole("tab", { name: "المنح الجماعية (موافقة مزدوجة)" }),
  );
  const buttons = screen.getAllByRole("button", {
    name: "اعتماد ثاني (موافقة مزدوجة)",
  });
  expect(buttons[0]).toBeDisabled();
  expect(buttons[1]).toBeDisabled();
  expect(buttons[2]).toBeEnabled();

  await userEvent.click(buttons[2]);
  expect(onApprove).toHaveBeenCalledWith("req-ok");
});

test("AT-60 dispatches admin.requestDualAction with totp_required=true and approveDualAction", async () => {
  mockLoadFlags.mockResolvedValue({ p1_admin_roles_sso: true });
  mockSendOpsCommand
    .mockResolvedValueOnce({ entity_id: "sso-req-1" })
    .mockResolvedValueOnce({ state: "APPROVED" });

  render(
    <AdminGovernanceP1Page
      envName="staging"
      currentAdminId="owner-2"
      requests={[
        {
          id: "22222222-2222-4222-8222-222222222222",
          requestedBy: "owner-1",
          targetCount: 3,
          estimatedCostEgp: 500,
          status: "PENDING_DUAL_APPROVAL",
        },
      ]}
    />,
  );

  await userEvent.click(
    await screen.findByRole("tab", { name: "تسجيل الدخول الموحّد (SSO)" }),
  );
  await userEvent.type(
    screen.getByPlaceholderText("https://idp.example.com"),
    "https://sso.beauty.test",
  );
  await userEvent.type(
    screen.getByLabelText("سبب التحديث"),
    "ربط مزوّد الهوية للاختبار",
  );
  await userEvent.click(
    screen.getByRole("button", { name: "إرسال طلب تحديث SSO" }),
  );

  expect(await screen.findByRole("status")).toHaveTextContent("sso-req-1");
  expect(mockSendOpsCommand).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.requestDualAction",
      payload: expect.objectContaining({
        action_type: "SSO_CONFIG_UPDATE",
        action_payload: expect.objectContaining({
          issuer_url: "https://sso.beauty.test",
          totp_required: true,
        }),
      }),
    }),
  );

  await userEvent.click(
    screen.getByRole("tab", { name: "المنح الجماعية (موافقة مزدوجة)" }),
  );
  await userEvent.click(
    screen.getByRole("button", { name: "اعتماد ثاني (موافقة مزدوجة)" }),
  );
  expect(mockSendOpsCommand).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.approveDualAction",
      aggregate_id: "22222222-2222-4222-8222-222222222222",
    }),
  );
});
