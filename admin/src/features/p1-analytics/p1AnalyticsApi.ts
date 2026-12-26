import { getAdminSupabaseClient } from "../../lib/supabase";

export interface FunnelCohortRow {
  segment: string;
  invited: number;
  onboarded: number;
  firstAction: number;
  week4Return: number;
  trialToPaid: number;
  campaignCostEgp: number;
}

export async function loadCampaignFunnels(): Promise<FunnelCohortRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_p1_campaign_funnels")
    .select(
      "campaign_id,target_role,invites_claimed,activated_count,first_action_count,week4_retained_count,promo_revenue_egp",
    );
  if (error) throw error;
  if (!Array.isArray(data)) return [];
  return data.map((row) => {
    const campaignId = String(row.campaign_id ?? "");
    const role = String(row.target_role ?? "UNKNOWN");
    return {
      segment: `${role} (${campaignId.slice(0, 8)})`,
      invited: Number(row.invites_claimed ?? 0),
      onboarded: Number(row.activated_count ?? 0),
      firstAction: Number(row.first_action_count ?? 0),
      week4Return: Number(row.week4_retained_count ?? 0),
      trialToPaid: 0,
      campaignCostEgp: 0,
    };
  });
}
