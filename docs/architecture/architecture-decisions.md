# Architecture Decision Records — ADR-16 onward

ADR-01…ADR-11 live in Design v1.6 §30 and ADR-12…ADR-15 in Design v1.6 §41. This file continues the **same single ledger** (Design §41: "Do not create an additional competing ADR ledger"). These ADRs are technical decisions within the Tech Lead's remit; none changes a product, legal or commercial decision.

Status values: **Accepted** (binding for implementation), **Accepted-provisional** (binding until the linked open decision closes).

---

## ADR-16 — Repository layout (single repo)

**Status:** Accepted
**Context:** The workspace holds a default Flutter scaffold at the root. V1 needs an Android app, Supabase backend, and a separate admin web app.
**Decision:**

```text
/                       Flutter Android app (kept at root; existing scaffold)
  lib/                  app code (see ADR-20)
  test/                 unit + widget + golden tests
  integration_test/     Flutter E2E against local Supabase
  android/              Android host (only platform built in V1)
/supabase               Supabase CLI project
  config.toml
  migrations/           timestamped SQL migrations (supabase migration new)
  seed.sql              synthetic seed only
  tests/database/       pgTAP tests on the isolated hosted test target
  tests/concurrency/    Deno race tests against local Postgres
  functions/            Edge Functions (Deno/TypeScript)
    _shared/            auth, db, errors, idempotency, rate-limit, adapters
/admin                  Admin web SPA (ADR-18)
/contracts              Command JSON Schemas + fixtures shared by Edge, Flutter, Admin tests
/tool                   scripts: ci/, dev/, codegen/
/docs                   all documentation (this folder)
```

`web/`, `linux/`, `macos/`, `windows/` platform folders are removed (Android-only V1, PD-01). `ios/` is kept untouched for the future but never built in CI.
**Consequences:** One version history for schema, functions, app and admin; migrations and app changes can land atomically.

## ADR-17 — Command execution path (Edge → private SQL)

**Status:** Accepted
**Context:** Design §11, §13 require domain commands through Edge Functions with atomic SQL, no public privileged RPC, no `service_role` in clients.
**Decision:**
1. Domain tables live in `public` with RLS on; `anon`/`authenticated` receive only the `SELECT` grants listed in `security-model.md`. **No `INSERT/UPDATE/DELETE` grants** on command-governed tables.
2. Internal tables (outbox, idempotency, audit raw, verification evidence, webhook inbox, rate-limit buckets) live in schema `private`, never exposed through the Data API.
3. Command functions live in schema `command` (not exposed), are `SECURITY DEFINER`, set `search_path = ''` (fully qualified names), and `EXECUTE` is revoked from `PUBLIC`; only explicit entry points grant EXECUTE to `edge_command`, while internal helpers remain ungranted to that role.
4. Edge Functions verify the user JWT (Supabase Auth `getUser`/JWKS), derive actor, aal and MFA authentication time from the verified JWT/session, validate input and rate-limit. On the pooled `edge_command` connection, begin an explicit transaction, set this verified context transaction-locally, and call `command.<name>(request jsonb)` on that same connection. SQL fails closed on missing/malformed context; identity never comes from the request body or session-scoped pooled state. Commit/rollback clears context. Direct Data API RLS uses verified `auth.uid()` / `auth.jwt()` instead. The trusted Edge service alone holds the DB credential: it establishes a typed principal per transaction. Authenticated principals contain only verified user claims; an explicitly anonymous principal has no actor or aal and is accepted only by allowlisted guest entry points (including `booking.preview` and `attribution.touch`). Provider principals are set only after provider signature verification; system principals only after the relevant internal job/cron authentication. Each entry point checks its allowed principal kind and scope; anonymous, provider and system contexts never impersonate users or satisfy user/MFA checks. No request body can select or elevate principal kind. Missing or inconsistent context fails closed. Test contexts may be installed only by the local trusted harness, never by a client-facing endpoint.
5. Every command function: (a) re-checks actor status/membership/permission inside the transaction, (b) handles idempotency (`private.command_idempotency`), (c) checks `expected_version`, (d) writes domain rows, `audit_events`, and `private.outbox_events` in the same transaction, (e) returns the Design §13 response envelope.
6. A small set of simple, owner-scoped writes that carry no business invariant (e.g., marking a notification read) may use RLS `UPDATE` with column-limited grants; each is listed explicitly in `security-model.md`.
**Rejected:** PostgREST RPC with `SECURITY DEFINER` in `public` (callable directly from APK/browser, violates Design §11.4); `service_role` in Edge for user commands (bypasses RLS and loses actor context).

