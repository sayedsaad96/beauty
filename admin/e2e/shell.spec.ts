import { expect, test } from "@playwright/test";

test("navigates the Arabic admin shell", async ({ page }) => {
  await page.goto("/");
  await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  await expect(
    page.getByRole("navigation", { name: "التنقل الرئيسي" }).getByRole("link"),
  ).toHaveCount(8);
  await page.getByRole("link", { name: "الحسابات" }).click();
  await expect(page.getByRole("heading", { name: "الحسابات" })).toBeVisible();
  await expect(page.getByText("قريبًا")).toBeVisible();
});
