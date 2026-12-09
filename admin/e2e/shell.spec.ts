import { expect, test } from "@playwright/test";

test("unauthenticated admin shell redirects to Arabic RTL login without prefill", async ({
  page,
}) => {
  await page.goto("/accounts");
  await expect(page).toHaveURL(/\/login$/);
  await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  await expect(
    page.getByRole("heading", { name: "دخول لوحة الإدارة الداخلية" }),
  ).toBeVisible();
  await expect(page.getByLabel("البريد الإلكتروني")).toHaveValue("");
  await expect(page.getByLabel("كلمة المرور")).toHaveValue("");
  await expect(page.getByRole("combobox")).toHaveCount(0);
});