## ADR-18 — Admin web stack

**Status:** Accepted
**Decision:** React + TypeScript + Vite + Tailwind CSS SPA in `/admin`, React Router, TanStack Query, `@supabase/supabase-js` with publishable key only, Vitest + Testing Library + Playwright. Arabic RTL first. Deployed separately from the APK as static assets behind the access controls in ADR-19.
**Why:** The Figma admin prototype is React + Tailwind (direct visual reuse); TypeScript contract types are shared with Edge Functions; desktop data tables are mature in this ecosystem.
**Rejected:** Flutter Web (weaker dense desktop tables, larger bundle, no visual reuse of the admin prototype).

## ADR-19 — Admin authentication and authorization

**Status:** Accepted-provisional (hosting/allowlist: OD-19)
**Decision:**
- Admin staff authenticate with email + password and **mandatory TOTP MFA** (Supabase Auth MFA). Every admin RLS policy requires verified `auth.jwt()->>'aal' = 'aal2'`; every `ops-command` requires `aal2` from the verified transaction-local context in ADR-17. Both require an active `admin_staff_memberships` row; permissions come from `admin_permission_grants`, never from JWT metadata.
- P0 roles: `OWNER_SUPERADMIN`, `TRUST_SAFETY` only (FR-A19).
- Network allowlist / access proxy in front of the admin origin (mechanism per OD-19).
- Session idle timeout 30 minutes; re-authentication (fresh MFA challenge within 5 minutes) for destructive or sensitive actions (grant, restrict, recovery approval, sensitive data reveal).
- No impersonation endpoint exists (FR-A12).

## ADR-20 — Flutter application architecture

**Status:** Accepted
**Decision:**
- State management: Riverpod (code generation optional, consistent per feature). Navigation: `go_router` with role-aware shells (one `StatefulShellRoute` per experience: Client/Guest, Business, Model) and redirect guards that only control UX — authorization is always server-side.
- Feature-first folders: `lib/features/<feature>/{data,domain,presentation}`; shared code in `lib/core/` (env, Supabase client, `CommandClient`, error mapping, time, l10n, analytics) and `lib/design_system/` (tokens + components from Figma).
- Reads: Supabase Dart client against RLS-protected views (`v_*`). Writes: `CommandClient` → Edge Function, with idempotency key generated per user intent and persisted until a terminal response.
- Models: immutable classes with JSON (de)serialization (`freezed` + `json_serializable`), enums mirroring canonical enums with an `unknown` fallback for forward compatibility.
- Images: cached network images with thumbnails first; uploads compressed on device (ADR-25).
- Flavors: `dev`, `staging`, `prod` via `--dart-define-from-file=env/<flavor>.json` (no secrets; publishable key and URLs only).

## ADR-21 — Attribution across OTP (booking origin evidence)

**Status:** Accepted
**Decision:** When the app opens a brand share link or a discovery entry point, it calls `attribution.touch` (Edge, anonymous allowed, rate-limited). Edge returns an `attribution_token` = HMAC-SHA256 signed payload `{brand_id, kind: SHARE_LINK|DISCOVERY, share_link_id?, campaign?, issued_at, expires_at}` (TTL from `app_config.attribution_ttl_days`). The app stores the latest token per brand with the booking draft. `booking.request` validates signature, brand and TTL server-side and derives `booking_origin` per `state-machines.md` §B. A missing/invalid token never fails the booking; it yields `UNKNOWN` with confidence `NONE`, as specified in state-machines §B.1. The app never sends `booking_origin`.

## ADR-22 — Read models and guest access

