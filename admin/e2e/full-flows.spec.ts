import { expect, test } from "@playwright/test";

// M10-12 Admin full-flow route protection & RTL smoke suite (AT-23, AT-30, AT-31, AT-32, AT-35, AT-43, AT-46, AT-57, AT-58, AT-60, AT-61, AT-62).
const FULL_FLOW_ROUTES = [
  { path: "/safety/reports", tag: "AT-35" },
  { path: "/safety/appeals", tag: "AT-30" },
  { path: "/safety/first-casting", tag: "AT-23" },
  { path: "/safety/brand-trust", tag: "AT-32" },
  { path: "/safety/disputes", tag: "AT-29" },
  { path: "/safety/recovery", tag: "AT-42" },
  { path: "/content/cms", tag: "AT-58" },
  { path: "/founder-invites", tag: "AT-59 AT-61" },
  { path: "/pro-grants", tag: "AT-60 AT-62" },
  { path: "/plans", tag: "AT-43 AT-46" },
  { path: "/system/legal", tag: "AT-31" },
  { path: "/system/emergency", tag: "AT-57" },
  { path: "/system/health", tag: "AT-44" },
  { path: "/system/audit", tag: "AT-57" },
];

for (const item of FULL_FLOW_ROUTES) {
  test(`M10-12 ${item.tag} ${item.path} enforces auth guard and Arabic RTL login`, async ({
    page,
  }) => {
    await page.goto(item.path);
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
    await expect(page.locator("html")).toHaveAttribute("lang", "ar");
    await expect(
      page.getByRole("heading", { name: "دخول لوحة الإدارة الداخلية" }),
    ).toBeVisible();
  });
}
