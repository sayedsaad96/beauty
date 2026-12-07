# M1 — Identity, Command Framework & Platform Core

Goal: secure sign-in (Phone OTP for app, email + TOTP for admin), the Edge→SQL command pipeline with idempotency/audit/outbox, reference data, flags, the Flutter core client, design-system components, role-aware shells.

---

### M1-01 — Reference data, legal documents, app config, feature flags
- **Depends on:** M0-07 · **Requirements:** FR-D01, FR-B06, FR-A21, NFR-15, ADR-23, ADR-30 · **AT:** AT-58 (flags part) · **UI reference:** —
- **Files:** migration `m1_01_reference_config.sql`; `supabase/seed/areas_egypt.sql`; `supabase/seed/config_defaults.sql`; pgTAP `core/m1_01_reference_config.test.sql`
- **Steps:**
  1. Tables `areas`, `service_categories`, `legal_documents`, `app_config`, `feature_flags`, `eligibility_policies` exactly as data dictionary §2 (with RLS enabled).
  2. Views `v_public_areas`, `v_public_categories`, `v_public_legal_documents` (published only), `v_public_flags` (client-visible keys), `v_public_config` (client-visible keys) — `security_invoker`, granted to `anon, authenticated`, over dedicated publishable-only projection tables with SELECT and RLS for those roles; direct projection reads are equally safe. Maintain projections atomically with source publication, updates and withdrawal (ADR-22).
  3. Seed all Egyptian governorates and the cities/districts of Cairo, Giza, Alexandria (synthetic-safe public geography), base categories (زفاف وعرائس، سواريه وخطوبة، تصوير تحريري، شعر وتصفيف، عناية بالبشرة — from the prototype), `app_config` defaults from data dictionary, flags: `PAID_SUBSCRIPTIONS=false (BILLING_GATED)`, `MARKETPLACE_COMMISSION=false`, `PORTFOLIO_VIDEO=false (P1)`, `editorial_collections_rail=false (P1)`, `first_casting_review_required=true locked` (enforces first/high-risk review; does not require review of every casting), `collaborations_enabled=true`, `model_registration_enabled=true` per environment; `eligibility_policies` v1 = `{"min_registration_age":18,"contract_age_rule":"UNRESOLVED_18_20_BLOCKED"}` status `APPROVED` with legal_ref `OD-01 pending`.
  4. Draft legal documents (TERMS, PRIVACY, CONTENT_POLICY, COLLABORATION_TERMS, HOME_VISIT_SAFETY, RIGHTS_DECLARATION) v1 with body "مسودة — بانتظار المراجعة القانونية (OD-07)" status `PUBLISHED` **only in local/staging seed**.
- **Acceptance criteria:** anon can read public views; anon cannot read raw `feature_flags`/`app_config`; locked flag row has `locked_reason`.
- **Tests (pgTAP):** grants/RLS allow+deny; area name normalization uniqueness; seed counts.
- **DoD:** prod seed excludes draft legal texts (separate seed fragment documented).

### M1-02 — Profiles and identity tables
- **Depends on:** M1-01 · **Requirements:** §3.2, FR-S08, FR-RT07, FR-A02, ADR-34 · **AT:** AT-49 (identity part) · **UI reference:** —
- **Files:** migration `m1_02_identity.sql`; pgTAP `identity/m1_02_identity.test.sql`
- **Steps:**
  1. Tables `profiles`, `user_roles`, `user_consents`, `account_restrictions`, `user_blocks`, `engagement_preferences`, `private.push_devices` per data dictionary §3.
  2. Trigger on `auth.users` insert → create `profiles` (copy `phone` to `phone_e164`, `account_status='ACTIVE'`) and `engagement_preferences` defaults; trigger on phone change keeps `phone_e164` in sync.
  3. Helpers `auth_uid()`, `auth_is_active()` (security model §2).
  4. RLS: own-row select on all; `profiles` update limited by column grant to `display_name`, `avatar_media_id`; `notifications` not here.
  5. View `v_my_capabilities` returning `{is_client:true, brand_memberships:[], is_model:false, is_admin:false}` shape (extended in M2-01, M6-01) — `security_invoker`.
