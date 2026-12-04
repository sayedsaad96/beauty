import { fail, files } from "./guard_utils.ts";

const findings: string[] = [];
for await (const path of files("lib")) {
  if (!path.endsWith(".dart") || path.startsWith("lib/design_system/")) {
    continue;
  }
  const source = await Deno.readTextFile(path);
  const rules: [string, RegExp][] = [
    ["raw color", /\bColor\s*\(\s*0x[0-9a-fA-F]+/g],
    ["raw font size", /\bTextStyle\s*\([^)]*?\bfontSize\s*:/gs],
    ["raw duration", /\bDuration\s*\(\s*milliseconds\s*:/g],
  ];
  for (const [label, pattern] of rules) {
    for (const match of source.matchAll(pattern)) {
      const line = source.slice(0, match.index).split("\n").length;
      findings.push(`${label} in ${path}:${line}`);
    }
  }
}
fail(findings);
