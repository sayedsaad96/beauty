import { getAdminSupabaseClient } from "../../lib/supabase";

export interface CastingReviewRow {
  id: string;
  brand_id: string;
  branch_id: string | null;
  title: string;
  description: string | null;
  work_type: string;
  venue_type: string;
  venue_name: string | null;
  venue_address_text: string | null;
  area_id: string;
  starts_at: string;
  ends_at: string;
  model_slots: number;
  compensation_type: string;
  compensation_summary: string | null;
  visibility: string;
  casting_status: string;
  casting_review_state: string;
  revision: number;
  version: number;
  published_at: string | null;
}

export async function loadCastingsForReview(): Promise<CastingReviewRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_brand_castings")
    .select(
      "id,brand_id,branch_id,title,description,work_type,venue_type,venue_name,venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,casting_review_state,revision,version,published_at",
    )
    .order("starts_at", { ascending: true });
  if (error) throw error;
  return (data ?? []) as CastingReviewRow[];
}
