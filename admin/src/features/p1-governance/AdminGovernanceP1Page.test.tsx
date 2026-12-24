import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, test, vi } from "vitest";
import { AdminGovernanceP1Page } from "./AdminGovernanceP1Page";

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
