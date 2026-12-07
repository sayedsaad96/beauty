# M2 — Brands, Branches, Catalog, Resources, Media & Entitlements

Goal: a Makeup Artist or Beauty Center can create, configure and publish a brand (branches, services, resources, policies, portfolio images, team), with server-side permissions and Free/Pro limits.

---

### M2-01 — Brand core tables and brand authorization helpers
- **Depends on:** M1-02, M1-03 · **Requirements:** FR-B01, FR-B04, FR-S05, FR-A06 · **AT:** AT-05, AT-49 · **UI reference:** —
- **Files:** migration `m2_01_brand_core.sql`; pgTAP `brand/m2_01_brand_core.test.sql`
- **Steps:**
  1. Tables `brands`, `brand_memberships`, `branch_permissions` (FK to branches added in M2-02 via `alter table`), `brand_trust_checks`, `brand_ownership_recovery_requests` (data dictionary §4).
  2. Constraints: slug regex + unique (case-insensitive); partial unique one ACTIVE OWNER per brand; one brand owned per user in V1 (partial unique on `user_id` where role OWNER and status ACTIVE).
  3. Helpers `auth_brand_role`, `auth_brand_can`, `auth_brand_trusted` (security model §2).
  4. RLS: members read their brand; owner reads all memberships; others nothing. Public view `v_public_brands` over a transactionally maintained publishable-only projection (ADR-22; raw tables remain restricted), PUBLISHED only; columns: id, slug, type, name, description, logo/cover public paths, primary area, whatsapp_e164, published_at.
  5. Extend `v_my_capabilities` with memberships `{brand_id, brand_name, brand_type, member_role, branch_ids}`.
- **Acceptance criteria:** brand A member cannot read brand B rows; DRAFT brands absent from public view.
- **Tests (pgTAP):** allow/deny matrix for owner, manager, other user, anon; helper truth table.
- **DoD:** helper functions `stable`, definer, pinned search_path.

### M2-02 — Branches, hours, time blocks, coverage, services, policies, branch services
- **Depends on:** M2-01 · **Requirements:** FR-B02, FR-B03, FR-B05, FR-B06, FR-B08, FR-BO09 · **AT:** AT-02, AT-06 · **UI reference:** —
- **Files:** migration `m2_02_catalog.sql`; pgTAP `brand/m2_02_catalog.test.sql`
- **Steps:**
  1. Tables `branches` (timezone default `Africa/Cairo`), `branch_working_hours`, `time_blocks`, `coverage_zones`, `services`, `policies` (immutable once referenced: trigger blocks update if any booking references the version — booking FK added in M3), `branch_services` with composite FKs `(brand_id, branch_id)` and `(brand_id, service_id)`.
  2. Add FK `branch_permissions.branch_id → branches` with brand consistency check trigger.
  3. Public views over publishable-only projections maintained transactionally on source changes and removal (ADR-22): `v_public_branches` (ACTIVE branches of PUBLISHED brands; no internal notes), `v_public_services` (active branch_services joined with service/category/price/duration/location modes/deposit info/requires_approval), `v_public_coverage`, `v_public_hours`.
  4. RLS for raw tables: brand members with `BOOKINGS_VIEW` or any permission on that branch can read; writes only via commands.
- **Acceptance criteria:** a branch_service referencing a service of another brand is rejected by FK; public price shown per branch.
- **Tests:** composite FK rejection; view contents for published vs draft; RLS deny for other brand.
- **DoD:** no `capacity` column on branches or branch_services (DOC-21, PRD §7.4).

### M2-03 — Resources, capacity rules and the reservation table
- **Depends on:** M2-02 · **Requirements:** FR-BO01, FR-BO02, PRD §7.4, §16.2 · **AT:** AT-10, AT-11 (schema part) · **UI reference:** —
- **Files:** migration `m2_03_resources.sql`; pgTAP `capacity/m2_03_resources.test.sql`
- **Steps:**
  1. Tables `resources`, `resource_capacity_rules`, `resource_reservations` exactly per data dictionary §4, including generated `period` and the partial **EXCLUDE** constraint for `is_exclusive` ACTIVE rows; check `(reservation_kind = 'TEMP_HOLD') = (hold_expires_at is not null)`.
  2. Trigger sets `is_exclusive = (resources.capacity_units = 1)` on insert; capacity changes lock the resource, expire stale holds under lock, and validate peak units of ACTIVE future or in-progress reservations over every affected segment against the new capacity, including individual oversized rows; atomically synchronize `is_exclusive` on those future or in-progress ACTIVE rows before committing. Past ACTIVE historical rows retain their flags and must not block a capacity decrease. Both increases and decreases must preserve exclusion enforcement.
  3. View `v_brand_calendar_reservations` (branch-scoped for members) exposing kind/status/time/source without client PII.
