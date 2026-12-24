import { getAdminSupabaseClient } from "../../lib/supabase";

export type BundleCode = "FREE" | "PRO";
export type BundleStatus = "DRAFT" | "APPROVED" | "RETIRED";
export type InsightsLevel = "BASIC" | "EXTENDED_90D";

export interface BenefitLimits {
  portfolio_published_max: number;
  branches_max: number;
  managers_max: number;
  castings_published_per_month: number;
  insights_level: InsightsLevel;
}

export interface AdminPricingPlanRow {
  id: string;
  code: string;
  audience: string;
  status: string;
  bundle_id: string | null;
  bundle_version: number | null;
  bundle_status: BundleStatus | null;
  billing_enabled: boolean;
}

export interface AdminBenefitBundleRow {
  id: string;
  code: BundleCode;
  version: number;
  revision: number;
  status: BundleStatus;
  limits: BenefitLimits;
  approved_by: string | null;
  approved_at: string | null;
  approval_ref: string | null;
}

export interface BundleImpactPreview {
  bundle_id: string;
  bundle_version: number;
  limits: BenefitLimits;
  brands_above_any_limit: number;
  over_limit_counts: Record<string, number>;
}

export async function loadPricingPlans(): Promise<AdminPricingPlanRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_pricing_plans")
    .select(
      "id,code,audience,status,bundle_id,bundle_version,bundle_status,billing_enabled",
    )
    .order("code");
  if (error) throw error;
  return (data ?? []) as AdminPricingPlanRow[];
}

export async function loadBenefitBundles(): Promise<AdminBenefitBundleRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_benefit_bundles")
    .select(
      "id,code,version,revision,status,limits,approved_by,approved_at,approval_ref",
    )
    .order("code")
    .order("version", { ascending: false });
  if (error) throw error;
  return (data ?? []) as AdminBenefitBundleRow[];
}

export async function loadBenefitBundleImpact(
  bundleId: string,
): Promise<BundleImpactPreview> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client.rpc("admin_benefit_bundle_impact", {
    p_bundle: bundleId,
  });
  if (error) throw error;
  if (!data) throw new Error("IMPACT_UNAVAILABLE");
  return data as BundleImpactPreview;
}
