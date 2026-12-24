import { getAdminSupabaseClient } from "../../lib/supabase";

export interface AuditEvent {
  id: string;
  request_id: string;
  actor_user_id: string | null;
  actor_kind: string;
  action_code: string;
  target_type: string;
  target_id: string;
  created_at: string;
  has_reason: boolean;
  before: Record<string, string | boolean | number> | null;
  after: Record<string, string | boolean | number> | null;
}

export interface AuditFilters {
  p_actor?: string;
  p_action?: string;
  p_target?: string;
  p_from?: string;
  p_to?: string;
  p_request?: string;
  p_before_at?: string;
  p_before_id?: string;
}

export const AUDIT_PAGE_SIZE = 50;

export async function loadAudit(filters: AuditFilters): Promise<AuditEvent[]> {
  const { data, error } = await getAdminSupabaseClient().rpc(
    "admin_audit_search",
    {
      ...filters,
      p_limit: AUDIT_PAGE_SIZE,
    },
  );
  if (error) throw error;
  return (data ?? []) as AuditEvent[];
}

export interface HealthMetrics {
  outbox: {
    pending_count: number;
    processing_count: number;
    dead_count: number;
    oldest_due_lag_seconds: number;
  };
  otp_24h: { sent: number; failed: number; rate_limited: number };
  booking_conflicts_24h: number;
  recorded_command_outcomes_24h: number;
  storage: { tracked_assets: number; estimated_bytes: number };
  cost_estimates_egp: {
    otp_24h: number | null;
    tracked_storage_month: number | null;
  };
  thresholds: Partial<
    Record<
      | "outbox_lag_seconds"
      | "dead_letters"
      | "cron_stale_seconds"
      | "otp_failures_24h"
      | "booking_conflicts_24h",
      number
    >
  >;
}

export interface CronJob {
  job_name: string;
  active: boolean;
  last_started_at: string | null;
  last_finished_at: string | null;
  status: string | null;
}

export interface DeadLetter {
  id: string;
  event_type: string;
  attempts: number;
  occurred_at: string;
}

export interface SafetyPeriod {
  period_start: string;
  period_end: string;
  metrics: {
    reports_opened_by_severity: Record<string, number>;
    reports_closed_by_severity: Record<string, number>;
    mean_time_to_action_hours: number | null;
    cases_actioned: number;
    first_casting_approvals: number;
    first_casting_rejections: number;
    founder_activations: number;
    completed_bookings: number;
    grants_issued: number;
    grants_expired: number;
    action_return_30d: {
      cohort_size: number;
      matured_30d: number;
      returned_30d: number;
    };
  };
}

export async function loadHealth(owner: boolean) {
  const client = getAdminSupabaseClient();
  const [health, cron, dead, weekly, monthly] = await Promise.all([
    client.from("v_admin_health_overview").select("metrics").single(),
    client
      .from("v_admin_health_cron")
      .select("job_name,active,last_started_at,last_finished_at,status")
      .order("job_name"),
    owner
      ? client
          .from("v_admin_health_dead_letters")
          .select("id,event_type,attempts,occurred_at")
      : Promise.resolve({ data: [], error: null }),
    client
      .from("v_admin_safety_weekly")
      .select("period_start,period_end,metrics")
      .order("period_start", { ascending: false }),
    client
      .from("v_admin_safety_monthly")
      .select("period_start,period_end,metrics")
      .order("period_start", { ascending: false }),
  ]);
  for (const response of [health, cron, dead, weekly, monthly]) {
    if (response.error) throw response.error;
  }
  return {
    observedAt: Date.now(),
    health: health.data!.metrics as HealthMetrics,
    cron: (cron.data ?? []) as CronJob[],
    dead: (dead.data ?? []) as DeadLetter[],
    weekly: (weekly.data ?? []) as SafetyPeriod[],
    monthly: (monthly.data ?? []) as SafetyPeriod[],
  };
}

export interface RetryCommand {
  command: "admin.retryOutbox";
  request_id: string;
  idempotency_key: string;
  aggregate_id: string;
  expected_version: null;
  payload: { reason_text: string };
}

export function makeRetryCommand(
  event: DeadLetter,
  reason: string,
): RetryCommand {
  return {
    command: "admin.retryOutbox",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: event.id,
    expected_version: null,
    payload: { reason_text: reason },
  };
}

export class RetryCommandError extends Error {
  constructor(public readonly definitive: boolean) {
    super("OUTBOX_RETRY_FAILED");
  }
}

export async function retryOutbox(command: RetryCommand) {
  const client = getAdminSupabaseClient();
  const { data: sessionData, error: sessionError } =
    await client.auth.getSession();
  if (sessionError || !sessionData.session) throw new RetryCommandError(true);

  const { error } = await client.functions.invoke("ops-command", {
    body: command,
    headers: { Authorization: `Bearer ${sessionData.session.access_token}` },
  });
  if (!error) return;
  const response =
    "context" in error && error.context instanceof Response
      ? error.context
      : null;
  throw new RetryCommandError(
    !!response &&
      response.status >= 400 &&
      response.status < 500 &&
      response.status !== 408 &&
      response.status !== 429,
  );
}