- **Acceptance criteria:** inserting two overlapping ACTIVE rows on a capacity-1 resource fails; a RELEASED/EXPIRED/CONSUMED row does not block. Reducing capacity rejects a single oversized row and overlapping aggregate demand; raising 1→2 then lowering 2→1 maintains correct exclusion flags and rejects conflicting future reservations; expired holds are ignored and overlapping completed historical reservations do not block reduction.
- **Tests:** pgTAP for constraint truth table including half-open intervals (`[10:00,11:00)` and `[11:00,12:00)` do not conflict).
- **DoD:** no `booking_holds` table exists (assert in test).

### M2-04 — Media, portfolio tables and storage buckets
- **Depends on:** M2-02 · **Requirements:** FR-B09…B14, FR-V02, NFR-10, ADR-25 · **AT:** AT-07, AT-08 (schema part) · **UI reference:** —
- **Files:** migration `m2_04_media.sql` (tables + `storage.buckets` inserts + `storage.objects` policies); pgTAP `media/m2_04_media.test.sql`
- **Steps:**
  1. Tables `media_assets`, `portfolio_items`, `portfolio_service_links` (trigger: branch_service must belong to the same brand), `rights_evidence`.
  2. Buckets per security model §5: `public-portfolio`, `public-platform` (public), `private-media`, `model-media` (private); size limit from config; allowed MIME `image/jpeg, image/webp` (video none).
  3. Storage policies: no direct client writes to public buckets; private buckets writable only via signed upload URLs (Edge) — deny direct `insert` from `authenticated` except to the path the signed URL authorizes.
  4. `profiles.avatar_media_id` (directly writable since M1-02): add a foreign key to `media_assets` and a trigger that accepts only an asset owned by the same user and usable as an avatar; pgTAP deny test for another user's asset.
  5. `v_public_portfolio` over a transactionally maintained publishable-only projection (remove on unpublish or rights withdrawal): PUBLISHED items of PUBLISHED brands with `public_path`, linked services (id, name, branch ids) and a computed `bookable_now` flag (any linked branch_service active in an active branch).
- **Acceptance criteria:** anon cannot list private buckets; public view hides HIDDEN/REMOVED items.
- **Tests:** pgTAP for views/RLS; storage policy tests using `storage.objects` as anon/other user.
- **DoD:** no selfie-related bucket exists.

### M2-05 — `brand-command`: create, update, publish, pause
- **Depends on:** M2-01, M2-02, M1-04, M2-09 · **Requirements:** §4.2, FR-B01, Design §5.4 · **AT:** AT-05 · **UI reference:** —
- **Files:** migration `m2_05_brand_commands.sql`; `supabase/functions/brand-command/**` (create from `_template`); contracts `brand.create|update|publish|pause`; tests pgTAP + Deno
- **Steps:**
  1. `brand.create`: actor active, no existing owned brand; inserts brand (DRAFT), owner membership, `subscription_states(FREE)`, `user_roles(BRAND_MEMBER)`; for `MAKEUP_ARTIST` creates the primary branch shell (`is_primary=true`) — FR-B03.
  2. `brand.update`: owner only; name/description/logo/cover media ids (must be READY media owned by brand)/WhatsApp (E.164 +20)/primary area; slug change allowed only while DRAFT (stable share links).
  3. `brand.publish`: completeness checklist (state-machines §D) returns `VALIDATION_ERROR` with `missing:[…]`; sets `PUBLISHED`, `published_at`; does **not** touch `trust_status`.
  4. `brand.pause` / resume: PUBLISHED ↔ PAUSED.
  5. Audit + outbox (`brand.published`, `brand.paused`).
