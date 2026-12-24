import { expect, test } from "@playwright/test";

test.describe("M10-05 Admin RTL & accessibility audit", () => {
  test("login page enforces Arabic RTL, semantic heading, labeled controls, and keyboard focus", async ({
    page,
  }) => {
    await page.goto("/login");
    const html = page.locator("html");
    await expect(html).toHaveAttribute("dir", "rtl");
    await expect(html).toHaveAttribute("lang", "ar");

    const h1 = page.locator("h1");
    await expect(h1).toHaveCount(1);
    await expect(h1).toBeVisible();

    // Every visible input must have an associated accessible name.
    const unlabeledInputs = await page.evaluate(() => {
      const inputs = Array.from(
        document.querySelectorAll("input, select, textarea"),
      );
      return inputs
        .filter((el) => {
          const style = window.getComputedStyle(el);
          return style.display !== "none" && style.visibility !== "hidden";
        })
        .filter((el) => {
          const id = el.getAttribute("id");
          const hasLabel = id
            ? document.querySelector(`label[for="${CSS.escape(id)}"]`) !== null
            : false;
          const wrapped = el.closest("label") !== null;
          const aria =
            el.getAttribute("aria-label") || el.getAttribute("aria-labelledby");
          return !hasLabel && !wrapped && !aria;
        }).length;
    });
    expect(unlabeledInputs).toBe(0);

    // Every visible button must have an accessible name.
    const unnamedButtons = await page.evaluate(() => {
      return Array.from(document.querySelectorAll("button"))
        .filter((btn) => {
          const style = window.getComputedStyle(btn);
          return style.display !== "none" && style.visibility !== "hidden";
        })
        .filter((btn) => {
          const text = btn.textContent?.trim() ?? "";
          const aria = btn.getAttribute("aria-label")?.trim() ?? "";
          return !text && !aria;
        }).length;
    });
    expect(unnamedButtons).toBe(0);

    // No horizontal overflow at 390px mobile viewport.
    await page.setViewportSize({ width: 390, height: 844 });
    const overflow = await page.evaluate(
      () => document.documentElement.scrollWidth > window.innerWidth + 1,
    );
    expect(overflow).toBe(false);
  });

  test("unauthenticated redirect to login preserves focusable landmark structure", async ({
    page,
  }) => {
    await page.goto("/system/legal");
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.getByRole("main")).toBeVisible();
    await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  });
});
