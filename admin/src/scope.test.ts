import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { ALL_ADMIN_NAV_ITEMS } from "./app/nav";

// Matches commerce entity terms across snake_case, kebab-case, camelCase,
// and slash-delimited segments without writing literal forbidden route paths.
const commerceEntity =
  /(?:^|[^a-z0-9])(?:shops?|carts?|checkouts?|sellers?|products?|orders?)(?:$|[^a-z0-9])/i;

function hasCommerceEntity(value: string): boolean {
  return commerceEntity.test(value.replace(/([a-z0-9])([A-Z])/g, "$1 $2"));
}

describe("AT-63 admin commerce exclusion (FR-SC01)", () => {
  it("contains no commerce paths, IDs, or labels in admin navigation", () => {
    const offending = ALL_ADMIN_NAV_ITEMS.filter(
      (item) =>
        hasCommerceEntity(item.id) ||
        hasCommerceEntity(item.path) ||
        hasCommerceEntity(item.label),
    );
    expect(offending).toEqual([]);
    expect(ALL_ADMIN_NAV_ITEMS.length).toBeGreaterThan(0);
  });

  it("defines no commerce routes in admin router source", () => {
    const routerSource = readFileSync(
      resolve(process.cwd(), "src/app/router.tsx"),
      "utf8",
    );
    const routeLiterals = Array.from(
      routerSource.matchAll(/path\s*:\s*["']([^"']+)["']/g),
      (match) => match[1],
    );
    const offending = routeLiterals.filter((path) => hasCommerceEntity(path));
    expect(offending).toEqual([]);
  });
});
