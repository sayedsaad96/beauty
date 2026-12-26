import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { MarketingCampaignsPage } from "./MarketingCampaignsPage";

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

test("AT-55 AT-61 shows disabled banner when marketing_campaigns flag is OFF", () => {
  render(<MarketingCampaignsPage enabled={false} />);
  expect(screen.getByText("ميزة معطّلة")).toBeInTheDocument();
  expect(screen.queryByRole("button", { name: /Dry Run/ })).toBeNull();
});

test("AT-55 AT-61 locks mandatory marketing consent suppression and previews dry run", async () => {
  render(<MarketingCampaignsPage enabled />);
  const consentLock = screen.getByRole("checkbox");
  expect(consentLock).toBeChecked();
  expect(consentLock).toBeDisabled();

  await userEvent.click(
    screen.getByRole("button", { name: "تشغيل معاينة تجريبية (Dry Run)" }),
  );
  expect(await screen.findByRole("status")).toHaveTextContent(
    "مقيّدة بموافقة التسويق فقط",
  );
});

test("AT-55 AT-61 reads live marketing_campaigns flag and dispatches dryRun/approve commands", async () => {
  mockLoadFlags.mockResolvedValue({ marketing_campaigns: true });
  mockSendOpsCommand
    .mockResolvedValueOnce({ state: "DRY_RUN", next_action: "eligible=10" })
    .mockResolvedValueOnce({ state: "APPROVED" });

  render(<MarketingCampaignsPage envName="staging" />);

  const idInput = await screen.findByPlaceholderText("UUID");
  await userEvent.type(idInput, "11111111-1111-4111-8111-111111111111");

  await userEvent.click(
    screen.getByRole("button", { name: "تشغيل معاينة تجريبية (Dry Run)" }),
  );
  expect(await screen.findByRole("status")).toHaveTextContent("DRY_RUN");
  expect(mockSendOpsCommand).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.dryRunCampaign",
      aggregate_id: "11111111-1111-4111-8111-111111111111",
    }),
  );

  await userEvent.click(
    screen.getByRole("button", { name: "اعتماد الحملة (موافقة ثانية)" }),
  );
  expect(await screen.findByRole("status")).toHaveTextContent("APPROVED");
  expect(mockSendOpsCommand).toHaveBeenCalledWith(
    expect.objectContaining({
      command: "admin.approveMarketingCampaign",
      aggregate_id: "11111111-1111-4111-8111-111111111111",
    }),
  );
});
