import { render, screen } from "@testing-library/react";
import { beforeEach, expect, test, vi } from "vitest";
import { AdvancedAnalyticsPage } from "./AdvancedAnalyticsPage";
import type { FunnelCohortRow } from "./p1AnalyticsApi";

const mockLoadFlags = vi.fn<() => Promise<Record<string, boolean>>>();
const mockLoadFunnels = vi.fn<() => Promise<FunnelCohortRow[]>>();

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

vi.mock("./p1AnalyticsApi", () => ({
  loadCampaignFunnels: () => mockLoadFunnels(),
}));

beforeEach(() => {
  mockLoadFlags.mockReset();
  mockLoadFunnels.mockReset();
});

test("AT-61 shows disabled state when advanced_analytics flag is OFF", () => {
  render(<AdvancedAnalyticsPage enabled={false} />);
  expect(screen.getByText("ميزة معطّلة")).toBeInTheDocument();
});

test("AT-61 renders privacy-safe funnel columns without promo-as-revenue", () => {
  render(
    <AdvancedAnalyticsPage
      enabled
      rows={[
        {
          segment: "FOUNDER_CAIRO",
          invited: 40,
          onboarded: 28,
          firstAction: 19,
          week4Return: 11,
          trialToPaid: 0,
          campaignCostEgp: 0,
        },
      ]}
    />,
  );
  expect(
    screen.getByText(/المنح الترويجية لا تُحتسب أبدًا كإيرادات/),
  ).toBeInTheDocument();
  expect(screen.getByText("FOUNDER_CAIRO")).toBeInTheDocument();
  expect(screen.getByText("عودة الأسبوع 4")).toBeInTheDocument();
});

test("AT-61 loads live campaign funnels when flag is ON", async () => {
  mockLoadFlags.mockResolvedValue({ advanced_analytics: true });
  mockLoadFunnels.mockResolvedValue([
    {
      segment: "BRAND (11111111)",
      invited: 12,
      onboarded: 9,
      firstAction: 0,
      week4Return: 0,
      trialToPaid: 0,
      campaignCostEgp: 0,
    },
  ]);

  render(<AdvancedAnalyticsPage envName="staging" />);
  expect(await screen.findByText("BRAND (11111111)")).toBeInTheDocument();
  expect(mockLoadFunnels).toHaveBeenCalledTimes(1);
});
