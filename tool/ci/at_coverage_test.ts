import { ok, strictEqual as assertEquals } from "node:assert";
const assertStringIncludes = (text: string, part: string) =>
  ok(text.includes(part));
import { evaluate, parseMatrix } from "./at_coverage.ts";

const matrix = parseMatrix(`| AT | Scope | FR | Tasks |
|---|---|---|---|
| AT-01 | P0+P1 | FR-A | M1 |
| AT-02 | P1 | FR-B | P1 |
`);
const cases = [{
  at: "AT-01",
  layer: "edge",
  caseId: "case-a",
  environment: "staging",
  providerMode: "real",
  gates: ["G4", "G5"],
}];
const valid = {
  buildId: "build-1",
  runDate: "2026-01-01",
  environment: "staging",
  artifactUrl: "https://ci.example/run/1",
  results: [{
    at: "AT-01",
    layer: "edge",
    caseId: "case-a",
    status: "passed",
    providerMode: "real",
  }],
};
const fixtureTail = Array.from(
  { length: 61 },
  (_, index) =>
    `| AT-${String(index + 3).padStart(2, "0")} | P1 | FR-B | P1 |\n`,
).join("");

Deno.test("matrix retains exact scope and detects P0+P1", () => {
  assertEquals(matrix.get("AT-01"), "P0+P1");
  assertEquals(matrix.get("AT-02"), "P1");
});
Deno.test("release accepts matching real evidence with a link", () => {
  const result = evaluate(matrix, { cases }, "G4", "build-1", [{
    name: "run.json",
    data: valid,
  }]);
  assertEquals(result.ok, true);
  assertStringIncludes(result.report, "https://ci.example/run/1");
});
Deno.test("release rejects missing, failed, skipped, mock, stale build and staging mismatch", () => {
  const variants = [
    [],
    [{ ...valid, results: [{ ...valid.results[0], status: "failed" }] }],
    [{ ...valid, results: [{ ...valid.results[0], status: "skipped" }] }],
    [{ ...valid, results: [{ ...valid.results[0], providerMode: "mock" }] }],
    [{ ...valid, buildId: "other" }],
    [{ ...valid, environment: "dev" }],
    [{ ...valid, runDate: "2026-02-30" }],
  ];
  for (const artifacts of variants) {
    const result = evaluate(
      matrix,
      { cases },
      "G4",
      "build-1",
      artifacts.map((data) => ({ name: "run.json", data })),
    );
    assertEquals(result.ok, false);
    assertStringIncludes(result.report, "case-a");
  }
});
Deno.test("release rejects duplicate results and incomplete manifests", () => {
  assertEquals(
    evaluate(matrix, { cases }, "G4", "build-1", [{
      name: "a.json",
      data: valid,
    }, { name: "b.json", data: valid }]).ok,
    false,
  );
  assertEquals(evaluate(matrix, { cases: [] }, "G4", "build-1", []).ok, false);
  assertEquals(
    evaluate(
      matrix,
      { cases: [{ ...cases[0], gates: ["G5"] }] },
      "G4",
      "build-1",
      [],
    ).ok,
    false,
  );
});

Deno.test("real provider evidence requires an HTTPS link", () => {
  const noLink = { ...valid, artifactUrl: undefined };
  const result = evaluate(matrix, { cases }, "G4", "build-1", [{
    name: "a.json",
    data: noLink,
  }]);
  assertEquals(result.ok, false);
  assertStringIncludes(result.report, "evidence link required");
});

