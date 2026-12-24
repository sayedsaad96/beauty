import { getAdminSupabaseClient } from "../../lib/supabase";

export type LegalDocType =
  | "TERMS"
  | "PRIVACY"
  | "CONTENT_POLICY"
  | "COLLABORATION_TERMS"
  | "HOME_VISIT_SAFETY"
  | "RIGHTS_DECLARATION";

export interface AdminLegalDoc {
  id: string;
  doc_type: LegalDocType;
  version: number;
  locale: string;
  body_md: string;
  status: string;
  published_at: string | null;
  created_at: string;
}

export interface AdminEligibilityPolicy {
  version: number;
  rules: {
    min_registration_age?: number;
    contract_age_rule?: string;
  };
  status: string;
  approved_at: string | null;
  legal_ref: string | null;
  created_at: string;
}

export async function loadLegalDocuments(): Promise<AdminLegalDoc[]> {
  const { data, error } = await getAdminSupabaseClient()
    .from("v_admin_legal_documents")
    .select("*")
    .order("doc_type")
    .order("version", { ascending: false });
  if (error) throw error;
  return (data ?? []) as AdminLegalDoc[];
}

export async function loadEligibilityPolicies(): Promise<
  AdminEligibilityPolicy[]
> {
  const { data, error } = await getAdminSupabaseClient()
    .from("v_admin_eligibility_policies")
    .select("*")
    .order("version", { ascending: false });
  if (error) throw error;
  return (data ?? []) as AdminEligibilityPolicy[];
}