- **Acceptance criteria:** sign-up via test OTP creates profile; user A cannot select user B's rows in any of these tables.
- **Tests (pgTAP):** trigger behaviour; RLS allow/deny for two users; column-level update denial for `account_status`.
- **DoD:** no policy uses `raw_user_meta_data`.

### M1-03 — Command framework in SQL (idempotency, audit, outbox, rate limits, errors)
- **Depends on:** M0-07 · **Requirements:** FR-A04, NFR-06, Design §7.3, §13, ADR-17, ADR-26, ADR-33 · **AT:** AT-50 (idempotency part), AT-42 (audit part) · **UI reference:** —
- **Files:** migration `m1_03_command_framework.sql`; pgTAP `core/m1_03_command_framework.test.sql`
- **Steps:**
  1. `private.command_idempotency`, `private.outbox_events`, `private.rate_limit_buckets`, `public.audit_events` (append-only: trigger raising on UPDATE/DELETE; no grants except admin read policy added in M1-05).
  2. Functions in `command` (definer, `search_path=''`): `_idempotency_begin(actor, command, key, fingerprint) returns jsonb` (returns stored response or null; raises `VALIDATION_ERROR/IDEMPOTENCY_KEY_REUSED` on fingerprint mismatch), `_idempotency_end(actor, command, key, response)`, `_audit(request_id, actor, actor_kind, action, target_type, target_id, reason_code, reason_text, before, after) returns uuid`, `_outbox(event_type, aggregate_type, aggregate_id, payload, available_at default now())`, `_rate_limit(bucket_key, window_seconds, max) ` (raises `RATE_LIMITED`), `_require_version(table, id, expected)`.
  3. A demo command `command.system_ping(p_request jsonb)`, deriving actor from verified transaction-local context using all helpers (kept for Edge integration tests).
  4. Revoke PUBLIC EXECUTE and grant `edge_command` EXECUTE only on explicit command entry points; internal helpers are not directly callable by that role.
- **Acceptance criteria:** replaying `system_ping` with same key returns identical response without a second audit row; same key + different payload → `IDEMPOTENCY_KEY_REUSED`.
- **Tests (pgTAP):** the above; audit UPDATE/DELETE rejected; `authenticated` cannot execute `command.*`.
- **DoD:** helpers documented with SQL comments (`comment on function`).

### M1-04 — Edge command gateway
- **Depends on:** M0-08, M0-09, M1-03 · **Requirements:** ADR-17, ADR-33, Design §13 security invariant · **AT:** AT-50 (replay part), AT-57 (no secret in client) · **UI reference:** —
- **Files:** `supabase/functions/_shared/{auth.ts,db.ts,validate.ts,ratelimit.ts,idempotency.ts,command.ts,flags.ts}`, `supabase/functions/_template/` (copied by tasks that create new functions), `supabase/functions/system-command/index.ts` (ping), tests `supabase/functions/system-command/tests/ping.test.ts`, contracts `contracts/commands/system.ping.*.json`
- **Steps:**
  1. `auth.ts`: verify `Authorization: Bearer` JWT with Supabase JWKS / `auth.getUser`; derive `{actorId, aal, verifiedMfaTime, isAnon}` from verified token/session evidence; reject invalid or expired tokens and fail closed when required assurance or recent MFA evidence is absent.
  2. `db.ts`: pooled `postgres` client from `EDGE_COMMAND_DB_URL` (local: role `edge_command` login enabled in a local-only seed); `callCommand(name, verifiedContext, request)` opens a transaction, sets verified context transaction-locally and calls the command on the same checked-out connection; commit/rollback clears it. Use ADR-17's distinct authenticated, allowlisted anonymous, verified provider and authenticated system-job principal kinds; scope each entry point and never promote non-user contexts to user/MFA authority. Never trust body identity or session-scoped settings. Map raised `P0001` failures after rollback. Commit normal SQL returns, including an ADR-33 committed business error, before delivering the envelope.
  3. `command.ts` pipeline: CORS → request id → auth → JSON Schema validate (`/contracts`) → rate limit (Edge pre-check for anon) → SQL call → envelope; logs without PII.
  4. `_template/index.ts` routes `{command}` to `handlers/<command>.ts`.