- **Acceptance criteria:** manager cannot publish; publishing with no active service fails with explicit missing items.
- **Tests:** pgTAP transitions; Deno idempotent replay; AT-05 owner vs manager.
- **DoD:** `search_documents` refresh hook stubbed (implemented M2-11).

### M2-06 — `brand-command`: branches, hours, coverage, services, policies, resources, time blocks
- **Depends on:** M2-03, M2-05, M2-09 · **Requirements:** FR-B02, FR-B03, FR-B05, FR-B06, FR-B08, FR-BO14 · **AT:** AT-02, AT-06 · **UI reference:** —
- **Files:** migration `m2_06_catalog_commands.sql`; handlers in `brand-command`; contracts `branch.upsert`, `branch.setHours`, `branch.setCoverage`, `service.upsert`, `branchService.upsert`, `policy.publishVersion`, `resource.upsert`, `resource.setCapacityRules`, `timeBlock.upsert`, `timeBlock.remove`; tests
- **Steps:**
  1. Permissions: owner for branches/policies; `SERVICES_MANAGE` for services/branch_services availability; `PRICING_MANAGE` for price/deposit fields; `RESOURCES_MANAGE` for resources/rules/time blocks; branch-scoped.
  2. `branch.upsert`: Beauty Center limited by entitlement `branches_max` (`QUOTA_EXCEEDED` for new branches only); Makeup Artist exactly one branch.
  3. `branch.setHours`: replace weekly intervals atomically; validate no overlaps per weekday.
  4. `branch.setCoverage`: list of `{area_id, travel_fee, travel_buffer_min}` for branches with `accepts_home_service`.
  5. `policy.publishVersion`: new immutable version; branch_services can be repointed.
  6. `branchService.upsert`: price ≥ 0, duration 5–600 min, buffers, location modes ⊆ branch capability, deposit mode/value, `requires_approval`, `hold_policy`, `max_quantity`; requires ≥1 `resource_capacity_rules` row before `is_active=true`.
  7. `resource.upsert`: capacity change locks the same resource as reservation writes, expires stale holds, validates per-segment ACTIVE future demand and individual units against the proposed capacity, and atomically updates future or in-progress ACTIVE exclusion flags, leaving historical ACTIVE rows untouched (`VALIDATION_ERROR` with conflicts list on failure).
  8. `timeBlock.upsert/remove`: rejects blocks overlapping CONFIRMED reservations unless `force=false` returns conflicts (no silent cancellation).
- **Acceptance criteria:** catalog edits never modify existing booking snapshots (verified in M3); manager without `PRICING_MANAGE` cannot change price but can toggle availability with `SERVICES_MANAGE`.
- **Tests:** pgTAP per command (allow/deny, validation); Deno contract tests.
- **DoD:** every command audited with before/after of changed fields.

### M2-07 — `brand-command`: team invitations and permissions
- **Depends on:** M2-05, M2-09 · **Requirements:** FR-B04, Design §4.2, §22 · **AT:** AT-05, AT-49 · **UI reference:** —
- **Files:** migration `m2_07_team_commands.sql`; handlers `brand.inviteMember`, `brand.acceptInvite`, `brand.setMemberAccess`, `brand.revokeMember`; contracts; tests
- **Steps:**
  1. `inviteMember` (owner only): creates INVITED membership with random token (hash stored), expiry 7 days, entitlement `managers_max` check (`QUOTA_EXCEEDED`); returns invite link (share link domain) — no SMS sent by platform.
  2. `acceptInvite`: signed-in user with token; becomes MANAGER ACTIVE; `user_roles(BRAND_MEMBER)`.
  3. `setMemberAccess` (owner only): replace permission set per branch; rejects owner-only capabilities; rejects actor = target.
  4. `revokeMember`: status REVOKED; immediate effect (helpers read live rows).
- **Acceptance criteria:** expired/used token rejected; manager calling `setMemberAccess` → `FORBIDDEN_SCOPE`.
- **Tests:** pgTAP + Deno; AT-05 branch-scope isolation (manager of branch A cannot read branch B bookings — re-verified in M3).
- **DoD:** activity visible in brand activity log (M5-08) via audit.

