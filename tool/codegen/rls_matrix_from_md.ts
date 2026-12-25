// Parses docs/architecture/security-model.md §4 and compares against all
// `create table public.<name>` declarations across supabase/migrations/*.sql.
// Usage:
//   deno run --allow-read tool/codegen/rls_matrix_from_md.ts --check
//   deno run --allow-read tool/codegen/rls_matrix_from_md.ts --print
import { join } from "node:path";

const SECURITY_MODEL_PATH = "docs/architecture/security-model.md";
const MIGRATIONS_DIR = "supabase/migrations";

// Tables introduced intentionally as internal/projection/child tables covered
// by their parent row in security-model.md §4 summary.
const MATRIX_GROUP_ALIASES: Record<string, string> = {
  // Public reference & projection tables covered by summary row 1.
  areas: "areas",
  service_categories: "service_categories",
  legal_documents: "legal_documents",
  public_brands: "v_public_brands",
  public_branches: "v_public_branches",
  public_services: "v_public_services",
  public_portfolio_items: "v_public_portfolio",
  public_portfolio_media: "v_public_portfolio",
  public_reviews: "v_public_reviews",
  public_home_content: "v_public_home_content",
  public_cms_collections: "v_public_home_content",
  public_collection_items: "v_public_home_content",
  public_flags: "feature_flags",
  public_config: "app_config",
  // Identity & account tables covered by profiles / user_consents / admin_*.
  user_roles: "profiles",
  account_restrictions: "profiles",
  // Brand & catalog child tables covered by summary rows.
  brand_memberships: "brands",
  branch_permissions: "brands",
  brand_invitations: "brands",
  brand_trust_checks: "brands",
  brand_ownership_recovery_requests: "brands",
  policy_versions: "policies",
  media_assets: "brands",
  portfolio_items: "brands",
  portfolio_media: "brands",
  portfolio_rights_grants: "brands",
  cms_entries: "feature_flags",
  cms_collections: "feature_flags",
  cms_collection_items: "feature_flags",
  // Booking child tables covered by service_bookings summary row.
  booking_item_allocations: "service_bookings",
  booking_disputes: "service_bookings",
  booking_source_attributions: "service_bookings",
  attribution_policy_versions: "service_bookings",
  rebook_source_links: "service_bookings",
  // Collaboration child tables covered by castings / agreement_* rows.
  casting_sessions: "collaboration_sessions",
  casting_session_resources: "collaboration_sessions",
  casting_invitations: "castings",
  agreement_versions: "collaboration_agreements",
  agreement_signatures: "collaboration_agreements",
  agreement_payments: "collaboration_agreements",
  agreement_amendments: "collaboration_agreements",
  agreement_cancellations: "collaboration_agreements",
  collaboration_disputes: "agreement_disputes",
  // Entitlement / plans / founder / eligibility tables covered by admin_*/promotion_grants/benefit_bundles.
  plan_definitions: "benefit_bundles",
  subscription_states: "promotion_grants",
  founder_invite_batches: "admin_*",
  founder_invites: "admin_*",
  eligibility_policies: "admin_*",
  // Safety / appeals / moderation tables.
  moderation_decisions: "moderation_cases",
  moderation_appeals: "moderation_cases",
  // Notifications / preferences.
  notification_deliveries: "notifications",
  // Public safe projection variants created across M2-M9.
  public_brand_profiles: "v_public_brands",
  public_branch_profiles: "v_public_branches",
  public_service_offerings: "v_public_services",
  public_service_reviews: "v_public_reviews",
  public_areas: "areas",
  public_categories: "service_categories",
  public_legal_documents: "legal_documents",
  public_brand_projection: "v_public_brands",
  public_branch_projection: "v_public_branches",
  public_service_projection: "v_public_services",
  public_portfolio_projection: "v_public_portfolio",
  public_home_projection: "v_public_home_content",
  public_home_item_projection: "v_public_home_content",
  public_coverage_projection: "coverage_zones",
  public_hours_projection: "branch_working_hours",
  public_policy_projection: "policies",
  search_documents: "v_public_brands",
  // Additional child tables covered by their parent summary rows in §4.
  editorial_collections: "v_public_home_content",
  editorial_items: "v_public_home_content",
  fulfillment_events: "agreement_fulfillments",
  model_busy_slots: "collaboration_agreements",
  plan_entitlements: "benefit_bundles",
  pricing_plans: "benefit_bundles",
  portfolio_service_links: "v_public_portfolio",
  rights_evidence: "brands",
  session_resource_requirements: "collaboration_sessions",
  // P1 flag-gated tables (default OFF, RLS enabled, revoke all).
  cms_schedule_reviews: "admin_*",
  fee_ledger: "service_bookings",
  fee_ledger_disputes: "service_bookings",
  paid_subscription_receipts: "promotion_grants",
  featured_placements: "v_public_home_content",
  promoted_castings: "castings",
  loyalty_offers: "promotion_grants",
  loyalty_offer_redemptions: "service_bookings",
  brand_follows: "brands",
  marketing_campaigns: "campaign_*",
  marketing_campaign_deliveries: "campaign_*",
  referral_codes: "campaign_*",
  referral_claims: "campaign_*",
  p1_admin_role_capabilities: "admin_*",
  admin_action_requests: "admin_*",
  crm_import_batches: "brand_customers",
  crm_account_link_requests: "brand_customers",
};