Deno.test("array-valued provider modes cannot weaken a required mode or pass schema validation", () => {
  const wrongManifest = { cases: [{ ...cases[0], providerMode: ["real"] }] };
  const wrongArtifact = {
    ...valid,
    results: [{ ...valid.results[0], providerMode: ["none"] }],
  };
  assertEquals(
    evaluate(matrix, wrongManifest, "G4", "build-1", [{
      name: "a.json",
      data: valid,
    }]).ok,
    false,
  );
  assertEquals(
    evaluate(
      matrix,
      { cases: [{ ...cases[0], providerMode: "any" }] },
      "G4",
      "build-1",
      [{
        name: "a.json",
        data: wrongArtifact,
      }],
    ).ok,
    false,
  );
});
Deno.test("invalid dates, unknown gate, malformed results, and duplicate evidence fail closed", () => {
  for (
    const bad of [{ ...valid, runDate: "2026-99-99" }, {
      ...valid,
      results: [{ ...valid.results[0], status: "unknown" }],
    }, { ...valid, artifactUrl: "http://unsafe.example" }]
  ) {
    assertEquals(
      evaluate(matrix, { cases }, "G4", "build-1", [{
        name: "a.json",
        data: bad,
      }]).ok,
      false,
    );
  }
  assertEquals(
    evaluate(matrix, { cases }, "G6", "build-1", [{
      name: "a.json",
      data: valid,
    }]).ok,
    false,
  );
  assertEquals(
    evaluate(matrix, { cases }, "G4", "build-1", [{
      name: "a.json",
      data: { ...valid, results: [valid.results[0], valid.results[0]] },
    }]).ok,
    false,
  );
});
Deno.test("CLI source inventory lists actual tests and excludes implementation files", async () => {
  const temp = await Deno.makeTempDir();
  try {
    await Deno.mkdir(`${temp}/docs/implementation`, { recursive: true });
    await Deno.mkdir(`${temp}/test`, { recursive: true });
    await Deno.writeTextFile(
      `${temp}/docs/implementation/traceability-matrix.md`,
      "| AT-01 | P0 | FR-A | M1 |\n| AT-02 | P1 | FR-B | P1 |\n" + fixtureTail,
    );
    await Deno.writeTextFile(
      `${temp}/test/actual_test.dart`,
      "test('AT-01 works', () {});\n",
    );
    await Deno.writeTextFile(`${temp}/test/not_a_test.dart.txt`, "AT-02\n");
    const runner = new URL("./at_coverage.ts", import.meta.url).pathname
      .replace(/^\/(?:([A-Za-z]:))/, "$1");
    const result = await new Deno.Command(Deno.execPath(), {
      args: ["run", "--allow-read", "--allow-write", runner],
      cwd: temp,
      stdout: "piped",
      stderr: "piped",
    }).output();
    assertEquals(result.code, 0);
    const report = await Deno.readTextFile(
      `${temp}/docs/implementation/at-coverage.md`,
    );
    assertStringIncludes(report, "test/actual_test.dart");
    assertStringIncludes(report, "| AT-02 | P1 | — | missing |");
  } finally {
    await Deno.remove(temp, { recursive: true });
  }
});

Deno.test("CLI release enforcement accepts complete evidence and rejects missing files", async () => {
  const temp = await Deno.makeTempDir();
  try {
    await Deno.mkdir(`${temp}/docs/implementation`, { recursive: true });
    await Deno.mkdir(`${temp}/tool/ci`, { recursive: true });
    await Deno.mkdir(`${temp}/evidence`, { recursive: true });
    await Deno.writeTextFile(
      `${temp}/docs/implementation/traceability-matrix.md`,
      "| AT-01 | P0+P1 | FR-A | M1 |\n| AT-02 | P1 | FR-B | P1 |\n" +
        fixtureTail,
    );
    await Deno.writeTextFile(
      `${temp}/tool/ci/at-required-cases.json`,
      JSON.stringify({ cases }),
    );
    await Deno.writeTextFile(
      `${temp}/evidence/run.json`,
      JSON.stringify(valid),
    );
    const runner = new URL("./at_coverage.ts", import.meta.url).pathname
      .replace(/^\/(?:([A-Za-z]:))/, "$1");
    const args = [
      "run",
      "--allow-read",
      "--allow-write",
      runner,
      "--enforce",
      "G4",
      "--build-id",
      "build-1",
      "--artifacts",
      "evidence",
    ];
    const pass = await new Deno.Command(Deno.execPath(), {
      args,
      cwd: temp,
      stdout: "piped",
      stderr: "piped",
    }).output();
    assertEquals(pass.code, 0);
    assertStringIncludes(new TextDecoder().decode(pass.stdout), "PASSED");
    await Deno.remove(`${temp}/evidence/run.json`);
    const fail = await new Deno.Command(Deno.execPath(), {
      args,
      cwd: temp,
      stdout: "piped",
      stderr: "piped",
    }).output();
    assertEquals(fail.code, 1);
    assertStringIncludes(new TextDecoder().decode(fail.stdout), "missing");
  } finally {
    await Deno.remove(temp, { recursive: true });
  }
});