### M2-08 — Media pipeline and brand portfolio commands
- **Depends on:** M2-04, M2-09, M1-04 · **Requirements:** FR-B09, FR-B11…B14, FR-D08, NFR-10, ADR-25 · **AT:** AT-07, AT-04 (link part) · **UI reference:** —
- **Files:** `supabase/functions/media-command/**`; migration `m2_08_media_commands.sql`; contracts `media.requestUpload|finalize|signedRead`, `portfolio.upsertItem|setServiceLinks|publish|hide`; tests
- **Steps:**
  1. `requestUpload`: owner type/id authorization (`MEDIA_MANAGE` for brands; self for user avatar), MIME/size declared ≤ config, creates `media_assets(UPLOADING)`, returns signed upload URLs for full + thumb paths (private bucket).
  2. `finalize`: Edge downloads object headers/first bytes; validates magic bytes (JPEG/WebP), byte size, dimensions ≤ 2048; computes SHA-256 `content_hash`; SQL marks READY or REJECTED.
  3. `portfolio.upsertItem` (DRAFT) with title/caption/category; `setServiceLinks` (branch_services of same brand only); `publish`: requires `rights_evidence` (`SELF_DECLARATION` with accepted RIGHTS_DECLARATION doc version, or agreement rights — M6-15), entitlement `portfolio_published_max` for new publishes only; copies full/thumbnail to a fresh opaque `publication_key` (ADR-25). Tie the key to the idempotent publish operation. Recheck rights and expected item version before exposing the paths. On interruption reconcile abandoned copies; on hide clear visibility and enqueue retryable deletion of the captured key in one transaction. Preserve private originals and separately authorized publications.
  4. `signedRead`: issues short-TTL signed URL after authorization.
- **Acceptance criteria:** a PNG renamed `.jpg` is rejected; publishing over quota returns `QUOTA_EXCEEDED` while existing published items stay; hiding removes the public object.
- **Tests:** Deno with real local storage: two items from different brands publish identical bytes, hide one, retry cleanup after republishing it, and verify both current generations still load while the withdrawn generation is removed. pgTAP for quota/rights checks.
- **DoD:** no EXIF location retained (Edge strips metadata or client compressor removes it — test with a GPS-tagged fixture).

### M2-09 — Plans, benefit bundles, subscriptions, grants: entitlement core
- **Depends on:** M2-01 · **Requirements:** FR-M01, FR-A08, FR-A16…A18, FR-A24, PRD §33.3, ADR-15 · **AT:** AT-43, AT-46 (P0 part), AT-62 · **UI reference:** —
- **Files:** migration `m2_09_entitlements.sql`; seed `supabase/seed/plans.sql`; pgTAP `plans/m2_09_entitlements.test.sql`
- **Steps:**
  1. Tables `pricing_plans`, `benefit_bundles`, `plan_entitlements`, `subscription_states`, `promotion_grants` (exclusion: no overlapping ACTIVE grants per target), `campaign_invites`, `campaign_invite_claims`, `campaign_attributions` (data dictionary §11).
  2. Seed: plan FREE → bundle `FREE v1` APPROVED (`portfolio 12, branches 2, managers 1, castings/month 2, insights BASIC`); plan PROFESSIONAL_PRO → bundle `PRO v1` **DRAFT** (`60, 5, 5, 10, EXTENDED_90D`) per OD-11.
  3. `command._effective_entitlement(brand_id) returns jsonb` per state-machines §E precedence, evaluating grant time windows with `now()`; `command._check_quota(brand_id, limit_key, current_count)` raises `QUOTA_EXCEEDED`.
  4. Views: `v_my_brand_entitlement` (owner/managers read), showing source (`FREE_BASE`, `TRIAL`, `PROMOTIONAL_GRANT`), limits, usage counts, expiry.
- **Acceptance criteria:** expired grant (expires_at in the past, status still ACTIVE) resolves to FREE without a job running; DRAFT bundle cannot be referenced by an ACTIVE grant (check constraint/trigger).
- **Tests:** precedence truth table; time-travel tests using explicit timestamps passed to an internal `_effective_entitlement_at(brand, at)` variant.
- **DoD:** `subscription_states` has no paid states reachable while flag OFF (trigger guard).

