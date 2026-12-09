import { expect, test } from "@playwright/test";

const staffEmail = process.env.E2E_ADMIN_EMAIL ?? "";
const staffPassword = process.env.E2E_ADMIN_PASSWORD ?? "";
const staffTotpCode = process.env.E2E_ADMIN_TOTP_CODE ?? "";

test.describe("M1-13 Admin login and TOTP MFA (AT-57)", () => {
  test("blocks protected admin routes when unauthenticated", async ({
    page,
  }) => {
    await page.goto("/system-audit");
    await expect(page).toHaveURL(/\/login$/);
    await expect(
      page.getByRole("heading", { name: "دخول لوحة الإدارة الداخلية" }),
    ).toBeVisible();
  });

  test("signs in seeded staff with password and TOTP to reach aal2 shell", async ({
    page,
  }) => {
    test.skip(
      !staffEmail || !staffPassword || !staffTotpCode,
      "Set E2E_ADMIN_EMAIL, E2E_ADMIN_PASSWORD, and E2E_ADMIN_TOTP_CODE against an isolated test target.",
    );

    await page.goto("/login");
    await page.getByLabel("البريد الإلكتروني").fill(staffEmail);
    await page.getByLabel("كلمة المرور").fill(staffPassword);
    await page.getByRole("button", { name: "متابعة إلى التحقق الثنائي" }).click();

    await expect(page).toHaveURL(/\/mfa$/);
    await page.getByLabel("رمز التحقق (٦ أرقام)").fill(staffTotpCode);
    await page.getByRole("button", { name: "تأكيد الرمز" }).click();

    await expect(
      page.getByRole("navigation", { name: "التنقل الرئيسي" }),
    ).toBeVisible();
  });
});
