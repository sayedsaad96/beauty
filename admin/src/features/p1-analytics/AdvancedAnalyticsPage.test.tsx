import { render, screen } from "@testing-library/react";
import { expect, test } from "vitest";
import { AdvancedAnalyticsPage } from "./AdvancedAnalyticsPage";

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
