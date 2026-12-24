import { expect, test } from "@playwright/test";

for (const path of ["/system/emergency", "/safety/recovery"]) {
  test(`requires an authenticated session before showing ${path}`, async ({
    page,
  }) => {
    await page.goto(path);
    await expect(page).toHaveURL(/\/login$/);
    await expect(
      page.getByRole("heading", { name: "دخول لوحة الإدارة الداخلية" }),
    ).toBeVisible();
  });
}