**Status:** Accepted
**Decision:** Guests read `security_invoker` views granted to `anon` over dedicated RLS-protected projection tables containing only publishable rows and columns: `v_public_brands`, `v_public_branches`, `v_public_services`, `v_public_portfolio`, `v_public_service_reviews`, `v_public_home_content`. Grant `anon` and `authenticated` SELECT on the safe projections, including direct Data API reads, while retaining raw-table restrictions. Each migration that introduces a public surface owns its backing projection, transactional maintenance, and tests for unauthenticated reads after publication, restriction and withdrawal. Trusted triggers or commands update or delete all affected projections atomically in the source transaction, including unpublish, restrictions and rights withdrawal; readers see committed snapshots. Private columns (phones other than public WhatsApp, home addresses, CRM, model data) never enter projections. Availability is computed by `booking.preview` (Edge → read-only SQL) and never exposed as a raw table.

## ADR-23 — Location model without maps

**Status:** Accepted
**Decision:** Admin-managed `areas` (governorate → city → district) seeded for Egypt. Branch address = free text + `area_id`. Coverage zones = set of `area_id` + travel fee + travel buffer. Client home bookings select a district; the detailed address is collected at booking and revealed per FR-S11. No map SDK, geocoding, or GPS tracking in V1 (NFR-14, FR-S11 "avoid continuous location").

## ADR-24 — Arabic search

**Status:** Accepted
**Decision:** SQL function `public.ar_normalize(text)` (strip tashkeel/tatweel, unify أ/إ/آ→ا, ى→ي, ة→ه, ؤ→و, ئ→ي, Arabic-Indic digits→Latin, lowercase Latin), `pg_trgm` GIN index on a maintained `search_documents` row per published brand/service. Ranking: exact normalized prefix > trigram similarity > recency; no paid ranking (FR-M04 is P1 and must be labeled).

## ADR-25 — Media pipeline (images P0, video P1)

**Status:** Accepted
**Decision:** The app compresses each image on device to a full rendition (longest edge ≤ 2048 px) and a thumbnail (≤ 480 px), JPEG/WebP. `media.requestUpload` (Edge) checks quota/entitlement and returns signed upload URLs into the private bucket path `private-media/{owner_type}/{owner_id}/{asset_id}/…`. `media.finalize` (Edge) re-validates object size, MIME by magic bytes and dimensions, then records `media_assets`. Each authorized publication gets a fresh random `publication_key` for its full and thumbnail objects at `public-portfolio/{publication_key}/{rendition}.webp`. Keep the content hash as asset metadata. On hide or rights withdrawal, remove the published paths from reads and enqueue deletion of the exact generation in the same SQL transaction. Apply short cache-control; cleanup retries use the captured key, including after a republish. Model media and verification artifacts are never copied to a public bucket. Video upload is rejected unless flag `PORTFOLIO_VIDEO` is on (P1).

## ADR-26 — Events, notifications and jobs

**Status:** Accepted
**Decision:** Commands write `private.outbox_events` in-transaction. `pg_cron` (every minute) calls Edge `jobs-dispatch`, which reads due outbox rows through `command.claim_outbox_batch` (`FOR UPDATE SKIP LOCKED`), fans out to handlers (in-app notification insert, FCM HTTP v1 push, reminders, review-window openings), and marks them done with attempt counts and a dead-letter state after N failures. Every handler is idempotent on `event_id`. Supabase Queues (pgmq) may replace the polling claim later without changing the outbox contract. Realtime is enabled only for the user's own `notifications` rows (badge updates).

## ADR-27 — Time handling

**Status:** Accepted
**Decision:** All instants `timestamptz` (UTC). Branches carry `timezone text not null default 'Africa/Cairo'` (IANA). Working hours are local wall-clock times interpreted with the branch timezone inside SQL; slots are generated in SQL and returned as UTC instants plus the branch timezone name. Flutter renders with the `timezone` database in the **branch** timezone, not the device timezone. DST fixtures for Egypt are mandatory tests (FR-BO09, AT-17).

## ADR-28 — Testing strategy and AT tagging

