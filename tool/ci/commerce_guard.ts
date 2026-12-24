import { fail, files } from "./guard_utils.ts";

// Split snake_case, kebab-case, camelCase and plural entity names.
const entity =
  /(?:^|[^a-z0-9])(?:shops?|carts?|checkouts?|sellers?|products?|orders?)(?:$|[^a-z0-9])/i;
function containsEntity(value: string): boolean {
  return entity.test(value.replace(/([a-z0-9])([A-Z])/g, "$1 $2"));
}
const findings: string[] = [];
for (const root of ["lib", "admin/src", "supabase/migrations"]) {
  for await (const path of files(root)) {
    if (path.slice(root.length + 1).split("/").some(containsEntity)) {
      findings.push(`Commerce filename: ${path}`);
    }
    if (/\.arb$/i.test(path)) {
      const data = JSON.parse(await Deno.readTextFile(path));
      for (const key of Object.keys(data)) {
        if (containsEntity(key.replace(/^@/, ""))) {
          findings.push(`Commerce ARB key in ${path}: ${key}`);
        }
      }
    } else if (/\.sql$/i.test(path)) {
      // Remove SQL strings and comments; SQL keywords ORDER BY are not identifiers.
      const sql = (await Deno.readTextFile(path)).replace(
        /--[^\n]*|\/\*[\s\S]*?\*\/|'(?:''|[^'])*'/g,
        " ",
      );
      const withoutOrderBy = sql.replace(/\border\s+by\b/gi, " ");
      for (
        const match of withoutOrderBy.matchAll(
          /"(?:""|[^"])+"|[A-Za-z_][A-Za-z_0-9]*/g,
        )
      ) {
        if (match[0].toLowerCase() === "order_value") continue;
        if (containsEntity(match[0])) {
          findings.push(`Commerce SQL identifier in ${path}: ${match[0]}`);
        }
      }
    } else if (/\.(dart|tsx?|jsx?)$/i.test(path)) {
      const text = await Deno.readTextFile(path);
      // Route declarations: named path/name values, router maps, and annotations.
      const routes =
        /(?:\b(?:path|routeName|routePath)\s*:\s*|\b(?:route|go|push|replace|navigate)\s*\(\s*|["'])(["']?)(\/[A-Za-z0-9_/:.-]+)\1/g;
      for (const match of text.matchAll(routes)) {
        if (containsEntity(match[2])) {
          findings.push(`Commerce route in ${path}: ${match[2]}`);
        }
      }
      const relativeRoutes =
        /\b(?:path|routeName|routePath)\s*:\s*["']([^"']+)["']/g;
      for (const match of text.matchAll(relativeRoutes)) {
        if (containsEntity(match[1])) {
          findings.push(`Commerce route in ${path}: ${match[1]}`);
        }
      }
    }
  }
}
fail(findings);