- **Acceptance criteria:** calling `system.ping` with a valid user JWT returns `state:"OK"`; without JWT → `UNAUTHENTICATED`; schema violation → `VALIDATION_ERROR`; replay → same `audit_event_id`.
- **Tests (Deno, against local stack):** the four cases above + timeout-then-retry returns stored result; test missing/forged context denial, allowlisted anonymous access versus user-command denial, principal-kind isolation, and pooled connection reuse after commit and rollback without identity leakage. Admin-specific aal1/aal2, revoked staff and recent-MFA tests belong to M1-14 after staff tables and ops commands exist.
- **DoD:** `EDGE_COMMAND_DB_URL` only in Edge env; documented in `supabase/README.md`.

### M1-05 — Admin staff tables and admin authorization helpers
- **Depends on:** M1-03 · **Requirements:** FR-A19, FR-A10, FR-A04, ADR-19 · **AT:** AT-57 · **UI reference:** —
- **Files:** migration `m1_05_admin_staff.sql`; pgTAP `admin/m1_05_admin_staff.test.sql`
- **Steps:**
  1. Tables `admin_staff_memberships`, `admin_permission_grants` (data dictionary §11).
  2. `auth_admin_can(permission)` for direct RLS: requires verified `auth.jwt()->>'aal' = 'aal2'`, active membership, and either role `OWNER_SUPERADMIN` (implicit all) or a matching grant. `TRUST_SAFETY` default grants: `MODERATION_DECIDE`, `CASTING_REVIEW`, `ACCOUNT_RESTRICT`, `AUDIT_READ`, `RECOVERY_REVIEW`. Never `GRANTS_MANAGE`, `INVITES_MANAGE`, `CMS_PUBLISH`, `FLAGS_MANAGE`, `STAFF_MANAGE`.
  3. Policy: `audit_events` select requires `auth_admin_can('AUDIT_READ')`. Command authorization uses a separate internal helper reading verified transaction-local context per ADR-17 and rechecks live membership/grants; do not rely on `auth.jwt()` on the pooled connection.
  4. View `v_admin_me` (role, permissions, aal) for the admin SPA.
  5. Seed (local only): one owner + one trust-safety synthetic staff user with email/password.
- **Acceptance criteria:** with `aal1` JWT the helper returns false even for the owner.
- **Tests (pgTAP):** aal1 vs aal2, revoked membership, trust-safety denied `GRANTS_MANAGE`.
- **DoD:** P1 roles absent from the enum.

### M1-06 — Phone OTP via Send-SMS hook with abuse controls
- **Depends on:** M1-04 · **Requirements:** NFR-07, NFR-14, PD-22, DOC-32 · **AT:** AT-42 (rate limit part) · **UI reference:** —
- **Files:** `supabase/functions/auth-sms-hook/index.ts`, `supabase/functions/_shared/adapters/sms/**` (interface, log-only provider, and approved provider adapter), `supabase/config.toml` (hook), tests `auth-sms-hook/tests/hook.test.ts`, `docs/implementation/runbooks/otp-provider.md`
- **Steps:**
  1. Verify hook signature (Supabase standard webhook secret).
  2. Reject numbers not starting with `+20` and not 13 chars; apply quotas `otp_max_per_phone_per_hour`, `otp_max_per_device_per_day` (device = hashed user-agent/IP key provided by Supabase hook payload where available).
  3. Adapter interface `send(phone, message)`; `LogOnlyProvider` is limited to synthetic non-production tests and logs masked phone + code to local logs only; an unconfigured real provider throws `PROVIDER_NOT_CONFIGURED`. After OD-03 approval, implement the selected provider adapter, secret configuration and delivery/error handling; exercise it on staging using a controlled provider-owned test line and synthetic test identity, and record dated delivery evidence before G3. If the test uses any real personal data, OD-04 approval is required first.
  4. Arabic OTP message template from config.
  5. Runbook: how to add the real provider (OD-03), cost alert setup.
- **Acceptance criteria:** foreign numbers rejected; 6th request in an hour rejected; real-data environments refuse `LogOnlyProvider`; approved provider delivery and failure paths verified in staging before G3.
- **Tests (Deno):** signature failure, prefix rule, quota, env guard; provider contract and staging delivery evidence after approval.
- **DoD:** no OTP codes in logs outside local.