**Status:** Accepted
**Decision:** Four layers per Design §17: pgTAP (constraints, RLS, transitions), Deno race tests (concurrency), Deno Edge integration tests (JWT, idempotency, webhooks, flags), Flutter unit/widget/golden/integration tests, plus Admin Vitest/Playwright. Every test that evidences an acceptance test carries the tag `AT-xx` in its name (e.g., `test('AT-10 two confirms on capacity-1 resource → one wins')`). M0-13 inventories source tags and enforces required case/layer results from the test runners. G4/G5 require passing staging evidence for the relevant build and provider mode.

## ADR-29 — Environments, configuration and secrets

**Status:** Accepted-provisional (OD-03, OD-04, OD-18)
**Decision:** Connect the `dev` clients directly to the hosted Supabase project. Use an isolated hosted test project or branch with synthetic data for migration replay, pgTAP, Edge integration, and race tests. Keep `staging` and `prod` as separate projects with separate keys. CI applies reviewed migrations to staging and production through `supabase db push` after the tests pass. Flutter and Admin receive only the project URL and publishable key per environment. Store `EDGE_COMMAND_DB_URL`, `ATTRIBUTION_HMAC_KEY`, `PUSH_TOKEN_KEY`, `FCM_SERVICE_ACCOUNT`, provider keys, and webhook secrets in deployment secrets.

## ADR-30 — Feature flags and tunable configuration

**Status:** Accepted
**Decision:** `feature_flags` (key, environment, enabled, `locked_reason` for safety-critical, updated_by/at) evaluated server-side in commands; a public view exposes non-sensitive flags to clients for UX only. `app_config` holds tunable parameters (TTLs, windows, quotas, rate limits) with type, default, and audit. P1 features default OFF. Safety-critical flags (e.g., first-casting review) are `locked` and cannot be toggled from the admin UI (FR-A21).

## ADR-31 — Observability

**Status:** Accepted-provisional (OD-16)
**Decision:** `request_id` generated by clients, propagated through Edge to SQL and stored on `audit_events`/`booking_events`. Structured JSON logs in Edge without phone numbers, addresses, names or face data (phones masked to last 2 digits). Health views (`v_admin_health_*`) over outbox lag, dead letters, cron runs, OTP hook failures, confirmation conflict counts. Crash reporting SDK integrated behind a flag with PII scrubbing, enabled after OD-16.

## ADR-32 — Localization

**Status:** Accepted
**Decision:** V1 ships Arabic (`ar-EG`) only, RTL everywhere, all strings in ARB files (`lib/l10n/app_ar.arb`) — no hard-coded UI strings. Numbers/dates/prices formatted with `intl` for `ar_EG` (Arabic-Indic digits, matching Figma). Phone input accepts both digit sets and normalizes to E.164 `+20…`. An English ARB may exist for developer QA only and is not user-selectable in prod.

## ADR-33 — Command error and idempotency contract

**Status:** Accepted
**Decision:** Request/response envelopes exactly as Design §13 (`command`, `request_id`, `idempotency_key`, `aggregate_id`, `expected_version`, `payload` → `{request_id, entity_id, state, version, next_action, audit_event_id}` or `{error:{code,message_key,retryable}, next_action?}`). Error codes are the Design §13 list plus `NOT_FOUND`, `ILLEGAL_TRANSITION`, `QUOTA_EXCEEDED`, `FEATURE_DISABLED`, `CONFIRMATION_BLOCKED`, `VERSION_CONFLICT`. Idempotency: unique `(actor_id, command, idempotency_key)` + request fingerprint; replays return the stored response; same key with a different fingerprint → `VALIDATION_ERROR` (`IDEMPOTENCY_KEY_REUSED`). For late manual verification, commit the receipt, expiry, audit/outbox and idempotency response in SQL before Edge returns `HOLD_EXPIRED` with `retryable:false` and `next_action:"REBOOK_OR_REFUND"`. An identical retry returns that stored outcome. The Flutter `CommandClient` retries only `retryable` errors with the same key.

## ADR-34 — Identity, multiple roles, active context

**Status:** Accepted
**Decision:** One `auth.users` row per phone. `profiles` 1:1. Capabilities derive from server rows only: `client_profiles` (implicit for any signed-in user), `brand_memberships`, `model_profiles`, `admin_staff_memberships`. The Android role switcher stores the **active experience** locally for UX; it grants nothing. Every command re-derives authority from the database (PRD §3.2).
