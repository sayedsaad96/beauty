import { getAdminSupabaseClient } from "../../lib/supabase";

export interface BrandTrustRow {
  brand_id: string;
  brand_status: string;
  trust_status: string;
  version: number;
}

export interface BrandTrustCheck {
  id: string;
  brand_id: string;
  check_type: string;
  result: "PASS" | "FAIL" | "PENDING";
  evidence: Record<string, unknown>;
  checked_at: string;
}

export async function loadBrandTrustQueue(): Promise<BrandTrustRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_brand_trust_status")
    .select("brand_id,brand_status,trust_status,version")
    .order("brand_id");
  if (error) throw error;
  return (data ?? []) as BrandTrustRow[];
}

export async function loadBrandTrustChecks(
  brandId: string,
): Promise<BrandTrustCheck[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("brand_trust_checks")
    .select("id,brand_id,check_type,result,evidence,checked_at")
    .eq("brand_id", brandId)
    .order("check_type");
  if (error) throw error;
  return (data ?? []) as BrandTrustCheck[];
}
