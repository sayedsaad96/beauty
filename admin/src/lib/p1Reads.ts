import { getAdminSupabaseClient } from "./supabase";

export interface CmsScheduleReviewRow {
  id: string;
  collection_id: string;
  review_state: string;
  scheduled_publish_at: string | null;
  submitted_by: string;
  approved_by: string | null;
  reason_text: string;
  created_at: string;
}

export interface MarketingCampaignRow {
  id: string;
  title: string;
  campaign_status: string;
  estimated_cost_egp: number;
  created_by: string;
  approved_by: string | null;
  scheduled_for: string | null;
  created_at: string;
}

export interface AdminDualActionRequestRow {
  id: string;
  action_type: string;
  estimated_cost_egp: number;
  cost_cap_egp: number;
  requested_by: string;
  approved_by: string | null;
  request_status: string;
  reason_text: string;
  created_at: string;
}

export async function loadCmsScheduleReviews(): Promise<
  CmsScheduleReviewRow[]
> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_cms_schedule_reviews")
    .select(
      "id,collection_id,review_state,scheduled_publish_at,submitted_by,approved_by,reason_text,created_at",
    )
    .order("created_at", { ascending: false });
  if (error) throw error;
  return Array.isArray(data) ? (data as CmsScheduleReviewRow[]) : [];
}

export async function loadMarketingCampaigns(): Promise<
  MarketingCampaignRow[]
> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_marketing_campaigns")
    .select(
      "id,title,campaign_status,estimated_cost_egp,created_by,approved_by,scheduled_for,created_at",
    )
    .order("created_at", { ascending: false });
  if (error) throw error;
  return Array.isArray(data) ? (data as MarketingCampaignRow[]) : [];
}

export async function loadAdminActionRequests(): Promise<
  AdminDualActionRequestRow[]
> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_action_requests")
    .select(
      "id,action_type,estimated_cost_egp,cost_cap_egp,requested_by,approved_by,request_status,reason_text,created_at",
    )
    .order("created_at", { ascending: false });
  if (error) throw error;
  return Array.isArray(data) ? (data as AdminDualActionRequestRow[]) : [];
}