### M2-10 — Share links and attribution tokens
- **Depends on:** M2-05, M2-08, M1-04 · **Requirements:** FR-D07, FR-N05, FR-N06, FR-BO10, FR-BO11, ADR-21 · **AT:** AT-03, AT-18 (token part), AT-41 · **UI reference:** CL-13 share sheet
- **Files:** migration `m2_10_share_links.sql` (`share_links` + `command.share_create_link`, `command.share_resolve`); `supabase/functions/link-command/**`; contracts `share.createLink`, `share.resolve`, `attribution.touch`; tests
- **Steps:**
  1. Issue a random 128-bit-or-stronger URL-safe token for each published `BRAND` (`/b/{token}`) and `PORTFOLIO_ITEM` (`/l/{token}`). Extend the publish paths to provision the active link and backfill already-published targets. Include the current URL in the public brand/look projection so guests can share it. `share.createLink` allows the brand owner or `MEDIA_MANAGE` to rotate it; retire the item link on hide or rights withdrawal. M6 adds restricted model/casting targets.
  2. `share.resolve` (anon allowed): return `PUBLIC` and the target for a published brand or a rights-cleared published look of a published brand. Check current visibility on every resolution. Revoked, hidden or missing public targets return `NOT_FOUND` without details. Restricted model/casting targets fail closed until their access checks land in M6. Their contract returns `SIGN_IN_REQUIRED`, `NOT_ALLOWED`, or `AUTHORIZED` after the target-specific access check; expose target details only on success.
  3. `attribution.touch` (anon allowed, rate-limited): returns HMAC token per ADR-21 (`ATTRIBUTION_HMAC_KEY`), kinds `SHARE_LINK` (requires valid token) or `DISCOVERY`.
  4. `_shared/attribution.ts` verify function reused by `booking-command`.
- **Acceptance criteria:** tampered attribution token fails verification; resolving a paused brand returns NOT_FOUND-style access without brand details.
- **Tests:** Deno HMAC tests (expiry, tamper, wrong brand); exercise guest share and resolution for a published look, then rotation, hide, republish, rights withdrawal and brand pause. Withdrawn item tokens never regain access.
- **DoD:** link domain value read from env (`LINK_DOMAIN`), placeholder until OD-05.

### M2-11 — Arabic search and discovery filters
- **Depends on:** M2-02, M2-04 · **Requirements:** FR-D01, FR-D02, FR-D06, FR-D09, ADR-24 · **AT:** AT-01, AT-02 · **UI reference:** CL-06…CL-08
- **Files:** migration `m2_11_search.sql` (`search_documents`, refresh triggers, `public.search_catalog(...)` security-invoker function over public views); pgTAP `discovery/m2_11_search.test.sql`
- **Steps:**
  1. `search_documents(kind BRAND|SERVICE|LOOK, ref_id, brand_id, area_ids, category_ids, location_modes, min_price, text_norm, published bool)` refreshed by triggers on brand/branch/service/branch_service/portfolio changes.
  2. `search_catalog(q, kind, area_id, category_id, location_mode, price_min, price_max, limit ≤ 30, cursor)` — **no date/time filter** (FR-D06); ranking per ADR-24; only PUBLISHED data.
  3. Brand card fields: name, cover, area, price range from active branch_services, verified rating average **only if** `count ≥ review_min_sample_for_average` (rating data from M4-10; returns nulls until then), booking requirements (deposit/approval flags).
- **Acceptance criteria:** "مكياج عروسه" matches "مكياج عروسة"; paused brands never returned; no availability filter parameter exists.
- **Tests:** pgTAP with seeded Arabic variants (hamza, ta marbuta, ya), filter combinations, pagination cap.
- **DoD:** `EXPLAIN` uses trigram index for text queries (documented in test notes).

