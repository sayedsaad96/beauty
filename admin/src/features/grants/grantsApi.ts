import { getAdminSupabaseClient } from "../../lib/supabase";

export interface PromoGrantRow {
  id: string;
  brand_id: string;
  brand_name: string | null;
  benefit_bundle_id: string;
  bundle_version: number;
  limits: Record<string, unknown>;
  starts_at: string;
  expires_at: string;
  grant_status: string;
  effective_status: string;
  source: string;
  invite_claim_id: string | null;
  version: number;
  created_at: string;
  revoked_at: string | null;
}

export interface PromoGrantDetail extends PromoGrantRow {
  history: {
    id: string;
    action_code: string;
    actor_user_id: string | null;
    reason_text: string | null;
    created_at: string;
  }[];
}

export interface ApprovedProBundle {
  id: string;
  code: string;
  version: number;
  status: string;
  limits: Record<string, unknown>;
}

export interface PromoGrantPreview {
  brand_id: string;
  benefit_bundle_id: string;
  bundle_version: number;
  limits: Record<string, unknown>;
  starts_at: string;
  expires_at: string;
  price_amount: number;
  currency: string;
  overlap: boolean;
}

export async function loadPromoGrants(): Promise<PromoGrantRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_promotion_grants")
    .select(
      "id,brand_id,brand_name,benefit_bundle_id,bundle_version,limits,starts_at,expires_at,grant_status,effective_status,source,invite_claim_id,version,created_at,revoked_at",
    )
    .order("created_at", { ascending: false });
  if (error) throw error;
  return (data ?? []) as PromoGrantRow[];
}

export async function loadApprovedProBundles(): Promise<ApprovedProBundle[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_benefit_bundles")
    .select("id,code,version,status,limits")
    .eq("code", "PRO")
    .eq("status", "APPROVED")
    .order("version", { ascending: false });
  if (error) throw error;
  return (data ?? []) as ApprovedProBundle[];
}

export async function loadPromoGrantDetail(
  grantId: string,
): Promise<PromoGrantDetail> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client.rpc("admin_promo_grant_detail", {
    p_grant: grantId,
  });
  if (error) throw error;
  if (!data) throw new Error("GRANT_NOT_FOUND");
  return data as PromoGrantDetail;
}

export async function previewPromoGrant(params: {
  brandId: string;
  bundleId: string;
  bundleVersion: number;
  startsAt: string;
  expiresAt: string;
  inviteClaimId?: string;
}): Promise<PromoGrantPreview> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client.rpc("admin_promo_grant_preview", {
    p_brand: params.brandId,
    p_bundle: params.bundleId,
    p_bundle_version: params.bundleVersion,
    p_starts_at: params.startsAt,
    p_expires_at: params.expiresAt,
    p_invite_claim_id: params.inviteClaimId || null,
  });
  if (error) throw error;
  if (!data) throw new Error("PREVIEW_UNAVAILABLE");
  return data as PromoGrantPreview;
}