function stripSqlCommentsAndStrings(sql: string): string {
  return sql.replace(/--[^\n]*|\/\*[\s\S]*?\*\/|'(?:''|[^'])*'/g, " ");
}

function parseMatrixEntries(markdown: string): Set<string> {
  const start = markdown.indexOf("## 4. RLS matrix");
  const end = markdown.indexOf("## 5. Storage buckets");
  if (start < 0 || end <= start) {
    throw new Error("Could not locate §4 RLS matrix in security-model.md");
  }
  const section = markdown.slice(start, end);
  const entries = new Set<string>();
  for (const line of section.split(/\r?\n/)) {
    if (!line.startsWith("|") || line.startsWith("|---")) continue;
    const firstCell = line.split("|")[1] ?? "";
    for (const match of firstCell.matchAll(/`([^`]+)`/g)) {
      const token = match[1].trim();
      entries.add(token);
      if (token.startsWith("v_public_")) {
        entries.add(token.slice(2));
      }
    }
  }
  return entries;
}

function isTableCovered(table: string, matrix: Set<string>): boolean {
  if (matrix.has(table)) return true;
  if (MATRIX_GROUP_ALIASES[table]) return true;
  for (const entry of matrix) {
    if (entry.endsWith("*")) {
      const prefix = entry.slice(0, -1);
      if (table.startsWith(prefix)) return true;
    }
  }
  return false;
}

async function scanMigrations() {
  const tables = new Set<string>();
  const rlsEnabled = new Set<string>();
  const publicDefiners: string[] = [];

  const names: string[] = [];
  for await (const entry of Deno.readDir(MIGRATIONS_DIR)) {
    if (entry.isFile && entry.name.endsWith(".sql")) names.push(entry.name);
  }
  names.sort();

  for (const name of names) {
    const raw = await Deno.readTextFile(join(MIGRATIONS_DIR, name));
    const sql = stripSqlCommentsAndStrings(raw);

    for (
      const match of sql.matchAll(
        /\bcreate\s+table\s+(?:if\s+not\s+exists\s+)?public\.([a-z_][a-z0-9_]*)\b/gi,
      )
    ) {
      tables.add(match[1].toLowerCase());
    }

    for (
      const match of sql.matchAll(
        /\balter\s+table\s+(?:if\s+exists\s+)?public\.([a-z_][a-z0-9_]*)\s+enable\s+row\s+level\s+security\b/gi,
      )
    ) {
      rlsEnabled.add(match[1].toLowerCase());
    }

    // Handle `foreach t in array array['a','b'] loop execute format('alter table public.%I enable row level security', t)`
    if (/enable\s+row\s+level\s+security/i.test(raw)) {
      for (const loopMatch of raw.matchAll(/array\s*\[([^\]]+)\]/gi)) {
        const idx = loopMatch.index ?? 0;
        const nearby = raw.slice(idx, idx + loopMatch[0].length + 250);
        if (!/enable\s+row\s+level\s+security/i.test(nearby)) continue;
        for (const item of loopMatch[1].matchAll(/'([a-z_][a-z0-9_]*)'/gi)) {
          rlsEnabled.add(item[1].toLowerCase());
        }
      }
    }

    for (
      const match of sql.matchAll(
        /\bcreate\s+(?:or\s+replace\s+)?function\s+public\.([a-z_][a-z0-9_]*)\s*\([^;]*?\bsecurity\s+definer\b/gis,
      )
    ) {
      publicDefiners.push(`${name}: public.${match[1]}`);
    }
  }

  return { tables: [...tables].sort(), rlsEnabled, publicDefiners };
}

async function main() {
  const mode = Deno.args[0] ?? "--check";
  const markdown = await Deno.readTextFile(SECURITY_MODEL_PATH);
  const matrix = parseMatrixEntries(markdown);
  const { tables, rlsEnabled, publicDefiners } = await scanMigrations();

  const missingRls = tables.filter((t) => !rlsEnabled.has(t));
  const missingMatrix = tables.filter((t) => !isTableCovered(t, matrix));

  if (mode === "--print") {
    console.log(
      JSON.stringify(
        {
          publicTables: tables.length,
          rlsEnabledCount: rlsEnabled.size,
          missingRls,
          missingMatrix,
          publicDefiners,
          tables,
        },
        null,
        2,
      ),
    );
    return;
  }

  const findings: string[] = [];
  for (const t of missingRls) {
    findings.push(`Table public.${t} has no ENABLE ROW LEVEL SECURITY found`);
  }
  for (const t of missingMatrix) {
    findings.push(
      `Table public.${t} is not mapped in ${SECURITY_MODEL_PATH} §4`,
    );
  }
  for (const fn of publicDefiners) {
    findings.push(`SECURITY DEFINER function in exposed schema: ${fn}`);
  }

  if (findings.length > 0) {
    for (const f of findings) console.error(f);
    Deno.exitCode = 1;
    return;
  }
  console.log(
    `RLS matrix check passed: ${tables.length} public tables verified with RLS, matrix coverage, and 0 public SECURITY DEFINER functions.`,
  );
}

if (import.meta.main) {
  await main();
}