### M2-12 — Flutter: brand onboarding wizard
- **Depends on:** M1-11, M2-05, M2-06, M2-08 · **Requirements:** §4.2, FR-B01…B03, FR-B05, FR-B08, FR-C06 (teaser) · **AT:** AT-05, AT-06 · **UI reference:** AU-07 (visual), NS-03; business-and-plans §4 item 1
- **Files:** `lib/features/brand_onboarding/**`, `lib/core/media/` (shared image compressor), `test/core/media/`, tests `test/features/brand_onboarding/**`, `integration_test/business/brand_onboarding_test.dart`
- **Steps:**
  1. Steps: (1) type MUA/Center, (2) brand name + slug availability check + description, (3) logo/cover upload (implement the shared `core/media` compressor here: strip EXIF, full image ≤2048px and thumbnail ≤480px on the longest edge), (4) WhatsApp number, (5) primary location: area + address text (MUA) or first branch (Center; "add another branch" later), (6) first service: catalog item + price + duration + location modes + deposit + approval, resource rule auto-created ("you" as PERSON resource for MUA; one CHAIR for Center by default, editable), (7) cancellation/reschedule policy (templates with editable text), (8) preview + publish checklist; publish CTA.
  2. Draft persists server-side after step 2 (brand DRAFT) so the user can resume.
  3. Copy states publishing does **not** unlock Model Directory (link to trust status).
  4. After publish: success screen with "add an external booking now" CTA (M5-03) and "share your link" (M2-13).
- **Acceptance criteria:** a Center can finish with one branch and one service and appear in discovery; validation errors from `brand.publish` are mapped to the step to fix.
- **Tests:** compressor tests for dimensions, orientation and removal of GPS metadata; widget tests per step (valid/invalid/loading/error); integration test end-to-end on local stack.
- **DoD:** all states via `AsyncStateView`; no prototype demo bypass.

### M2-13 — Flutter: brand settings, policies, publish/pause, share link
- **Depends on:** M2-12, M2-10 · **Requirements:** FR-B01, FR-B08, FR-N05, FR-S05 · **AT:** AT-03, AT-05 · **UI reference:** BZ-08/09 More hub; NS-04
- **Files:** `lib/features/brand_settings/**`, `lib/features/share_links/**`, tests
- **Steps:** More hub (MUA/Center "المزيد"): identity edit, WhatsApp, policies (view active version; publish new version), brand state (publish/pause/resume), trust status card (read-only status + "request professional access" → M7-01), plan status entry (M2-19), team (M2-17), share link screen (copy, Android share sheet, optional QR rendering locally).
- **Acceptance criteria:** managers see only modules they have permission for; others show `RestrictedView`.
- **Tests:** widget tests incl. permission-denied; golden of More hub.
- **DoD:** slug read-only after publish (explained in UI).

### M2-14 — Flutter: branches and operating location
- **Depends on:** M2-12 · **Requirements:** FR-B02, FR-B03, FR-B06 · **AT:** AT-06 · **UI reference:** BZ-12; NS-05
- **Files:** `lib/features/branches/**`, tests
- **Steps:** list (Center: multiple with status; MUA: single operating location screen), create/edit (name, area, address, timezone fixed to Cairo display), weekly hours editor (multiple intervals/day), coverage zones editor (areas + travel fee + buffer) when home service is enabled, branch quota reached state (`QUOTA_EXCEEDED` → explain plan limit, existing branches unaffected).
- **Acceptance criteria:** overlapping hour intervals blocked client-side and server-side.
- **Tests:** widget tests; golden for branches list.
- **DoD:** Beauty Center tab "الفروع" uses this screen as root.

### M2-15 — Flutter: services catalog and per-branch configuration
- **Depends on:** M2-14 · **Requirements:** FR-B05, FR-B06, FR-B08, FR-BO14 · **AT:** AT-02, AT-06 · **UI reference:** BZ-06/07; NS-06
- **Files:** `lib/features/catalog/**`, tests
- **Steps:** catalog list by category; service editor; per-branch matrix (enable, price, duration, buffers, location modes, deposit mode/value, requires approval, hold policy, max quantity); resource rules editor (resource type + units per quantity); fields hidden/disabled per `SERVICES_MANAGE`/`PRICING_MANAGE`.
- **Acceptance criteria:** activating a branch service without a resource rule shows the server validation message inline.
- **Tests:** widget tests for permission variants.
- **DoD:** notice "changes do not affect existing bookings" shown on price edits.

