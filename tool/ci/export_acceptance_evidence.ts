export type RequiredCase = {
  at: string;
  layer: string;
  caseId: string;
  environment: string;
  providerMode: "any" | "real";
  gates: string[];
};

export type CaseStatus = "passed" | "failed" | "skipped";
export type ResultProviderMode = "mock" | "real" | "none";

export type EvidenceResult = {
  at: string;
  layer: string;
  caseId: string;
  status: CaseStatus;
  providerMode: ResultProviderMode;
};

export type StagingAcceptanceArtifact = {
  buildId: string;
  runDate: string;
  environment: "staging";
  artifactUrl?: string;
  results: EvidenceResult[];
};

export type ExplicitCaseResult = {
  at: string;
  caseId?: string;
  status: CaseStatus;
  providerMode?: ResultProviderMode;
};

export type ExportInputs = {
  buildId: string;
  runDate: string;
  artifactUrl?: string;
  manifestCases: RequiredCase[];
  flutterByAt?: Map<string, CaseStatus>;
  playwrightByAt?: Map<string, CaseStatus>;
  concurrencyResults?: ExplicitCaseResult[];
  edgeResults?: ExplicitCaseResult[];
  deviceResults?: ExplicitCaseResult[];
  pgtapStatus?: CaseStatus;
};

function mergeStatus(current: CaseStatus | undefined, next: CaseStatus): CaseStatus {
  if (current === "failed" || next === "failed") return "failed";
  if (current === "passed" || next === "passed") return "passed";
  return "skipped";
}

function findExplicit(
  list: ExplicitCaseResult[] | undefined,
  entry: RequiredCase,
): ExplicitCaseResult | undefined {
  if (!list) return undefined;
  return (
    list.find((r) => r.at === entry.at && r.caseId === entry.caseId) ??
    list.find((r) => r.at === entry.at && !r.caseId)
  );
}

/**
 * Parses Flutter `--machine` JSONL events into an AT-ID -> worst status map.
 * Never fabricates passed results when tests are missing or skipped.
 */
export function parseFlutterMachineJsonl(jsonl: string): Map<string, CaseStatus> {
  const testNames = new Map<number, string>();
  const byAt = new Map<string, CaseStatus>();
  for (const rawLine of jsonl.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line.startsWith("{")) continue;
    let event: Record<string, unknown>;
    try {
      event = JSON.parse(line) as Record<string, unknown>;
    } catch {
      continue;
    }
    if (event.type === "testStart" && typeof event.test === "object" && event.test) {
      const test = event.test as Record<string, unknown>;
      if (typeof test.id === "number" && typeof test.name === "string") {
        testNames.set(test.id, test.name);
      }
      continue;
    }
    if (event.type === "testDone" && typeof event.testID === "number") {
      const name = testNames.get(event.testID) ?? "";
      const ats = name.match(/\bAT-\d{2}\b/g);
      if (!ats) continue;
      const status: CaseStatus = event.skipped === true
        ? "skipped"
        : event.result === "success"
        ? "passed"
        : "failed";
      for (const at of new Set(ats)) {
        byAt.set(at, mergeStatus(byAt.get(at), status));
      }
    }
  }
  return byAt;
}

type PlaywrightSuite = {
  specs?: { title?: string; tests?: { status?: string }[] }[];
  suites?: PlaywrightSuite[];
};

/**
 * Parses Playwright JSON reporter output into an AT-ID -> worst status map.
 */
export function parsePlaywrightJson(jsonText: string): Map<string, CaseStatus> {
  const byAt = new Map<string, CaseStatus>();
  const root = JSON.parse(jsonText) as PlaywrightSuite;
  const visit = (suite: PlaywrightSuite) => {
    for (const spec of suite.specs ?? []) {
      const title = spec.title ?? "";
      const ats = title.match(/\bAT-\d{2}\b/g);
      if (!ats) continue;
      let status: CaseStatus = "skipped";
      for (const t of spec.tests ?? []) {
        const raw = t.status;
        const mapped: CaseStatus = raw === "expected" || raw === "passed"
          ? "passed"
          : raw === "skipped"
          ? "skipped"
          : "failed";
        status = mergeStatus(status, mapped);
      }
      for (const at of new Set(ats)) {
        byAt.set(at, mergeStatus(byAt.get(at), status));
      }
    }
    for (const child of suite.suites ?? []) visit(child);
  };
  visit(root);
  return byAt;
}

/**
 * Builds an honest staging acceptance artifact matching `at_coverage.ts`.
 * Real-provider cases default to `skipped` / `none` unless explicitly supplied
 * with `providerMode: "real"` and `status: "passed"`.
 */
