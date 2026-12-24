import { getAdminSupabaseClient } from "../../lib/supabase";

export interface AdminCategoryRow {
  id: string;
  slug: string;
  name_ar: string;
  icon_key: string;
  sort: number;
  is_active: boolean;
  version: number;
}

export interface AdminAreaRow {
  id: string;
  parent_id: string | null;
  level: "GOVERNORATE" | "CITY" | "DISTRICT";
  name_ar: string;
  is_active: boolean;
  sort: number;
  version: number;
}

export async function loadAdminCategories(): Promise<AdminCategoryRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_cms_categories")
    .select("id,slug,name_ar,icon_key,sort,is_active,version")
    .order("sort")
    .order("name_ar");
  if (error) throw error;
  return (data ?? []) as AdminCategoryRow[];
}

export async function loadAdminAreas(): Promise<AdminAreaRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_cms_areas")
    .select("id,parent_id,level,name_ar,is_active,sort,version")
    .order("level")
    .order("sort")
    .order("name_ar");
  if (error) throw error;
  return (data ?? []) as AdminAreaRow[];
}
