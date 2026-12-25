# Security, Privacy & Authorization Model

Implements PRD §3.3, §10, §16.3, NFR-03/07/15/16 and Design §11.4, §14, §39.2. Used as the specification for RLS migrations and for the RLS/Storage/Edge test suites (AT-22, AT-49, AT-57).

## 1. Principals

| Principal | How identified | Notes |
|---|---|---|
| `anon` | no JWT / anon key | Published read models per ADR-22, `booking.preview`, `share.resolve` and `attribution.touch` |
| Authenticated user | Supabase JWT (`aal1`), phone OTP | Client capability is implicit for every active profile |
| Brand member | `brand_memberships.status = ACTIVE` + `branch_permissions` | checked in SQL helper `auth_brand_can(brand_id, branch_id, permission)` |
| Model | `model_profiles` row with `status = ACTIVE` | |
| Admin staff | JWT `aal = aal2` + `admin_staff_memberships.status = ACTIVE` + `admin_permission_grants` | helper `auth_admin_can(permission)` |
| `edge_command` | DB role used by Edge only | EXECUTE on explicitly granted command entry points only; no direct table grants |
| Provider callbacks | HMAC/signature per provider | land in `private.webhook_inbox` first |

**Never** used for authorization: `raw_user_meta_data`, `user_metadata`, client-supplied role, `user_roles` alone, deep-link possession.

## 2. SQL helper functions (non-exposed schema `authz`, `SECURITY DEFINER`, `STABLE`, pinned `search_path`)

- `auth_uid()` → `auth.uid()`
- `auth_is_active()` → profile `account_status = 'ACTIVE'` and no active `ACCOUNT` restriction
- `auth_brand_role(brand_id)` → `OWNER` | `MANAGER` | null
- `auth_brand_can(brand_id, branch_id, permission)` → owner: true for all; manager: matching `branch_permissions` row (`branch_id` exact or null = all)
- `auth_brand_trusted(brand_id)` → `brands.trust_status = 'ACTIVE'` and no `MODEL_DIRECTORY` restriction
- `auth_is_model()`; `auth_agreement_party(agreement_id)` → `MODEL` | `BRAND` | null
- `auth_admin_can(permission)` → aal2 + active staff + permission grant

These helpers read membership tables directly; grant schema usage and EXECUTE only to roles requiring them for RLS, revoke PUBLIC EXECUTE, and test each logic branch. No privileged definer exists in exposed `public`; `authz` is not a Data API exposed schema. Grant `anon` or `authenticated` USAGE only if their actual policies call a helper, and EXECUTE only on those specific helpers. Schema-qualified policy calls must be tested as each role, as must denial of direct RPC exposure; non-exposure does not substitute for least-privilege SQL grants. Direct RLS uses verified `auth.uid()` / `auth.jwt()`; commands use the typed transaction-local Edge context in ADR-17 and fail closed on missing or inconsistent context. Authenticated commands recheck live membership and permission and enforce aal2 and verified recent MFA time when required; allowlisted anonymous, verified provider and authenticated system-job principals have distinct scopes and never inherit a user identity or MFA assurance.

## 3. Brand permission matrix (FR-B04, Design §4.2, §22)

| Capability | Owner | Manager (default) | Delegable to manager |
|---|---|---|---|
| View bookings/calendar of assigned branches | ✓ | ✓ (`BOOKINGS_VIEW`) | — |
| Confirm/reject/reschedule/cancel/complete/no-show | ✓ | ✓ (`BOOKINGS_MANAGE`) for assigned branches | — |
| Create manual booking | ✓ | ✓ (`MANUAL_BOOKING_CREATE`) | — |
| Verify deposits / record refunds | ✓ | ✗ | `DEPOSITS_VERIFY` |
| Edit services catalog / per-branch availability | ✓ | ✗ | `SERVICES_MANAGE` |
| Change prices / deposit settings | ✓ | ✗ | `PRICING_MANAGE` |
| Manage resources & time blocks | ✓ | ✗ | `RESOURCES_MANAGE` |
| Upload/publish portfolio media | ✓ | ✗ | `MEDIA_MANAGE` |
| View CRM records / see customer phone | ✓ | ✗ | `CRM_VIEW` / `CRM_CONTACT_VIEW` |
| Reply to reviews | ✓ | ✗ | `REVIEWS_REPLY` |
| Model Directory / Open Calls | ✓ (if trusted) | ✗ | `COLLAB_DIRECTORY_VIEW` |
| Create/publish castings, manage applications | ✓ | ✗ | `COLLAB_CASTING_WRITE` |
| Sign/confirm agreements | ✓ (verified phone) | ✗ | `SIGN_COLLABORATION` |
| Mark/acknowledge collaboration payments | ✓ | ✗ | `COLLAB_FINANCE_ACK` |
| See model contact after consent | ✓ | ✗ | `COLLAB_CONTACT_VIEW` |
| Invite/revoke members, set permissions | ✓ | never | — |
| Brand settings, publish/pause, policies, slug | ✓ | never | — |
| Ownership transfer | Admin-mediated recovery only (FR-A06) | never | — |

