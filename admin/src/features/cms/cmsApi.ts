import { getAdminSupabaseClient } from "../../lib/supabase";

export type CmsPlacement = "HOME_HERO" | "HOME_BANNER" | "COLLECTION";
export type CmsItemType =
  | "PORTFOLIO_ITEM"
  | "BRAND"
  | "CATEGORY"
  | "PLATFORM_MEDIA";

export interface EditorialItemInput {
  item_type: CmsItemType;
  item_id: string;
  sort: number;
}

export interface AdminEditorialRow {
  id: string;
  title: string;
  subtitle: string | null;
  placement: CmsPlacement;
  area_scope: string[];
  status: string;
  sort: number;
  visible: boolean;
  rights_verified: boolean;
  cover_media_id: string | null;
  cover_portfolio_item_id: string | null;
  published_at: string | null;
  version: number;
  items: EditorialItemInput[];
}

export interface LicensedPortfolioItem {
  id: string;
  brand_id: string;
  title: string;
  cover_public_path: string;
}

export async function loadAdminEditorial(): Promise<AdminEditorialRow[]> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_editorial")
    .select(
      "id,title,subtitle,placement,area_scope,status,sort,visible,rights_verified,cover_media_id,cover_portfolio_item_id,published_at,version,items",
    )
    .order("placement")
    .order("sort");
  if (error) throw error;
  return (data ?? []) as AdminEditorialRow[];
}

export async function loadLicensedPortfolioItems(): Promise<
  LicensedPortfolioItem[]
> {
  const client = getAdminSupabaseClient();
  const { data, error } = await client
    .from("v_admin_cms_licensed_portfolio")
    .select("id,brand_id,title,cover_public_path")
    .order("title");
  if (error) throw error;
  return (data ?? []) as LicensedPortfolioItem[];
}
