import { getAdminSupabaseClient } from "../../lib/supabase";

export type DisputeKind = "BOOKING" | "COLLABORATION";

export interface AdminDisputeRow {
  kind: DisputeKind;
  id: string;
  aggregate_id: string;
  status: string;
  aggregate_status: string;
  version: number;
  opened_by_party: string;
  reason_code: string | null;
  created_at: string;
  age_seconds: number;
  escalation_at: string | null;
  escalation_due: boolean;
}

export interface AdminDisputeDetail {
  kind: DisputeKind;
  id: string;
  aggregate_id: string;
  status: string;
  aggregate_status: string;
  version: number;
  opened_by_party: string;
  reason_code: string | null;
  parties: string[];
  payments: Record<string, unknown>[];
  payment_status: string | null;
  fulfillment_status: string | null;
  deliverables: {
    id: string;
    deliverable_type: string;
    quantity: number;
    owed_by: string;
    deliverable_status: string;
    due_at: string | null;
  }[];
  timeline: Record<string, unknown>[];
}

export async function loadDisputesQueue(): Promise<AdminDisputeRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_disputes")
    .select(
      "kind,id,aggregate_id,status,aggregate_status,version,opened_by_party,reason_code,created_at,age_seconds,escalation_at,escalation_due",
    )
    .order("created_at", { ascending: true });
  if (error) throw error;
  return (data ?? []) as AdminDisputeRow[];
}

export async function loadDisputeDetail(
  kind: DisputeKind,
  disputeId: string,
): Promise<AdminDisputeDetail> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client.rpc("admin_dispute_detail", {
    p_kind: kind,
    p_dispute_id: disputeId,
  });
  if (error) throw error;
  if (!data) throw new Error("DISPUTE_NOT_FOUND");
  return data as AdminDisputeDetail;
}
