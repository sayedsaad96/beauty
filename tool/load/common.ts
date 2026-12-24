// Shared safety checks and percentile helpers for M10-04 synthetic load tools.

export interface TargetConfig {
  supabaseUrl: string;
  publishableKey: string;
  dryRun: boolean;
  concurrency: number;
  iterations: number;
}

export function assertNonProductionUrl(rawUrl: string): URL {
  const url = new URL(rawUrl);
  const host = url.hostname.toLowerCase();
  if (host.includes("prod") || Deno.env.get("PROD_PROJECT_REF") === host.split(".")[0]) {
    throw new Error(`Refusing to run synthetic load against production-like host: ${host}`);
  }
  return url;
}

export function percentile(samples: number[], p: number): number {
  if (samples.length === 0) return 0;
  const sorted = [...samples].sort((a, b) => a - b);
  const idx = Math.min(
    sorted.length - 1,
    Math.max(0, Math.ceil((p / 100) * sorted.length) - 1),
  );
  return Number(sorted[idx].toFixed(2));
}

export function summarizeLatency(name: string, samples: number[]) {
  return {
    scenario: name,
    count: samples.length,
    p50Ms: percentile(samples, 50),
    p95Ms: percentile(samples, 95),
    p99Ms: percentile(samples, 99),
    meetsNfr05: percentile(samples, 95) < 1000,
  };
}

export function parseLoadArgs(args: string[]): TargetConfig {
  const dryRun = args.includes("--dry-run");
  const supabaseUrl = Deno.env.get("STAGING_SUPABASE_URL") ??
    "https://staging-placeholder.supabase.co";
  const publishableKey = Deno.env.get("STAGING_SUPABASE_PUBLISHABLE_KEY") ??
    "sb_publishable_dryrun_placeholder";
  if (!dryRun) {
    assertNonProductionUrl(supabaseUrl);
  }
  return {
    supabaseUrl,
    publishableKey,
    dryRun,
    concurrency: Number(Deno.env.get("LOAD_CONCURRENCY") ?? "10"),
    iterations: Number(Deno.env.get("LOAD_ITERATIONS") ?? "50"),
  };
}
