import { getAdminSupabaseClient } from "../../lib/supabase";

export interface RoleAccountCounts {
  registered: number;
  activated: number;
}

export interface AdminOverviewMetrics {
  accounts: Record<string, RoleAccountCounts>;
  brands: Record<string, number>;
  branches: Record<string, number>;
  models: Record<string, number>;
  bookings_7d: Record<string, number>;
  bookings_30d: Record<string, number>;
  castings: {
    open: number;
    first_review_pending: number;
  };
  open_reports: Record<string, number>;
  otp_24h: {
    sent: number;
    failed: number;
    rate_limited: number;
  };
  outbox: {
    ready: number;
    dead: number;
    lag_seconds: number;
  };
  grants: {
    active: number;
    expiring: number;
  };
  founder_invites: {
    issued: number;
    claimed: number;
    activated: number;
    granted: number;
    expired: number;
  };
}

export interface AdminOverviewSnapshot {
  refreshed_at: string;
  metrics: AdminOverviewMetrics;
}

export async function loadOwnerOverview(): Promise<AdminOverviewSnapshot> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_overview")
    .select("refreshed_at,metrics")
    .maybeSingle();
  if (error) throw error;
  if (!data) {
    throw new Error("OVERVIEW_UNAVAILABLE");
  }
  return data as AdminOverviewSnapshot;
}