export function buildStagingAcceptanceArtifact(
  inputs: ExportInputs,
): StagingAcceptanceArtifact {
  const results: EvidenceResult[] = inputs.manifestCases.map((entry) => {
    let status: CaseStatus = "skipped";
    let providerMode: ResultProviderMode = "none";

    if (entry.layer === "flutter-integration") {
      const explicit = findExplicit(inputs.deviceResults, entry);
      if (explicit) {
        status = explicit.status;
        providerMode = explicit.providerMode ?? "none";
      } else {
        const mapped = inputs.flutterByAt?.get(entry.at);
        if (mapped) {
          status = mapped;
          providerMode = entry.providerMode === "real" ? "none" : "mock";
        }
      }
    } else if (entry.layer === "admin-e2e") {
      const mapped = inputs.playwrightByAt?.get(entry.at);
      if (mapped) {
        status = mapped;
        providerMode = entry.providerMode === "real" ? "none" : "mock";
      }
    } else if (entry.layer === "concurrency") {
      const explicit = findExplicit(inputs.concurrencyResults, entry);
      if (explicit) {
        status = explicit.status;
        providerMode = explicit.providerMode ?? "none";
      }
    } else if (entry.layer === "pgtap") {
      if (inputs.pgtapStatus) {
        status = inputs.pgtapStatus;
        providerMode = "none";
      }
    } else if (entry.layer === "edge-integration") {
      const explicit = findExplicit(inputs.edgeResults, entry);
      if (explicit) {
        status = explicit.status;
        providerMode = explicit.providerMode ?? "none";
      }
    } else if (entry.layer === "android-device") {
      const explicit = findExplicit(inputs.deviceResults, entry);
      if (explicit) {
        status = explicit.status;
        providerMode = explicit.providerMode ?? "none";
      }
    }

    // Fail closed: never claim real-provider pass without explicit real evidence.
    if (entry.providerMode === "real" && providerMode !== "real") {
      status = status === "failed" ? "failed" : "skipped";
      providerMode = "none";
    }

    return {
      at: entry.at,
      layer: entry.layer,
      caseId: entry.caseId,
      status,
      providerMode,
    };
  });

  const artifact: StagingAcceptanceArtifact = {
    buildId: inputs.buildId,
    runDate: inputs.runDate,
    environment: "staging",
    results,
  };
  if (inputs.artifactUrl) {
    artifact.artifactUrl = inputs.artifactUrl;
  }
  return artifact;
}

async function readOptionalJsonArray(
  path: string | undefined,
): Promise<ExplicitCaseResult[] | undefined> {
  if (!path) return undefined;
  const text = await Deno.readTextFile(path);
  return JSON.parse(text) as ExplicitCaseResult[];
}

async function main(args: string[]) {
  const opts = new Map<string, string>();
  for (let i = 0; i < args.length; i += 2) {
    const flag = args[i];
    const value = args[i + 1];
    if (!flag?.startsWith("--") || !value || opts.has(flag)) {
      throw new Error(`Invalid or duplicate argument: ${flag ?? ""}`);
    }
    opts.set(flag, value);
  }
  const buildId = opts.get("--build-id");
  const output = opts.get("--output");
  if (!buildId || !output) {
    throw new Error(
      "Usage: --build-id <sha> --output <path> [--run-date <iso>] [--artifact-url <https>] [--flutter-jsonl <path>] [--playwright-json <path>] [--concurrency-json <path>] [--edge-json <path>] [--device-json <path>] [--pgtap-status passed|failed|skipped]",
    );
  }
  const manifest = JSON.parse(
    await Deno.readTextFile(
      opts.get("--manifest") ?? "tool/ci/at-required-cases.json",
    ),
  ) as { cases: RequiredCase[] };

  const flutterPath = opts.get("--flutter-jsonl");
  const playwrightPath = opts.get("--playwright-json");
  const pgtapRaw = opts.get("--pgtap-status");
  const pgtapStatus = pgtapRaw === "passed" || pgtapRaw === "failed" ||
      pgtapRaw === "skipped"
    ? pgtapRaw
    : undefined;

  const artifact = buildStagingAcceptanceArtifact({
    buildId,
    runDate: opts.get("--run-date") ?? new Date().toISOString(),
    artifactUrl: opts.get("--artifact-url"),
    manifestCases: manifest.cases,
    flutterByAt: flutterPath
      ? parseFlutterMachineJsonl(await Deno.readTextFile(flutterPath))
      : undefined,
    playwrightByAt: playwrightPath
      ? parsePlaywrightJson(await Deno.readTextFile(playwrightPath))
      : undefined,
    concurrencyResults: await readOptionalJsonArray(opts.get("--concurrency-json")),
    edgeResults: await readOptionalJsonArray(opts.get("--edge-json")),
    deviceResults: await readOptionalJsonArray(opts.get("--device-json")),
    pgtapStatus,
  });

  const lastSlash = Math.max(output.lastIndexOf("/"), output.lastIndexOf("\\"));
  if (lastSlash > 0) {
    await Deno.mkdir(output.slice(0, lastSlash), { recursive: true });
  }
  await Deno.writeTextFile(output, JSON.stringify(artifact, null, 2) + "\n");
  console.log(
    `Wrote ${artifact.results.length} staging acceptance results to ${output}`,
  );
}

if (import.meta.main) {
  await main(Deno.args);
}
