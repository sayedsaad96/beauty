import { getAdminSupabaseClient } from "../../lib/supabase";

export type RestrictionScope =
  | "ACCOUNT"
  | "BOOKING_CREATE"
  | "MODEL_DIRECTORY"
  | "CASTING_PUBLISH"
  | "CONTENT_PUBLISH"
  | "COLLAB_CONFIRM";

export type AccountStatus =
  | "ACTIVE"
  | "RESTRICTED"
  | "SUSPENDED"
  | "DELETION_PENDING"
  | "DELETED";

export interface AdminAccountRow {
  id: string;
  display_name: string | null;
  masked_phone: string | null;
  phone_verified: boolean;
  account_status: AccountStatus;
  created_at: string;
  version: number;
  is_test: boolean;
  roles: string[];
  area_ids: string[];
}

export interface AdminAccountRestriction {
  id: string;
  scope: RestrictionScope;
  reason_code: string;
  starts_at: string;
  ends_at: string | null;
}

export interface AdminAccountBrand {
  id: string;
  name: string;
  status: string;
  trust_status: string;
  member_role: string;
  branches: number;
  services: number;
  benefit_source: string | null;
  benefit_expires_at: string | null;
}

export interface AdminAccountModel {
  status: string;
  eligibility: string;
  directory_visible: boolean;
  verification_status: string | null;
}

export interface AdminAccountModerationItem {
  id: string;
  case_code: string;
  category: string;
  severity: string;
  case_status: string;
  decision_code: string | null;
  appeal_of_case_id: string | null;
  created_at: string;
  decided_at: string | null;
}

export interface AdminAccountAuditItem {
  id: string;
  action_code: string;
  target_type: string;
  target_id: string;
  reason_code: string | null;
  created_at: string;
}

export interface AdminAccountDetail {
  account: AdminAccountRow;
  restrictions: AdminAccountRestriction[];
  brands: AdminAccountBrand[];
  model: AdminAccountModel | null;
  booking_counts: Record<string, number>;
  collaboration_counts: Record<string, number>;
  moderation: AdminAccountModerationItem[];
  audit: AdminAccountAuditItem[];
}

export interface SearchAccountsParams {
  query?: string;
  role?: string;
  status?: string;
  limit?: number;
  offset?: number;
}

export async function searchAdminAccounts(
  params: SearchAccountsParams,
): Promise<AdminAccountRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client.rpc("admin_search_accounts", {
    p_query: params.query?.trim() || null,
    p_role: params.role || null,
    p_area: null,
    p_status: params.status || null,
    p_limit: params.limit ?? 30,
    p_offset: params.offset ?? 0,
  });
  if (error) throw error;
  return (data ?? []) as AdminAccountRow[];
}

export async function loadAdminAccountDetail(
  userId: string,
): Promise<AdminAccountDetail> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client.rpc("admin_account_detail", {
    p_user_id: userId,
  });
  if (error) throw error;
  if (!data) throw new Error("ACCOUNT_NOT_FOUND");
  return data as AdminAccountDetail;
}