A manager can never grant a permission they do not hold, and never modify their own permissions (`brand.setMemberAccess` rejects `actor = target`).

## 4. RLS matrix (summary; exact policies per migration task)

`S` = SELECT allowed under condition; writes are via `command.*` unless "W" listed.

| Table / view | anon | Client (self) | Brand member | Model | Admin (aal2) |
|---|---|---|---|---|---|
| `v_public_brands/branches/services/portfolio/reviews`, `areas`, `service_categories`, published `legal_documents`, `v_public_home_content` | S | S | S | S | S |
| `profiles` | — | S own; W `display_name`,`avatar_media_id` | — (names only via booking views) | — | S (`AUDIT_READ`) |
| `brands`, `branches`, `services`, `branch_services`, `policies`, `coverage_zones`, `branch_working_hours` (raw) | — | — | S own brand | — | S |
| `resources`, `time_blocks`, `resource_capacity_rules` | — | — | S own brand (branch-scoped) | — | S |
| `resource_reservations` | — | — | S via `v_brand_calendar` (branch-scoped) | — | S |
| `service_bookings`, `booking_items`, `booking_deposits`, `booking_events` | — | S own (`client_user_id`) | S branch-scoped `BOOKINGS_VIEW` | — | S (reason-logged view) |
| `booking_private_details` | — | S own | S only if `BOOKINGS_MANAGE` on branch **and** status ∈ {CONFIRMED, COMPLETED} | — | `SENSITIVE_REVEAL` via command only |
| `brand_customers`, `customer_consents`, `brand_customer_notes` | — | — | S `CRM_VIEW` (phone column masked unless `CRM_CONTACT_VIEW`; manager limited to branch-linked customers) | — | `SENSITIVE_REVEAL` via command only |
| `model_profiles`, `model_portfolio_items`, `model_open_calls` | — | — | S via `v_model_directory` iff `auth_brand_trusted` + `COLLAB_DIRECTORY_VIEW`, quota-limited | S own | S (no DOB) |
| `castings` | — | — | S own brand | S via `v_model_castings` (published, approved if review required; INVITE_ONLY also requires own invitation) | S |
| `casting_applications` | — | — | S own brand's castings | S own | S |
| `collaboration_sessions` | — | — | S own | S if party to an agreement in it (no other models' data) | S |
| `collaboration_agreements`, `agreement_*`, `collaboration_deliverables`, `agreement_fulfillments`, `agreement_disputes`, `phone_share_consents` | — | — | S own brand with relevant permission | S **only own agreement** | S (`MODERATION_DECIDE` with reason) |
| `verification_checks` | — | — | — | S own (status columns only) | S status only; no media |
| `service_reviews`, `service_review_responses` | S published via view | S own | S own brand | — | S |
| `collaboration_reviews` | — | — | S own (published or own submissions) | S own | S |
| `user_saves`, `engagement_preferences`, `notifications` (W `read_at`), `user_blocks`, `user_consents` | — | S own | — | S own | S (no marketing export) |
| `content_reports` | — | S own (status) | S own | S own | S |
| `moderation_cases`, `admin_*`, `campaign_*`, `promotion_grants`, `benefit_bundles` (drafts), `feature_flags` (raw), `app_config` (raw) | — | — | grants for own brand only (`promotion_grants`, `subscription_states`) | — | S/W via `ops-command` |
| `audit_events` (append-only store) | — | — | — | — | AAL2 with `AUDIT_READ` can search the minimized projection |
| P1 flag-gated (`cms_schedule_reviews`, `fee_ledger`, `fee_ledger_disputes`, `paid_subscription_receipts`, `featured_placements`, `promoted_castings`, `loyalty_offers`, `loyalty_offer_redemptions`, `brand_follows`, `marketing_campaigns`, `marketing_campaign_deliveries`, `referral_codes`, `referral_claims`, `p1_admin_role_capabilities`, `admin_action_requests`, `crm_import_batches`, `crm_account_link_requests`) | — (except `v_p1_editorial_collections` / `v_p1_featured_placements` when flags ON) | own (`brand_follows` via `v_my_brand_follows`) | own brand (`fee_ledger` via `v_my_fee_ledger`) | — | Edge commands only (all flags default OFF) |
| `private.*` | — | — | — | — | — (Edge only) |

Every UPDATE policy has both `USING` and `WITH CHECK`. Views use `security_invoker = true`. Public views read dedicated publishable-only projection tables with SELECT and RLS for anon and authenticated; direct reads expose the same safe data. Raw source access remains restricted. Source mutations synchronously maintain all affected projections in the same transaction, including removal on unpublish, restriction or rights withdrawal; reads see committed snapshots. Test direct tables and views, visibility transitions, rollback and concurrent read/commit. `pg_graphql` is disabled or its schema not exposed (DOC-35). Realtime publication contains only `notifications`.

## 5. Storage buckets

| Bucket | Public? | Path convention | Read policy | Write |
|---|---|---|---|---|
| `public-portfolio` | public | `{publication_key}/{rendition}.webp` (random key per publication generation; no personal identifiers) | anyone | Edge only on publish; delete withdrawn generation by its exact key |
| `public-platform` | public | `cms/{content_hash}.webp`, brand logos/covers `brand/{content_hash}.webp` | anyone | Edge only |
| `private-media` | private | `{owner_type}/{owner_id}/{asset_id}/{full|thumb}.webp` | signed URL issued by Edge after authorization (TTL `signed_url_ttl_seconds`) | signed upload URL from `media.requestUpload` |
| `model-media` | private | `{model_user_id}/{asset_id}/…` | owner; trusted brands via signed URLs from directory/agreement context | signed upload URL |
| Verification artifacts | **not stored** | provider-hosted; only `evidence_ref` kept | — | — |

No storage path contains phone numbers, names or emails. Selfies never enter any bucket (FR-V02).

## 6. Rate limits & abuse controls (values in `app_config`)

| Surface | Limit key | Enforcement |
|---|---|---|
| OTP send | per phone/hour, per device/day; Egypt `+20` only | Send-SMS hook + Supabase Auth limits (DOC-32) |
| `booking.preview` anon | per IP/device per minute | Edge rate limiter (`private.rate_limit_buckets`) |
| `booking.request` | per user per day | SQL |
| Model Directory views/searches | per brand per day | SQL in `v_model_directory` access function |
| Invites / applications / reports | per actor per day | SQL |
| Verification attempts | per user per day | SQL |
| Admin login | Supabase Auth + proxy | — |

## 7. Secrets & keys

Only the **publishable** key and project URL ship in the APK/admin bundle. Edge secrets: `EDGE_COMMAND_DB_URL`, `ATTRIBUTION_HMAC_KEY`, `PUSH_TOKEN_KEY`, `FCM_SERVICE_ACCOUNT_JSON`, `SMS_PROVIDER_*`, `VERIFICATION_PROVIDER_*`, `WEBHOOK_SECRET_*`. Rotation procedure documented in M11. CI fails if `service_role`, `sb_secret_`, private keys or `EDGE_COMMAND_DB_URL` patterns appear in `lib/`, `admin/src/`, `android/` or build outputs (FR-A25).

## 8. PII handling

| Data | Rule |
|---|---|
| Phone numbers | Shown only to: self; brand with `CRM_CONTACT_VIEW` for its customers; collaboration counterpart after that party's consent. Logs mask to last 2 digits. Never in analytics. |
| Home address | `booking_private_details`; revealed per FR-S11; deleted/blanked by retention job after policy period (OD-07). |
| Date of birth | `private.model_birthdates`; never returned to any client; only eligibility state is exposed. |
| Face/selfie | never stored by the platform (provider-hosted); never shown to admins or brands. |
| CRM notes | non-sensitive only (UI guidance + 500-char cap); erasure via `crm.eraseCustomer`. |
| Analytics | `retention_event_facts` with salted actor hash, role, brand id, coarse props only. |

## 9. Threat model (top risks → controls → tests)

| Threat | Control | Test |
|---|---|---|
| Cross-tenant read (brand A reads brand B CRM/bookings) | RLS helpers, composite FKs | pgTAP RLS matrix (AT-49), Edge IDOR tests |
| Client/Guest reaches model data via deep link or API | no anon/client grants on model tables; directory view requires trust; links resolve through Edge with auth check | AT-22, AT-41 |
| Model sees other models' fees/contacts in same session | agreement-level RLS; session view exposes only shared fields | AT-26, AT-27 |
| Double booking under concurrency | exclusion constraint + locked peak-capacity check + idempotency | AT-10, AT-11, AT-12 race tests |
| Forged verification result | server-verified provider callbacks, signature + replay protection, no client boolean | AT-36 |
| Forged deposit/payment claims | role-separated events (sender marks, receiver confirms) | AT-13, AT-28 |
| Privilege escalation via `SECURITY DEFINER` | definers only in non-exposed schemas, restricted schema usage and EXECUTE, pinned `search_path`, verified transaction-local actor/aal and live authorization re-check | pgTAP privilege tests |
| Admin account takeover | MFA aal2, allowlist, re-auth for sensitive actions, audit | AT-57 |
| Self-grant / unlimited promo extension | Owner-only commands, actor ≠ beneficiary check, overlap exclusion, audit | AT-60 |
| Secret leakage in APK/admin | CI secret scan of sources and built artifacts | M0/M11 CI checks |
| Scraping of directory/portfolio | quotas, pagination caps, signed URLs with short TTL | AT-22 |
| SMS pumping | prefix restriction, quotas, cost alerts | Edge tests + monitoring |
