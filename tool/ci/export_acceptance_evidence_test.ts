import { strictEqual as equal, ok } from "node:assert";
import { readFileSync } from "node:fs";
import { evaluate, parseMatrix } from "./at_coverage.ts";
import {
  buildStagingAcceptanceArtifact,
  parseFlutterMachineJsonl,
  parsePlaywrightJson,
  type RequiredCase,
} from "./export_acceptance_evidence.ts";

const matrix = parseMatrix(
  readFileSync("docs/implementation/traceability-matrix.md", "utf8"),
);
const manifest = JSON.parse(
  readFileSync("tool/ci/at-required-cases.json", "utf8"),
) as { cases: RequiredCase[] };
const buildId = "a".repeat(40);
const runDate = "2026-01-15T10:00:00Z";
const artifactUrl = "https://ci.example/actions/runs/42";

Deno.test("complete staging inputs satisfy G4 and G5 via at_coverage evaluate()", () => {
  const flutterByAt = new Map<string, "passed">();
  const playwrightByAt = new Map<string, "passed">();
  const concurrencyResults = [];
  const edgeResults = [];
  const deviceResults = [];

  for (const c of manifest.cases) {
    if (c.layer === "flutter-integration" && c.providerMode !== "real") {
      flutterByAt.set(c.at, "passed");
    } else if (c.layer === "flutter-integration" && c.providerMode === "real") {
      deviceResults.push({
        at: c.at,
        caseId: c.caseId,
        status: "passed" as const,
        providerMode: "real" as const,
      });
    } else if (c.layer === "admin-e2e") {
      playwrightByAt.set(c.at, "passed");
    } else if (c.layer === "concurrency") {
      concurrencyResults.push({
        at: c.at,
        caseId: c.caseId,
        status: "passed" as const,
      });
    } else if (c.layer === "edge-integration") {
      edgeResults.push({
        at: c.at,
        caseId: c.caseId,
        status: "passed" as const,
        providerMode: c.providerMode === "real" ? "real" as const : "none" as const,
      });
    } else if (c.layer === "android-device") {
      deviceResults.push({
        at: c.at,
        caseId: c.caseId,
        status: "passed" as const,
        providerMode: "real" as const,
      });
    }
  }

  const artifact = buildStagingAcceptanceArtifact({
    buildId,
    runDate,
    artifactUrl,
    manifestCases: manifest.cases,
    flutterByAt,
    playwrightByAt,
    concurrencyResults,
    edgeResults,
    deviceResults,
    pgtapStatus: "passed",
  });

  for (const gate of ["G4", "G5"]) {
    const verdict = evaluate(matrix, manifest, gate, buildId, [
      { name: "staging-acceptance.json", data: artifact },
    ]);
    equal(verdict.ok, true, verdict.report);
  }
});

Deno.test("missing real-provider inputs emit skipped and fail G4/G5 closed", () => {
  const flutterByAt = new Map<string, "passed">();
  for (const c of manifest.cases) {
    if (c.layer === "flutter-integration") {
      flutterByAt.set(c.at, "passed");
    }
  }
  const artifact = buildStagingAcceptanceArtifact({
    buildId,
    runDate,
    artifactUrl,
    manifestCases: manifest.cases,
    flutterByAt,
  });

  const realCases = artifact.results.filter((r) =>
    manifest.cases.some(
      (m) =>
        m.at === r.at &&
        m.layer === r.layer &&
        m.caseId === r.caseId &&
        m.providerMode === "real",
    )
  );
  ok(realCases.length >= 5);
  ok(realCases.every((r) => r.status === "skipped" && r.providerMode === "none"));

  const verdict = evaluate(matrix, manifest, "G4", buildId, [
    { name: "staging-acceptance.json", data: artifact },
  ]);
  equal(verdict.ok, false);
  ok(verdict.report.includes("skipped"));
});

Deno.test("parsers preserve failed results honestly", () => {
  const flutter = parseFlutterMachineJsonl([
    JSON.stringify({ type: "testStart", test: { id: 1, name: "AT-01 guest flow" } }),
    JSON.stringify({ type: "testDone", testID: 1, result: "failure", skipped: false }),
    JSON.stringify({ type: "testStart", test: { id: 2, name: "AT-01 second part" } }),
    JSON.stringify({ type: "testDone", testID: 2, result: "success", skipped: false }),
  ].join("\n"));
  equal(flutter.get("AT-01"), "failed");

  const pw = parsePlaywrightJson(JSON.stringify({
    specs: [
      { title: "AT-42 admin audit", tests: [{ status: "expected" }] },
      { title: "AT-43 moderation queue", tests: [{ status: "unexpected" }] },
    ],
  }));
  equal(pw.get("AT-42"), "passed");
  equal(pw.get("AT-43"), "failed");
});
