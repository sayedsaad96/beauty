import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, test } from "vitest";
import { MarketingCampaignsPage } from "./MarketingCampaignsPage";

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
