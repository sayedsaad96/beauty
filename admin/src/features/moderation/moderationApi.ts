import { getAdminSupabaseClient } from "../../lib/supabase";

export interface ModerationQueueRow {
  id: string;
  entry_type: "CASE" | "REPORT";
  category: string;
  severity: string;
  status: string;
  target_type: string;
  target_id: string;
  assigned_to: string | null;
  version: number | null;
  created_at: string;
  sla_due_at: string | null;
}

export interface ModerationCaseDetail {
  id: string;
  case_code: string;
  category: string;
  severity: string;
  status: string;
  version: number;
  created_at: string;
  assigned_to: string | null;
  decided_by: string | null;
  decided_at: string | null;
  decision_code: string | null;
  decision_reason: string | null;
  target_type: string;
  target_id: string;
  target_snapshot: Record<string, unknown> | null;
  appeal_of_case_id: string | null;
  appeal_statement: string | null;
  original_decision: {
    decision_code: string | null;
    reason: string | null;
    decided_by: string | null;
  } | null;
  content_hidden: boolean;
  reports: {
    id: string;
    reason_code: string;
    report_status: string;
    created_at: string;
    reporter_masked: boolean;
  }[];
  evidence: {
    kind: string;
    id: string;
    statement: string | null;
  }[];
  timeline: {
    id: string;
    action_code: string;
    actor_user_id: string | null;
    reason_code: string | null;
    created_at: string;
    case_id: string;
  }[];
}

export async function loadModerationQueue(): Promise<ModerationQueueRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_moderation_queue")
    .select(
      "id,entry_type,category,severity,status,target_type,target_id,assigned_to,version,created_at,sla_due_at",
    )
    .order("created_at", { ascending: false });
  if (error) throw error;
  return (data ?? []) as ModerationQueueRow[];
}

export async function loadModerationCaseDetail(
  caseId: string,
): Promise<ModerationCaseDetail> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client.rpc("admin_moderation_case_detail", {
    p_case: caseId,
  });
  if (error) throw error;
  if (!data) throw new Error("CASE_NOT_FOUND");
  return data as ModerationCaseDetail;
}
