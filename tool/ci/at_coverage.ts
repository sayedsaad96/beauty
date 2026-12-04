import { dirname, join, relative } from "node:path";

type Matrix = Map<string, string>;
type Evidence = { name: string; data: unknown };
type Row = Record<string, unknown>;
type Required = {
  at: string;
  layer: string;
  caseId: string;
  environment: string;
  providerMode: string;
  gates: string[];
};
type Result = {
  at: string;
  layer: string;
  caseId: string;
  status: string;
  providerMode: string;
};
const isObject = (v: unknown): v is Row =>
  typeof v === "object" && v !== null && !Array.isArray(v);
const identifier = (v: unknown): v is string =>
  typeof v === "string" && /^[A-Za-z0-9][A-Za-z0-9_.:-]*$/.test(v);
const atId = (v: unknown): v is string =>
  typeof v === "string" && /^AT-\d{2}$/.test(v);
const key = (v: { at: string; layer: string; caseId: string }) =>
  JSON.stringify([v.at, v.layer, v.caseId]);
const cell = (v: string) =>
  v.replace(/[\\|\[\]]/g, "\\$&").replace(/[\r\n]/g, " ");

export function parseMatrix(text: string): Matrix {
  const rows = new Map<string, string>();
  for (const line of text.split(/\r?\n/)) {
    const match = line.match(/^\|\s*(AT-\d{2})\s*\|\s*([^|]+?)\s*\|/);
    if (!match) continue;
    if (rows.has(match[1])) {
      throw new Error(`Duplicate matrix row: ${match[1]}`);
    }
    const scope = match[2].trim();
    if (!/^P[01]\b/.test(scope)) {
      throw new Error(`Invalid scope for ${match[1]}`);
    }
    rows.set(match[1], scope);
  }
  if (!rows.size) throw new Error("No acceptance tests found in matrix");
  return rows;
}
function validDate(value: unknown): boolean {
  if (
    typeof value !== "string" ||
    !/^\d{4}-\d{2}-\d{2}(?:T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?(?:Z|[+-]\d{2}:\d{2}))?$/
      .test(value)
  ) return false;
  const day = value.slice(0, 10);
  const date = new Date(value);
  const dayDate = new Date(`${day}T00:00:00Z`);
  return Number.isFinite(date.valueOf()) &&
    Number.isFinite(dayDate.valueOf()) &&
    dayDate.toISOString().slice(0, 10) === day && date.valueOf() <= Date.now();
}
function safeLink(value: unknown): string | undefined {
  if (typeof value !== "string") return undefined;
  try {
    const url = new URL(value);
    return url.protocol === "https:" && !url.username && !url.password &&
        !/[\s()<>|\\]/.test(value)
      ? value
      : undefined;
  } catch {
    return undefined;
  }
}
export function evaluate(
  matrix: Matrix,
  manifest: unknown,
  gate: string,
  buildId: string,
  artifacts: Evidence[],
): { ok: boolean; report: string } {
  const problems: string[] = [];
  if (!["G4", "G5"].includes(gate)) problems.push("Unknown gate");
  if (!identifier(buildId)) problems.push("Invalid build ID");
  const entries = isObject(manifest) && Array.isArray(manifest.cases)
    ? manifest.cases
    : [];
  if (!entries.length) problems.push("Manifest has no required cases");
  const required: Required[] = [];
  const seen = new Set<string>();
  for (const item of entries) {
    if (
      !isObject(item) || !atId(item.at) || !matrix.has(item.at) ||
      !identifier(item.layer) || !identifier(item.caseId) ||
      item.environment !== "staging" ||
      (item.providerMode !== "any" && item.providerMode !== "real") ||
      !Array.isArray(item.gates) || !item.gates.length ||
      item.gates.some((g: unknown) => g !== "G4" && g !== "G5") ||
      new Set(item.gates).size !== item.gates.length
    ) {
      problems.push("Invalid manifest case");
      continue;
    }
    const entry = item as Required;
    const id = key(entry);
    if (seen.has(id)) {
      problems.push(
        `Duplicate manifest case ${entry.at}/${entry.layer}/${entry.caseId}`,
      );
    }
    seen.add(id);
    required.push(entry);
  }
  for (const [at, scope] of matrix) {
    if (!/\bP0\b/i.test(scope)) continue;
    for (const requiredGate of ["G4", "G5"]) {
      if (
        !required.some((entry) =>
          entry.at === at && entry.gates.includes(requiredGate)
        )
      ) problems.push(`Manifest missing ${at} for ${requiredGate}`);
    }
  }
  const records = new Map<
    string,
    {
      result: Result;
      source: string;
      url?: string;
      build: string;
      environment: string;
      date: string;
    }[]
  >();
  for (const artifact of artifacts) {
    const data = artifact.data;
    if (
      !isObject(data) || !identifier(data.buildId) ||
      !validDate(data.runDate) || data.environment !== "staging" ||
      !Array.isArray(data.results) || !data.results.length ||
      (data.artifactUrl !== undefined && !safeLink(data.artifactUrl))
    ) {
      problems.push(`Invalid artifact ${artifact.name}`);
      continue;
    }
    for (const item of data.results) {
      if (
        !isObject(item) || !atId(item.at) || !matrix.has(item.at) ||
        !identifier(item.layer) || !identifier(item.caseId) ||
        typeof item.status !== "string" ||
        !["passed", "failed", "skipped"].includes(item.status) ||
        typeof item.providerMode !== "string" ||
        !["mock", "real", "none"].includes(item.providerMode)
      ) {
        problems.push(`Invalid result in ${artifact.name}`);
        continue;
      }
      const result = item as Result;
      const id = key(result);
      if (!seen.has(id)) {
        problems.push(
          `Unrecognized result in ${artifact.name}: ${result.at}/${result.layer}/${result.caseId}`,
        );
        continue;
      }
      const values = records.get(id) ?? [];
      if (values.length) {
        problems.push(
          `Duplicate artifact result ${result.at}/${result.layer}/${result.caseId}`,
        );
      }
      values.push({
        result,
        source: artifact.name,
        url: safeLink(data.artifactUrl),
        build: data.buildId as string,
        environment: data.environment as string,
        date: data.runDate as string,
      });
      records.set(id, values);
    }
  }
  const lines = [
    `# ${cell(gate)} acceptance evidence`,
    "",
    `Candidate build: ${cell(buildId)}`,
    "",
    "| AT | Layer | Case | Required provider | Result | Evidence |",
    "|---|---|---|---|---|---|",
  ];
  for (const entry of required.filter((item) => item.gates.includes(gate))) {
    const found = records.get(key(entry)) ?? [];
    let verdict = "passed";
    if (!found.length) verdict = "missing";
    else if (found.length !== 1) verdict = "duplicate results";
    else if (found[0].build !== buildId) verdict = "wrong build";
    else if (found[0].environment !== entry.environment) {
      verdict = "wrong environment";
    } else if (found[0].result.status !== "passed") {
      verdict = found[0].result.status;
    } else if (
      entry.providerMode === "real" && found[0].result.providerMode !== "real"
    ) verdict = "real provider required";
    if (
      verdict === "passed" && entry.providerMode === "real" && !found[0].url
    ) verdict = "evidence link required";
    if (verdict !== "passed") {
      problems.push(`${entry.at}/${entry.layer}/${entry.caseId}: ${verdict}`);
    }
    const links = found.map((item) =>
      item.url
        ? `[${cell(item.source)}](${item.url}) (${item.date})`
        : `[${cell(item.source)}](${
          encodeURI(item.source).replaceAll("(", "%28").replaceAll(")", "%29")
        }) (${item.date}; local file)`
    ).join(", ") || "—";
    lines.push(
      `| ${entry.at} | ${cell(entry.layer)} | ${
        cell(entry.caseId)
      } | ${entry.providerMode} | ${cell(verdict)} | ${links} |`,
    );
  }
  lines.push(
    "",
    problems.length
      ? "**FAILED:** evidence is incomplete or invalid."
      : "**PASSED:** all required cases have matching evidence.",
    "",
  );
  if (problems.length) {
    lines.push(...problems.map((problem) => `- ${cell(problem)}`), "");
  }
  return { ok: problems.length === 0, report: lines.join("\n") };
}
async function walk(path: string): Promise<string[]> {
  const result: string[] = [];
  try {
    for await (const entry of Deno.readDir(path)) {
      const file = join(path, entry.name);
      if (entry.isDirectory) result.push(...await walk(file));
      else if (entry.isFile) result.push(file);
    }
  } catch (error) {
    if (!(error instanceof Deno.errors.NotFound)) throw error;
  }
  return result.sort();
}
function sourceLayer(path: string): string | undefined {
  const p = path.replaceAll("\\", "/");
  if (/^supabase\/tests\/database\/.*\.test\.sql$/.test(p)) return "pgTAP";
  if (/^supabase\/tests\/concurrency\/.*(?:[._]test)\.ts$/.test(p)) {
    return "concurrency";
  }
  if (/^supabase\/tests\/integration\/.*(?:[._]test)\.ts$/.test(p)) {
    return "Edge";
  }
  if (/^supabase\/functions\/.*\/tests\/.*(?:[._]test)\.ts$/.test(p)) {
    return "Edge";
  }
  if (/^(test|integration_test)\/.*_test\.dart$/.test(p)) {
    return p.startsWith("test/") ? "Flutter" : "Flutter integration";
  }
  if (/^admin\/src\/.*\.(?:test|spec)\.[jt]sx?$/.test(p)) return "Admin";
  if (/^admin\/e2e\/.*\.(?:test|spec)\.[jt]sx?$/.test(p)) return "Playwright";
}
async function sourceReport(matrix: Matrix): Promise<string> {
  const inventory = new Map<string, { layer: string; path: string }[]>();
  for (
    const root of [
      "supabase/tests/database",
      "supabase/tests/concurrency",
      "supabase/tests/integration",
      "supabase/functions",
      "test",
      "integration_test",
      "admin/src",
      "admin/e2e",
    ]
  ) {
    for (const path of await walk(root)) {
      const layer = sourceLayer(path);
      if (!layer) continue;
      const text = await Deno.readTextFile(path);
      for (const at of new Set(text.match(/\bAT-\d{2}\b/g) ?? [])) {
        if (!matrix.has(at)) continue;
        const rows = inventory.get(at) ?? [];
        rows.push({ layer, path: path.replaceAll("\\", "/") });
        inventory.set(at, rows);
      }
    }
  }
  const lines = [
    "# Acceptance-test source inventory",
    "",
    "Source tags identify intended coverage only; they are not release evidence.",
    "",
    "| AT | Scope | Test layers and sources | Status |",
    "|---|---|---|---|",
  ];
  for (const [at, scope] of matrix) {
    const rows = inventory.get(at) ?? [];
    const sources = rows.map((r) =>
      `${cell(r.layer)}: \`${cell(r.path)}\``
    ).join("<br>") || "—";
    lines.push(
      `| ${at} | ${cell(scope)} | ${sources} | ${
        rows.length
          ? "tagged"
          : /\bP0\b/i.test(scope)
          ? "P0 missing"
          : "missing"
      } |`,
    );
  }
  return lines.join("\n") + "\n";
}
async function main(args: string[]) {
  const matrix = parseMatrix(
    await Deno.readTextFile("docs/implementation/traceability-matrix.md"),
  );
  const expected = Array.from(
    { length: 63 },
    (_, index) => `AT-${String(index + 1).padStart(2, "0")}`,
  );
  if (
    matrix.size !== expected.length || expected.some((at) => !matrix.has(at))
  ) {
    throw new Error("Traceability matrix must contain AT-01 through AT-63");
  }
  if (!args.length) {
    await Deno.writeTextFile(
      "docs/implementation/at-coverage.md",
      await sourceReport(matrix),
    );
    console.log("Wrote docs/implementation/at-coverage.md");
    return;
  }
  const options = new Map<string, string>();
  for (let i = 0; i < args.length; i += 2) {
    if (
      !["--enforce", "--build-id", "--artifacts", "--output"].includes(
        args[i],
      ) || !args[i + 1] || options.has(args[i])
    ) throw new Error("Invalid or duplicate arguments");
    options.set(args[i], args[i + 1]);
  }
  const gate = options.get("--enforce"),
    build = options.get("--build-id"),
    dir = options.get("--artifacts");
  if (!gate || !build || !dir) {
    throw new Error(
      "Usage: --enforce G4|G5 --build-id ID --artifacts DIRECTORY [--output relative/report.md]",
    );
  }
  const output = options.get("--output");
  if (
    output &&
    (output.startsWith("/") || output.split("/").includes("..") ||
      relative(Deno.cwd(), join(Deno.cwd(), output)).startsWith("..") ||
      !/^[A-Za-z0-9_./-]+\.md$/.test(output))
  ) {
    throw new Error(
      "Output must be a relative Markdown path inside the repository",
    );
  }
  const manifest = JSON.parse(
    await Deno.readTextFile("tool/ci/at-required-cases.json"),
  );
  const artifacts: Evidence[] = [];
  for (const entry of await Array.fromAsync(Deno.readDir(dir))) {
    if (!entry.isFile || !entry.name.endsWith(".json")) continue;
    try {
      artifacts.push({
        name: relative(
          output ? dirname(output) : Deno.cwd(),
          join(dir, entry.name),
        ).replaceAll("\\", "/"),
        data: JSON.parse(await Deno.readTextFile(join(dir, entry.name))),
      });
    } catch {
      artifacts.push({
        name: relative(
          output ? dirname(output) : Deno.cwd(),
          join(dir, entry.name),
        ).replaceAll("\\", "/"),
        data: null,
      });
    }
  }
  artifacts.sort((a, b) => a.name.localeCompare(b.name));
  const result = evaluate(matrix, manifest, gate, build, artifacts);
  if (output) await Deno.writeTextFile(output, result.report);
  else console.log(result.report);
  if (!result.ok) Deno.exitCode = 1;
}
if (import.meta.main) {
  try {
    await main(Deno.args);
  } catch (error) {
    console.error(
      `AT coverage: ${
        error instanceof Error ? error.message : "unknown error"
      }`,
    );
    Deno.exitCode = 1;
  }
}
