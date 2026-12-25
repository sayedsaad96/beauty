import { expect, test } from "@playwright/test";

const P1_PROTECTED_ROUTES = [
  { path: "/p1/campaigns", tag: "AT-61" },
  { path: "/p1/analytics", tag: "AT-61" },
  { path: "/p1/governance", tag: "AT-60 AT-58" },
];

for (const route of P1_PROTECTED_ROUTES) {
  test(`${route.tag} unauthenticated access to ${route.path} redirects to Arabic RTL login`, async ({
    page,
  }) => {
    const errors: string[] = [];
    page.on("pageerror", (error) => errors.push(String(error)));

    await page.goto(route.path);
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
    await expect(
      page.getByRole("heading", { name: "دخول لوحة الإدارة الداخلية" }),
    ).toBeVisible();
    expect(errors).toEqual([]);
  });
}