### M1-07 — `account-command`: profile, consents, deletion request, push devices
- **Depends on:** M1-02, M1-04 · **Requirements:** §4.1 step 3, NFR-15, FR-N01, Design §11.4 · **AT:** AT-40 (device part) · **UI reference:** AU-06
- **Files:** migration `m1_07_account_commands.sql` (functions `command.account_update_profile`, `account_accept_consents`, `account_request_deletion`, `account_register_push_device`, `account_unregister_push_device`); `supabase/functions/account-command/**`; contracts `account.*`; tests pgTAP + Deno
- **Steps:**
  1. `updateProfile`: display_name 2–60 chars, trimmed.
  2. `acceptConsents`: list of `{consent_type, legal_document_id}`; doc must be PUBLISHED latest version; writes `user_consents`; `ADULT_DECLARATION` stores timestamp.
  3. `requestDeletion`: sets `account_status='DELETION_PENDING'`, outbox event; actual processing is M10-07.
  4. Push register: Edge encrypts token with `PUSH_TOKEN_KEY` (AES-GCM), computes SHA-256 fingerprint; SQL upserts by fingerprint, re-binding to the current user and revoking others with the same fingerprint.
- **Acceptance criteria:** consents for an outdated document version rejected with `VALIDATION_ERROR`; token stored only as ciphertext.
- **Tests:** pgTAP for SQL rules; Deno for encryption and the end-to-end call.
- **DoD:** contracts + fixtures added.

### M1-08 — Flutter core: Supabase client, CommandClient, errors, time, formatting
- **Depends on:** M0-05, M0-09, M0-11 · **Requirements:** ADR-20, ADR-27, ADR-32, ADR-33, FR-BO09 · **AT:** AT-17 (formatting part), AT-50 (client retry part) · **UI reference:** —
- **Files:** `lib/core/supabase/supabase_provider.dart`, `lib/core/command/{command_client.dart,command_envelope.dart,command_error.dart,idempotency_store.dart}`, `lib/core/time/{cairo_time.dart,date_formatters.dart}`, `lib/core/format/{money.dart,phone.dart}`, `lib/core/result.dart`, tests under `test/core/**`
- **Steps:**
  1. Initialize Supabase with publishable key; expose providers for client, auth state stream.
  2. `CommandClient.send(command, payload, {aggregateId, expectedVersion, idempotencyKey})`: generates `request_id`; persists idempotency key per *intent id* in secure storage until a terminal response; retries `retryable` errors with exponential backoff (max 3) using the same key; maps errors to typed `CommandError(code, messageKey)`.
  3. Time: initialize `timezone` data; helpers convert UTC → branch timezone (`Africa/Cairo` default) and format with `intl ar_EG`.
  4. Money (`ج.م`, Arabic-Indic digits), phone normalization to E.164 `+20` accepting both digit sets.
- **Acceptance criteria:** fixture-driven tests parse every response/error fixture from `/contracts`.
- **Tests:** unit tests: retry uses same key; non-retryable not retried; DST fixtures (Egypt DST start/end dates of the current year: times before/after transitions render correctly); phone normalization cases (`01012345678`, `٠١٠١٢٣٤٥٦٧٨`, `+201012345678`).
- **DoD:** no direct `http` calls outside `CommandClient`.

### M1-09 — Flutter design-system components
- **Depends on:** M0-11 · **Requirements:** NFR-08, NFR-13, design-system.md §5 · **AT:** — (enables all UI ATs) · **UI reference:** `DesignSystem.tsx` components; design-system-extraction §5
- **Files:** `lib/design_system/components/**` (one file per component group in design-system.md §5), `lib/design_system/patterns/async_state_view.dart`, `test/design_system/components/**` (widget + golden), `lib/design_system/catalog/catalog_screen.dart` (dev-flavor only)
- **Steps:**
  1. Implement every component in design-system.md §5 with the listed variants/states; status pills take the Dart enum and read labels from ARB.
  2. `AsyncStateView<T>` covering loading/data/empty/error/offline/authExpired/forbidden/notFound — the standard wrapper for all screens (gap G-02: never fall back to other data).
  3. Semantics: every icon-only button requires `semanticLabel`; toasts call `SemanticsService.announce`.
  4. Dev-only catalog screen (registered only in `main_dev.dart`).
