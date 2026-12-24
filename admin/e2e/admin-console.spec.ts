import { expect, test } from "@playwright/test";

const PROTECTED_P0_ROUTES = [
  "/",
  "/accounts",
  "/safety/reports",
  "/safety/first-casting",
  "/safety/brand-trust",
  "/safety/disputes",
  "/safety/appeals",
  "/content/cms",
  "/content/categories",
  "/content/areas",
  "/founder-invites",
  "/pro-grants",
  "/plans",
  "/system/staff",
];

for (const route of PROTECTED_P0_ROUTES) {
  test(`AT-57 unauthenticated access to ${route} redirects to Arabic RTL login`, async ({
    page,
  }) => {
    await page.goto(route);
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
    await expect(
      page.getByRole("heading", { name: "دخول لوحة الإدارة الداخلية" }),
    ).toBeVisible();
  });
}
