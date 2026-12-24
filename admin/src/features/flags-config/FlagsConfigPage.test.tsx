import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  fireEvent,
  render,
  screen,
  waitFor,
  within,
} from "@testing-library/react";
import { FlagsConfigPage } from "./FlagsConfigPage";
import * as api from "./flagsConfigApi";

vi.mock("./flagsConfigApi", async (original) => ({
  ...(await original<typeof import("./flagsConfigApi")>()),
  loadFlagsConfig: vi.fn(),
  sendFlagsCommand: vi.fn(),
}));

const auth = vi.hoisted(() => ({
  permissions: ["FLAGS_MANAGE"],
  requireRecentMfa: vi.fn(),
}));
vi.mock("../auth/useAdminAuth", () => ({
  useAdminAuth: () => ({
    adminMe: { permissions: auth.permissions },
    requireRecentMfa: auth.requireRecentMfa,
  }),
}));

const flags: api.FeatureFlag[] = [
  {
    id: "91100000-0000-4000-8000-000000000120",
    key: "model_registration_enabled",
    environment: "dev",
    enabled: true,
    stage: "P0_CONFIG",
    locked_reason: null,
    version: 3,
  },
  {
    id: "91100000-0000-4000-8000-000000000121",
    key: "PAID_SUBSCRIPTIONS",
    environment: "prod",
    enabled: false,
    stage: "BILLING_GATED",
    locked_reason: "Billing is locked pending OD-13.",
    version: 1,
  },
];
const config: api.AppConfig[] = [
  {
    key: "booking_request_ttl_hours",
    value: 24,
    value_type: "number",
    description: "Booking request lifetime in hours",
    min_value: 1,
    max_value: 168,
    locked_reason: null,
    version: 2,
  },
  {
    key: "trial_duration_days",
    value: null,
    value_type: "number",
    description: "Trial duration in days",
    min_value: null,
    max_value: null,
    locked_reason: "Trial duration requires OD-13.",
    version: null,
  },
];

describe("flags and config", () => {
  beforeEach(() => {
    vi.resetAllMocks();
    auth.permissions = ["FLAGS_MANAGE"];
    auth.requireRecentMfa.mockResolvedValue(true);
    vi.mocked(api.loadFlagsConfig).mockResolvedValue({ flags, config });
    vi.mocked(api.sendFlagsCommand).mockResolvedValue();
  });

  it("does not load admin settings without FLAGS_MANAGE", () => {
    auth.permissions = [];
    render(<FlagsConfigPage />);
    expect(screen.queryByRole("table")).not.toBeInTheDocument();
    expect(api.loadFlagsConfig).not.toHaveBeenCalled();
  });

  it("shows environments and lock reasons while omitting billing and trial edit controls", async () => {
    render(<FlagsConfigPage />);
    const lockedBilling = await screen.findByRole("row", {
      name: /PAID_SUBSCRIPTIONS/,
    });
    const lockedTrial = screen.getByRole("row", {
      name: /trial_duration_days/,
    });
    expect(within(lockedBilling).getByText("prod")).toBeInTheDocument();
    expect(
      within(lockedBilling).getByText("BILLING_GATED"),
    ).toBeInTheDocument();
    expect(
      within(lockedBilling).getByText("Billing is locked pending OD-13."),
    ).toBeInTheDocument();
    expect(
      within(lockedTrial).getByText("Trial duration requires OD-13."),
    ).toBeInTheDocument();
    expect(within(lockedBilling).queryByRole("button")).not.toBeInTheDocument();
    expect(within(lockedTrial).queryByRole("button")).not.toBeInTheDocument();
  });

  it("asks for a reason and retains the same versioned flag request on uncertain retry", async () => {
    vi.mocked(api.sendFlagsCommand).mockRejectedValueOnce(
      new Error("Connection interrupted"),
    );
    render(<FlagsConfigPage />);
    const row = await screen.findByRole("row", {
      name: /model_registration_enabled/,
    });
    fireEvent.click(within(row).getByRole("button", { name: "تعديل" }));
    expect(screen.getByRole("button", { name: "تأكيد" })).toBeDisabled();
    fireEvent.change(screen.getByLabelText("السبب"), {
      target: { value: "Pilot pause" },
    });
    fireEvent.click(screen.getByRole("button", { name: "تأكيد" }));

    fireEvent.click(
      await screen.findByRole("button", { name: "إعادة المحاولة" }),
    );
    await waitFor(() => expect(api.sendFlagsCommand).toHaveBeenCalledTimes(2));
    const [first, second] = vi.mocked(api.sendFlagsCommand).mock.calls;
    expect(auth.requireRecentMfa).toHaveBeenCalledTimes(2);
    expect(first[0]).toMatchObject({
      command: "admin.setFlag",
      expected_version: 3,
      aggregate_id: flags[0].id,
      payload: { enabled: false, reason_text: "Pilot pause" },
    });
    expect(second[0]).toEqual(first[0]);
  });

  it("validates configuration bounds and stops when MFA step-up is cancelled", async () => {
    auth.requireRecentMfa.mockResolvedValue(false);
    render(<FlagsConfigPage />);
    const row = await screen.findByRole("row", {
      name: /booking_request_ttl_hours/,
    });
    fireEvent.click(within(row).getByRole("button", { name: "تعديل" }));
    fireEvent.change(screen.getByLabelText("السبب"), {
      target: { value: "Pilot booking hours" },
    });
    const input = screen.getByLabelText("القيمة الجديدة");
    fireEvent.change(input, { target: { value: "169" } });
    expect(screen.getByRole("button", { name: "تأكيد" })).toBeDisabled();
    fireEvent.change(input, { target: { value: "48" } });
    fireEvent.click(screen.getByRole("button", { name: "تأكيد" }));
    await waitFor(() => expect(auth.requireRecentMfa).toHaveBeenCalledOnce());
    expect(api.sendFlagsCommand).not.toHaveBeenCalled();
  });
});