- **Acceptance criteria:** goldens for each component in RTL at text scale 1.0 and 2.0 without overflow; tap targets ≥ 48dp asserted with `meetsGuideline(androidTapTargetGuideline)`; `labeledTapTargetGuideline` passes.
- **Tests:** widget + golden + accessibility guideline tests per component.
- **DoD:** catalog not reachable in staging/prod builds.

### M1-10 — Flutter authentication & onboarding entry
- **Depends on:** M1-07, M1-08, M1-09 · **Requirements:** §4.1, PD-05, NFR-04, NFR-07, NFR-15 · **AT:** AT-01 (guest browse precondition), AT-42 · **UI reference:** AU-01 Splash, AU-02 Welcome, AU-04 Phone, AU-05 OTP, AU-06 Client profile; NS-01
- **Files:** `lib/features/auth/**`, `lib/features/onboarding/**`, `lib/features/legal/**`, tests `test/features/auth/**`, `integration_test/auth/otp_sign_in_test.dart`
- **Prerequisite (hosted, before step 2):** on the hosted development project enable the Phone provider and register synthetic Supabase test phone numbers with fixed codes. The Send SMS hook stays disabled and `LogOnly` refuses hosted requests until OD-03 is resolved (M1-06, `runbooks/otp-provider.md`). Record the test numbers only in the private ops record, never in the repo.
- **Steps:**
  1. Splash (arch motif, foil wordmark, reduced-motion aware) → Welcome: "browse as guest" (default) / "sign in or create account".
  2. Phone screen (`PhoneField`, +20) → OTP screen (6 digits per Supabase; resend timer; errors: invalid number, send failed, wrong code, expired, too many attempts/lockout from `RATE_LIMITED`).
  3. After first sign-in: name (client profile, required) + Terms/Privacy acceptance (legal doc viewer, `account.acceptConsents`, required). Nothing else is asked at this point (NFR-04).
  4. `returnTo` parameter: when sign-in was triggered from a booking or save, return to that route (draft restored by M4-05).
  5. Existing users skip onboarding; sign out in account menu.
  6. Do not show role cards with "demo" bypass (prototype tooling).
- **Acceptance criteria:** guest can reach Home without account; test OTP number signs in on emulator; consents recorded with document versions.
- **Tests:** widget tests per state (each OTP error); integration test against the isolated hosted test target (ADR-29) with a test OTP number.
- **DoD:** no PII printed in debug logs.

### M1-11 — Router, role-aware shells and membership-based role switcher
- **Depends on:** M1-10 · **Requirements:** §3.2, §3.3, FR-N06, ADR-20, ADR-34 · **AT:** AT-22 (route gating part), AT-41 · **UI reference:** `App.tsx` bottom navs; AU-22 role switcher; AU-19/20/21 restricted; NS-02; gap G-01
- **Files:** `lib/app/router/{routes.dart,guards.dart,shells/*.dart}`, `lib/features/role_switch/**`, `lib/features/account/presentation/account_hub_screen.dart`, tests `test/app/router/**`
- **Steps:**
  1. Shells: Guest/Client (اكتشفي، بحث، حجوزاتي، المحفوظات، حسابي), Makeup Artist (نظرة عامة، التقويم، المعرض، التعاونات، المزيد), Beauty Center (نظرة عامة، التقويم، الفروع، التعاونات، المزيد), Model (الفرص، طلباتي، أعمالي، تعاوناتي، ملفي). Tabs show placeholders until their feature tasks land.
  2. Capability provider reads `v_my_capabilities`; role switcher lists only returned capabilities; "add a professional role" opens brand onboarding (M2-12) or model onboarding (M7-07).
  3. Guards: model/casting/collab routes require model or trusted-brand capability, else `RestrictedView` (sign-in variant for guests). Guards are UX only.
  4. Android back: pop nested stack → go to first tab → system exit (`PopScope`).
  5. Account hub (AU-10) without prototype-only rows.
- **Acceptance criteria:** a client-only user never sees business/model shells in the switcher; deep-linking to `/models/x` as client shows restricted view.
- **Tests:** router tests for each guard; widget tests of switcher with different capability payloads.
- **DoD:** active experience persisted locally only.