### M2-16 — Flutter: resources and time blocks
- **Depends on:** M2-14 · **Requirements:** FR-B02, PRD §7.4 · **AT:** AT-11 (setup) · **UI reference:** BZ-04 block time; NS-06
- **Files:** `lib/features/resources/**`, tests
- **Steps:** resources list per branch (type, name, capacity units, active), create/edit with capacity-change conflict display; time blocks (branch-wide or per resource; date range; reason) with conflict list when overlapping confirmed bookings.
- **Acceptance criteria:** conflicts are displayed, never auto-resolved.
- **Tests:** widget tests.
- **DoD:** wording avoids implying staff shift management (PRD §7.4).

### M2-17 — Flutter: team and permissions
- **Depends on:** M2-07, M2-12 · **Requirements:** FR-B04 · **AT:** AT-05 · **UI reference:** BZ-13/14; NS-07
- **Files:** `lib/features/team/**`, tests
- **Steps:** members list with role/status/branches; invite flow (generates link to share manually via WhatsApp/share sheet); member detail with permission matrix grouped (Bookings, Deposits, Services, Pricing, Resources, Media, CRM, Reviews, Collaborations sub-permissions incl. `SIGN_COLLABORATION`) per branch; revoke; invitation statuses; quota reached.
- **Acceptance criteria:** owner-only; managers see `RestrictedView`.
- **Tests:** widget tests; golden.
- **DoD:** no SMS invite sending.

### M2-18 — Flutter: brand portfolio management
- **Depends on:** M2-08, M2-15 · **Requirements:** FR-B09, FR-B11…B14, FR-D08 · **AT:** AT-07, AT-04 · **UI reference:** BZ-15/16, CL-04/05 (preview); NS-08
- **Files:** `lib/features/portfolio_manage/**`, shared look preview under `lib/features/portfolio_view/widgets/`, tests
- **Steps:** grid (draft/published/hidden filters), upload (pick → compress → requestUpload → PUT → finalize, progress/failure/retry), item editor (title, caption, category, link services/branches), rights declaration (shows RIGHTS_DECLARATION doc, consent) before publish, publish/hide, quota bar (12/60) with over-limit state, preview as client (introduce a shared presentation widget for the linked/unlinked look CTA; M4-03 reuses it in the client detail screen). Video picker absent unless `PORTFOLIO_VIDEO` flag (P1).
- **Acceptance criteria:** unlinked item preview shows "عرض الخدمات" CTA, never "احجزي".
- **Tests:** widget tests for upload states; exercise the M2-12 compressor in the upload flow.
- **DoD:** uploads resumable after app background (retry from intent store).

### M2-19 — Flutter: plan and grant status (business)
- **Depends on:** M2-09, M2-12 · **Requirements:** FR-M01, FR-A16…A18, PD-21 · **AT:** AT-43, AT-46 (P0), AT-62 · **UI reference:** SB-02/03 (visual), NS-09; gap G-10
- **Files:** `lib/features/plans/**`, tests
- **Steps:** current entitlement source (Free / promotional grant with expiry and days left / trial if ever started), limits vs usage table (portfolio, branches, managers, castings this month, insights level), post-expiry explanation ("data stays; only new over-limit actions are blocked; no automatic charge"). No price list as final, no purchase/upgrade button while `PAID_SUBSCRIPTIONS` OFF; no simulated receipts.
- **Acceptance criteria:** with flag OFF there is no route to any purchase UI (test).
- **Tests:** widget tests for Free, active grant, expired grant.
- **DoD:** copy reviewed against PRD §33.3 rules.

### M2-20 — CMS / editorial tables and public home content
- **Depends on:** M2-04 · **Requirements:** FR-A13, FR-D09, FR-D11 (P1 data only) · **AT:** AT-58 (schema), AT-04 · **UI reference:** —
- **Files:** migration `m2_20_cms.sql`; pgTAP `cms/m2_20_cms.test.sql`
- **Steps:** tables `editorial_collections`, `editorial_items` (data dictionary §11); `v_public_home_content` returning PUBLISHED hero/banners (+ collections only when flag `editorial_collections_rail` on), categories, and items resolved to public portfolio/brand data, filtered by area scope.
- **Acceptance criteria:** unpublished or `rights_verified=false` content never appears.
- **Tests:** pgTAP allow/deny and flag behaviour.
- **DoD:** admin publishing commands come in M9-07.
