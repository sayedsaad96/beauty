// M10-04 synthetic volume seed planner (never uses real PII or production targets).
// Default targets: 300 brands, 2,000 services, 50,000 bookings, 500 models.
import { assertNonProductionUrl } from "./common.ts";

export interface VolumeProfile {
  brands: number;
  services: number;
  bookings: number;
  models: number;
}

export const DEFAULT_VOLUME: VolumeProfile = {
  brands: 300,
  services: 2000,
  bookings: 50000,
  models: 500,
};

function deterministicId(prefix: string, index: number): string {
  const hex = index.toString(16).padStart(12, "0");
  return `${prefix}-0000-4000-8000-${hex}`;
}

export function buildSeedManifest(profile: VolumeProfile = DEFAULT_VOLUME) {
  return {
    synthetic: true,
    is_test: true,
    counts: profile,
    sampleIds: {
      firstBrand: deterministicId("10000000", 1),
      lastBrand: deterministicId("10000000", profile.brands),
      firstService: deterministicId("20000000", 1),
      firstBooking: deterministicId("30000000", 1),
      firstModel: deterministicId("40000000", 1),
    },
  };
}

if (import.meta.main) {
  const dryRun = Deno.args.includes("--dry-run");
  if (!dryRun) {
    const url = Deno.env.get("STAGING_SUPABASE_URL");
    if (!url) {
      throw new Error("STAGING_SUPABASE_URL is required without --dry-run");
    }
    assertNonProductionUrl(url);
    throw new Error(
      "Live synthetic SQL seeding executes via staging DB pipeline (tool/ci/backend) to keep credentials out of client runners.",
    );
  }
  console.log(JSON.stringify(buildSeedManifest(), null, 2));
}
