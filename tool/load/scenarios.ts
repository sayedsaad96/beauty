// M10-04 k6-style Deno load scenarios targeting NFR-05 (< 1000ms p95).
// Scenarios: search_catalog, booking.preview, booking.request, booking.confirm, directory.search.
// Usage: deno run --allow-env --allow-net tool/load/scenarios.ts [--dry-run]
import { parseLoadArgs, summarizeLatency } from "./common.ts";

interface ScenarioSpec {
  name: string;
  endpoint: string;
  method: "POST";
  budgetP95Ms: number;
}

const SCENARIOS: ScenarioSpec[] = [
  {
    name: "search_catalog",
    endpoint: "/rest/v1/rpc/search_catalog",
    method: "POST",
    budgetP95Ms: 1000,
  },
  {
    name: "booking.preview",
    endpoint: "/functions/v1/booking-command",
    method: "POST",
    budgetP95Ms: 1000,
  },
  {
    name: "booking.request",
    endpoint: "/functions/v1/booking-command",
    method: "POST",
    budgetP95Ms: 1000,
  },
  {
    name: "booking.confirm",
    endpoint: "/functions/v1/booking-command",
    method: "POST",
    budgetP95Ms: 1000,
  },
  {
    name: "directory.search",
    endpoint: "/functions/v1/collab-command",
    method: "POST",
    budgetP95Ms: 1000,
  },
];

async function runScenario(
  baseUrl: string,
  publishableKey: string,
  spec: ScenarioSpec,
  iterations: number,
  concurrency: number,
) {
  const samples: number[] = [];
  let completed = 0;
  async function worker() {
    while (completed < iterations) {
      completed++;
      const start = performance.now();
      const res = await fetch(`${baseUrl}${spec.endpoint}`, {
        method: spec.method,
        headers: {
          "content-type": "application/json",
          apikey: publishableKey,
        },
        body: JSON.stringify({ command: spec.name, dry_run: true }),
      });
      await res.body?.cancel();
      samples.push(performance.now() - start);
    }
  }
  await Promise.all(
    Array.from({ length: Math.min(concurrency, iterations) }, () => worker()),
  );
  return summarizeLatency(spec.name, samples);
}

if (import.meta.main) {
  const cfg = parseLoadArgs(Deno.args);
  if (cfg.dryRun) {
    // Validate harness and percentile calculator deterministically with zero network traffic.
    const report = SCENARIOS.map((spec) => ({
      ...summarizeLatency(spec.name, [42, 48, 55, 61, 88, 120]),
      endpoint: spec.endpoint,
      budgetP95Ms: spec.budgetP95Ms,
    }));
    console.log(JSON.stringify({ dryRun: true, results: report }, null, 2));
    if (report.some((r) => !r.meetsNfr05)) Deno.exitCode = 1;
  } else {
    const results = [];
    for (const spec of SCENARIOS) {
      results.push(
        await runScenario(
          cfg.supabaseUrl,
          cfg.publishableKey,
          spec,
          cfg.iterations,
          cfg.concurrency,
        ),
      );
    }
    console.log(JSON.stringify({ dryRun: false, results }, null, 2));
    if (results.some((r) => !r.meetsNfr05)) Deno.exitCode = 1;
  }
}
