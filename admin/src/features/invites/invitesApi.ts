import { getAdminSupabaseClient } from "../../lib/supabase";

export type FounderTargetRole = "MAKEUP_ARTIST" | "BEAUTY_CENTER" | "MODEL";

export interface FounderBatchRow {
  invitation_batch_id: string | null;
  campaign_id: string | null;
  target_role: FounderTargetRole;
  issued: number;
  claimed: number;
  activated: number;
  granted: number;
  expired: number;
}

export interface FounderInviteRow {
  id: string;
  code_hint: string;
  invitation_batch_id: string | null;
  campaign_id: string | null;
  target_role: FounderTargetRole;
  seat_limit: number;
  seats_claimed: number;
  expires_at: string;
  invite_status: "ACTIVE" | "EXPIRED" | "REVOKED" | "EXHAUSTED";
  created_at: string;
  revoked_at: string | null;
  version: number;
  claimed: number;
  activated: number;
  granted: number;
}

export async function loadFounderBatches(): Promise<FounderBatchRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_founder_batches")
    .select(
      "invitation_batch_id,campaign_id,target_role,issued,claimed,activated,granted,expired",
    );
  if (error) throw error;
  return (data ?? []) as FounderBatchRow[];
}

export async function loadFounderInvites(): Promise<FounderInviteRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_founder_invites")
    .select(
      "id,code_hint,invitation_batch_id,campaign_id,target_role,seat_limit,seats_claimed,expires_at,invite_status,created_at,revoked_at,version,claimed,activated,granted",
    )
    .order("created_at", { ascending: false });
  if (error) throw error;
  return (data ?? []) as FounderInviteRow[];
}