### M1-12 — Feature flags and config consumption (Edge + Flutter)
- **Depends on:** M1-01, M1-04, M1-08 · **Requirements:** FR-A21, ADR-30 · **AT:** AT-58 (flag part) · **UI reference:** —
- **Files:** `supabase/functions/_shared/flags.ts`, SQL function `command._flag_enabled(key)` (migration `m1_12_flags_fn.sql`), `lib/core/flags/feature_flags.dart`, tests
- **Steps:** server-side `_flag_enabled` used by commands (`FEATURE_DISABLED` error); Flutter reads `v_public_flags`/`v_public_config` at startup and on resume (cached, TTL 10 min) for UX only.
- **Acceptance criteria:** toggling a flag in DB changes command behaviour without app release.
- **Tests:** pgTAP for `_flag_enabled`; Flutter unit test for cache/refresh.
- **DoD:** flags never used as authorization.

### M1-13 — Admin authentication (email + password + TOTP, aal2)
- **Depends on:** M0-10, M1-05 · **Requirements:** FR-A10, FR-A19, FR-A25, ADR-19 · **AT:** AT-57 · **UI reference:** AD-01 Login, AD-02 MFA, AD-03 403, AD-04 Session expired; NS-35; gap G-03
- **Files:** `admin/src/features/auth/**`, `admin/src/app/AuthGuard.tsx`, `admin/src/lib/supabase.ts`, tests `admin/src/features/auth/*.test.tsx`, `admin/e2e/login-mfa.spec.ts`
- **Steps:**
  1. Login with email/password (no prefill, no role picker). Error and lockout states.
  2. First login without a TOTP factor → enrollment (QR + verify) → `aal2`. Subsequent logins → challenge.
  3. Guard: `aal2` + `v_admin_me` active, else 403 page (generic message + request id; no table names).
  4. Idle timeout 30 min with 2-minute warning; step-up re-challenge helper `requireRecentMfa(5 min)` for sensitive actions.
  5. Lost device: documented owner-assisted reset (factor unenroll by owner via `admin.manageStaff`, audited).
- **Acceptance criteria:** wrong TOTP rejected; aal1 session cannot load any admin route data.
- **Tests:** Vitest for guard logic; Playwright against local stack with seeded staff and a TOTP secret.
- **DoD:** no service keys in bundle (M0-12 scan).

### M1-14 — `ops-command` gateway and staff management (P0 roles only)
- **Depends on:** M1-04, M1-05, M1-13 · **Requirements:** FR-A19, FR-A04, FR-A12 (no impersonation) · **AT:** AT-57 · **UI reference:** AD-24 Staff (P0-reduced); gap G-04
- **Files:** `supabase/functions/ops-command/**` (requires aal2 + staff check before SQL), migration `m1_14_admin_manage_staff.sql` (`command.admin_manage_staff`), `admin/src/features/staff/**`, tests
- **Steps:** commands `admin.manageStaff` {invite (creates auth user invite by email), setRole (OWNER only, cannot demote last owner), grantPermission/revokePermission (TRUST_SAFETY allowed set only), suspend, resetMfa}; every action audited with reason; Edge and SQL enforce verified aal2, current permission and recent MFA for sensitive actions using ADR-17 context; UI table of staff with MFA status, role, permissions.
- **Acceptance criteria:** TRUST_SAFETY cannot call `manageStaff`; last owner cannot be removed.
- **Tests:** pgTAP + Deno + Vitest/Playwright happy path; Edge-to-SQL tests for aal1 denial, aal2 success, revoked staff, missing/forged context, expired recent MFA and pooled connection isolation after commit/rollback.
- **DoD:** no impersonation or password reset endpoint exists.

### M1-15 — Safety core tables (reports, moderation cases)
- **Depends on:** M1-02, M1-03 · **Requirements:** FR-A01, FR-A02, FR-S08, FR-CL22 · **AT:** AT-35 (schema part) · **UI reference:** —
- **Files:** migration `m1_15_safety_core.sql`; pgTAP `safety/m1_15_safety_core.test.sql`
- **Steps:** tables `content_reports`, `moderation_cases` (data dictionary §10); `v_my_reports`, `v_my_moderation_decisions`; RLS (reporter sees own report status only; admins via `auth_admin_can`).
- **Acceptance criteria:** reporter cannot see other reporters or internal notes.
- **Tests:** RLS allow/deny.
- **DoD:** severity and category enums per data dictionary.
