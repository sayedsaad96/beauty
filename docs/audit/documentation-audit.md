# Documentation Audit — PRD v1.4 / Design v1.6 / Commerce Roadmap

**Audit date:** 20 Nov 2026
**Auditor role:** Senior Software Architect / Tech Lead
**Documents audited:**

| Doc | File | Authority (per PRD §30) |
|---|---|---|
| PRD v1.4 | `docs/Beauty_Marketplace_PRD_v1.4_IMPLEMENTATION_READY.md` | Functional source of truth: scope, FR, canonical enums, AT IDs |
| Design v1.6 | `docs/Beauty_Services_Marketplace_Design_v1.6_CANONICAL_ADMIN.md` | Architecture source of truth: Supabase boundaries, data model, command contracts |
| Commerce Roadmap | `docs/Beauty_Commerce_Post_V1_Roadmap.md` | Future only; nothing in it is V1 scope |
| Figma Make prototype | `docs/design/figma-make-source/` (downloaded) | Visual/UX reference only (built against PRD v1.3 / Design v1.5) |

## 1. Summary

- **Traceability is intact.** A mechanical check found 141 numbered FRs (130 P0, 11 P1), every one mapped to at least one of the 63 ATs in PRD §18, no AT referencing an undefined FR, and no duplicate FR definitions.
- **No approved product decision was changed.** All corrections below are clarifications of ambiguous text, alignment of the Design doc to the PRD (which wins on functional matters), or completion of implementation-level details the docs explicitly left to the Tech Lead ("يضبطها ERD/DDL لاحقًا", Design §12).
- **Legal/commercial open items stay open.** They are consolidated in `docs/audit/open-decisions-and-blockers.md` with the safe default behaviour the software must have until each is decided.
- **Corrections were applied** to the PRD as §36 "Errata v1.4.1" and to the Design doc as §42 "Errata v1.6.1", plus one-line inline notes at the affected paragraphs. File names were kept so existing cross-references stay valid.
- The canonical data dictionary, state machines and security model that Design §25.4 requires "before SQL" did not exist; they are now in `docs/architecture/`.

Severity: **Critical** = would produce wrong/unsafe behaviour or block implementation; **High** = an agent would have to guess; **Medium** = inconsistency with a clear winner; **Low** = editorial.

## 2. Findings and resolutions

### 2.1 Contradictions between documents

| ID | Severity | Finding | Evidence | Resolution (applied) |
|---|---|---|---|---|
| DOC-01 | Medium | Discovery filters differ. PRD lists service type, location, in-branch/home, price **only**; Design adds "verified ratings" as a filter. | PRD FR-D06; Design §5.1 | PRD wins. V1 filters = PRD list. Sorting may consider verified rating only when the sample threshold is met; no rating filter. Design §5.1 annotated. |
| DOC-02 | High | Editorial Collections priority conflict: PRD FR-D11 (client-facing Collections) is **P1**, while FR-A13 CMS (P0) manages "editorial collections" and Design §31.1 puts Collections in the home flow. | PRD FR-D11, FR-A13; Design §5.1, §31.1 | P0 = CMS infrastructure (`editorial_collections`, `editorial_items`) + home banners + categories in Android. Client-facing Collections rail = P1, rendered only when flag `editorial_collections_rail` is on **and** the collection has licensed, published items. AT-04 P1 part covers it. |
| DOC-03 | High | Customer import: PRD FR-C06 (P0) allows "importing authorized operational data manually"; Design §31.2 says bulk CSV import is P1. | PRD FR-C06; Design §31.2 | P0 = manual one-by-one customer and booking entry. Bulk CSV/file import = P1 (no FR change, Design priority applies to the bulk mechanism). |
| DOC-04 | Medium | Design §34 sets numeric Go/No-Go thresholds (Qualified Booking Conversion ≥10%, Weekly Brand Return ≥60–70%), while PRD §17.2/§31.3 forbid numeric success targets before Beta data. | Design §34; PRD §17.2, §31.3 | Commercial numbers are pilot hypotheses, not release gates. Only technical quality gates (0 double booking, 0 privacy leak, crash-free target) are release gates (see `docs/implementation/milestones-and-release-gates.md`). Design §34 annotated. |
| DOC-05 | High | `booking_origin` is stored in two places: on `service_bookings` (Design §12.1) and on `booking_source_attributions` (Design §32.1). | Design §12.1, §32.1 | `service_bookings.booking_origin` is the canonical, server-set, immutable column. `booking_source_attributions` holds touch details only (first/last touch, referrer, campaign, confidence, policy version, `commission_eligible`). |
| DOC-06 | Medium | `customer_relationship` is both a column on `service_bookings` and a table `customer_relationship_snapshots`. | Design §12 Attribution row, §12.1 | Column on `service_bookings` (snapshot at creation). The separate table is dropped from V1. |
| DOC-07 | Medium | PRD §16.2 table list omits Model tables that Design §12 defines (`model_profiles`, `model_portfolio_items`, `model_open_calls`) and several support tables (`outbox_events`, `webhook_inbox`, `rights_evidence`, `fulfillment_events`, `attribution_policy_versions`). | PRD §16.2; Design §12 | Design §12 names are canonical. Full list in `docs/architecture/data-dictionary.md`. |
| DOC-08 | Low | Client bottom navigation: Design §5.1 proposes 4 tabs (Explore, Favorites, My bookings, Account); Figma has 5 (adds Search). Model tabs: Design §21.4 lists 4, Figma has 5 (adds Portfolio). | Design §5.1, §21.4; Figma `App.tsx` | Design labels these as "مقترح" (proposed). Figma's 5-tab layouts are adopted; no functional change. |

### 2.2 Unclear workflows (an agent would have to guess)

| ID | Severity | Finding | Resolution |
|---|---|---|---|
| DOC-09 | Critical | No command is named for `AWAITING_DEPOSIT → CONFIRMED`. Design §7.4 says the server re-checks receipt, hold and capacity before `CONFIRMED`, but `booking.depositEvent` only records events. | When an authorized business actor records `VERIFIED_MANUALLY` through `booking.depositEvent`, the same transaction runs the confirmation core (consume the active hold, write `CONFIRMED_BOOKING` reservations, set `CONFIRMED`). If the hold has expired, the deposit event is recorded, the booking moves to `EXPIRED`, and the response is `HOLD_EXPIRED` (PRD FR-BO04 paragraph, AT-13). |
| DOC-10 | Critical | Transition tables for every status field are required before SQL (Design §25.4 item 2) but do not exist. | Written in `docs/architecture/state-machines.md`: actor, guard, side effect on capacity, events. Transitions not stated in the docs are marked **[proposed default]** and listed for Product Owner confirmation; they do not change any approved rule. |
| DOC-11 | High | What happens to a `REQUESTED` booking the business never answers, or to `AWAITING_DEPOSIT` when the hold lapses, is not stated. | Both move to `EXPIRED` (an existing canonical status) after configurable TTLs (`booking_request_ttl`, `hold_ttl`). Expiry is evaluated lazily under lock in every command and by `pg_cron` for cleanup only (PRD FR-BO03/FR-BO04). TTL values are tunable pilot parameters (PRD §22). |
| DOC-12 | High | Direct invitations (FR-CL05) and Rebook Collaboration (FR-RT02) have no Casting, but the data model hangs Sessions off Castings. | Every collaboration has a Casting. Direct invitations and rebooks create a Casting with `visibility = INVITE_ONLY`, which follows the same trust gate and first-Casting review (FR-S10). This keeps one Session/Agreement model. |
| DOC-13 | High | First-Casting review keeps the casting in `DRAFT` (Design §13 `casting.publish`), but the UI and admin queue need to know it is under review. | Review state lives in a `moderation_cases` row (category `FIRST_CASTING_REVIEW`). A derived read field `casting_review_state` (`NOT_REQUIRED`, `PENDING`, `CHANGES_REQUESTED`, `APPROVED`, `REJECTED`) is exposed. `casting_status` stays canonical. |
| DOC-14 | High | Guest booking flow: PRD §7.1 step 4 and FR-BO11 require booking context and attribution to survive OTP with a TTL, but no mechanism is specified. | The booking draft is kept on the device with a TTL. Attribution is carried by a server-signed, short-lived `attribution_token` (HMAC, brand-bound) issued when a share link or discovery entry point is opened; `booking.request` validates it server-side. No anonymous accounts are created. See ADR-21. |
| DOC-15 | High | Rules for deriving `booking_origin` and `customer_relationship` are not spelled out. | Rule table in `docs/architecture/state-machines.md` §B. Commission stays OFF (P1), so any ambiguity defaults to `UNKNOWN` and `commission_eligible = false`. |
| DOC-16 | Medium | Reschedule by a Client "under policy": whether it needs business approval is unspecified. | **[proposed default]** Client may self-reschedule atomically only inside the brand's policy window and only if the original booking did not require approval; otherwise the Client cancels or contacts the brand. The business can always reschedule. Product Owner to confirm (OD-17). |
| DOC-17 | Medium | `USER`-targeted promotional grants are P0 (FR-A16), but no role-appropriate USER benefit is defined (Client vouchers depend on P1 loyalty). | Schema supports `USER` targets; Admin UI disables USER grants until an approved, role-appropriate benefit bundle exists. No benefit is invented. |
| DOC-18 | Medium | External CRM customer ↔ platform account linking (FR-C02) has no flow. | V1 never merges automatically. In-app bookings create/attach a brand customer record from the verified Client account; manual records stay separate. A consent-based merge flow is P1. This satisfies FR-C02 as written. |
| DOC-19 | Medium | Brand trust (FR-S05) has no enum and no activation rule. | `brand_trust_status`: `NOT_REQUESTED`, `AUTO_CHECKS_PENDING`, `PENDING_REVIEW`, `ACTIVE`, `RESTRICTED`, `REVOKED` **[proposed implementation enum]**. Automatic checklist from PRD §4.2 step 6; any risk signal routes to `PENDING_REVIEW`; Admin can restrict. Thresholds are configuration. |
| DOC-20 | Medium | Age eligibility: the docs block confirmation for 18–20 pending legal advice but do not define behaviour for 21+. | Egyptian civil majority is 21; the open question in the docs concerns only 18–20 (PRD FR-S01, PD-11). Software: declared age ≥21 → age criterion satisfied (other gates still apply); 18–20 → `PENDING_REVIEW` and confirmation returns `ELIGIBILITY_PENDING` until an owner-approved, versioned `eligibility_policy` says otherwise. No final age is hard-coded. |

### 2.3 Database inconsistencies and gaps

| ID | Severity | Finding | Resolution |
|---|---|---|---|
| DOC-21 | High | `resource_capacity_rules` (PRD) vs "branch_services define resource allocation rules" (Design §6.4) — two descriptions of one concept. | One table `resource_capacity_rules`: per `branch_service`, which resource type/pool and how many units per booked quantity, with prep/travel buffers. |
| DOC-22 | High | Where `deposit_status` lives is not stated (`booking_deposits` exists but `service_bookings` has no deposit columns). | `booking_deposits` is the 1:1 deposit record (amount snapshot, `deposit_status`, instructions snapshot); every change also writes a `booking_events` row. |
| DOC-23 | High | Tables required by P0 FRs are missing from both docs: idempotency store, rate-limit buckets, user blocks (FR-CL22/FR-S08), phone-share consents (FR-CL11), brand ownership recovery requests (FR-A06), versioned benefit bundles (FR-A16 `benefit_bundle_id`), areas/districts reference data (FR-D01/FR-B06), service categories, share links (FR-N05), review responses (FR-R04), app config/tunable parameters (hold TTL, review windows), eligibility policy versions, legal document versions for consents. | Added with canonical names in `docs/architecture/data-dictionary.md`, each tagged **[added v1.4.1]**. |
| DOC-24 | Medium | Enums the docs reference but never enumerate: verification result, moderation case status, content report status, grant status, invite status, subscription state, CMS status, casting visibility, notification category/channel. | Defined in the data dictionary as **[proposed implementation enum]**. PRD canonical enums (§7.2, §9.7, FR-S04) are copied verbatim and must not be changed. |
| DOC-25 | Medium | Portfolio ownership: Design has both `portfolio_items` (brand) and `model_portfolio_items`; PRD FR-B10 says the model portfolio is separate in ownership but shares media handling. | Shared `media_assets`; separate `portfolio_items` (brand, publishable) and `model_portfolio_items` (private to model + authorized professionals). Separate tables keep RLS simple and make accidental public exposure of model media structurally impossible. |

### 2.4 Architectural issues

| ID | Severity | Finding | Resolution |
|---|---|---|---|
| DOC-26 | Critical | How Edge Functions execute privileged SQL is described only loosely ("pooled connection with a restricted server role"). | ADR-17: command functions live in schema `command` (not exposed through the Data API), `SECURITY DEFINER`, `search_path` pinned, `EXECUTE` granted only to role `edge_command`. Edge connects with a dedicated secret connection string via the pooler, sets trusted principal and assurance context transaction-locally on the same connection (ADR-17), and SQL rechecks current membership and permission. |
| DOC-27 | High | Admin authentication method is unspecified (app users use Phone OTP). | ADR-19: Admin staff sign in with email + password + mandatory TOTP MFA (Supabase Auth MFA, `aal2` required in RLS and Edge), active `admin_staff_memberships` row, and network allowlist in front of the admin site. SSO is P1. |
| DOC-28 | High | Admin web technology is unspecified. | ADR-18: React + TypeScript + Vite + Tailwind SPA, separate deployable. Rationale: matches the Figma admin prototype (React/Tailwind), shares TypeScript contract types with Edge Functions, and suits data-heavy desktop tables. |
| DOC-29 | High | Android App Links need an HTTPS domain hosting `assetlinks.json` and a redirect for devices without the app (FR-N05), while PD-04 makes any landing page optional. | A "link domain" serving only `/.well-known/assetlinks.json` and redirects (Play Store for Android; a static, non-profile "Android only" notice otherwise) is technically required for FR-D07/FR-N05. It is not a public profile or marketplace. The domain itself is an owner decision (OD-05). The iOS waitlist remains optional and unapproved. |
| DOC-30 | Medium | Location model: coverage zones and search by area are required, but no geodata approach is chosen; NFR-14 flags maps cost. | ADR-23: V1 uses an admin-managed `areas` hierarchy (governorate → city → district). Branches pick an area; coverage zones are lists of areas with a travel fee. No map SDK or geocoding in V1. |
| DOC-31 | Medium | Supabase project region vs Egyptian PDPL cross-border transfer is not addressed. | Added as legal blocker OD-04 for any environment holding real personal data. Synthetic data only until decided. |

### 2.5 Security risks

| ID | Severity | Risk | Mitigation (now in `docs/architecture/security-model.md`) |
|---|---|---|---|
| DOC-32 | Critical | SMS pumping / OTP cost abuse (NFR-14). | Egypt-only phone prefix, Supabase Auth rate limits, per-number and per-device quotas in the Send-SMS hook, cost alerts. |
| DOC-33 | High | Published portfolio images in a public bucket can stay cached after rights are withdrawn (FR-CL18, FR-B14). | Each publication generation has its own opaque storage key. Unpublishing removes the item from reads and schedules deletion of that generation; short cache-control bounds stale copies. Other authorized publications of identical bytes retain their own keys (ADR-25). |
| DOC-34 | High | Model Directory scraping (FR-S08). | Trust-gated access, server-side pagination caps, per-brand daily view/search quotas, no bulk export, audit of directory reads. |
| DOC-35 | High | Unused Supabase surfaces (GraphQL, Realtime on sensitive tables) widen the attack surface. | Disable `pg_graphql` exposure if unused; Realtime only on the `notifications` table with RLS. |
| DOC-36 | Medium | FCM tokens must be "encrypted and retrievable" (Design §11.4) but no key management is defined. | Encrypt in Edge with a key held in Edge secrets (AES-GCM); store ciphertext + SHA-256 fingerprint for dedupe. |

### 2.6 Implementation blockers found in the repository

| ID | Severity | Finding | Resolution |
|---|---|---|---|
| DOC-37 | Critical | The workspace is not a git repository. | Task M0-01 initializes git and the branch/commit conventions before any other task. |
| DOC-38 | Critical | The 20 Nov check found Dart 3.12.2 below the project's `^3.13.1` constraint. | Rechecked 2 Dec 2026: the active Flutter installation bundles stable Dart 3.14.0, which satisfies the existing constraint. M0-02 records the versions and verifies package resolution. |
| DOC-39 | High | The original local stack required tools missing from the development machine. | Deno and the Supabase CLI versions are pinned. The owner chose hosted Supabase development on 4 Dec 2026. M0-03 checks developer tools and M0-06 verifies the hosted connection. |
| DOC-40 | High | Android `applicationId`/`namespace` is `com.example.beauty`; a Play package name is permanent. | Placeholder kept for local development; the final ID is owner decision OD-06 and blocks the first Play Console upload (gate G5). |
| DOC-41 | Medium | The feasibility study referenced by both docs is not in the repository. | No financial figures are used in the plan; noted for the owner. |
| DOC-42 | Medium | The Figma prototype targets PRD v1.3 / Design v1.5 and uses deprecated enums (`RETURNING_CLIENT`, stored `FILLED`/`OPEN` casting status, non-canonical payment statuses, six admin roles, simulated receipts, 14-day trial). | Figma is used for visual identity only; all functional deviations are listed in `docs/design/ui-ux-gap-analysis.md`. |

## 3. Items verified as consistent (no change needed)

- Supabase-only V1 backend (PD-13, Design §3, ADR-02).
- Single capacity truth `resource_reservations`; no `booking_holds` (PRD §16.2, Design §12.1).
- Canonical enums for booking, deposit, hold, origin, channel, relationship, execution mode (PRD §7.2 = Design §7.4).
- Canonical enums for casting, application, agreement, session, fulfillment, payment, deliverable, dispute (PRD §9.7 = Design §21.5).
- Admin P0 roles `OWNER_SUPERADMIN` + `TRUST_SAFETY` (FR-A19 = Design §39.1).
- No Commerce in V1 (FR-SC01, AT-63, Design §40, Roadmap).
- AT registry is single-sourced in PRD §18; Design §17/§28/§35/§41 only reference it.

## 4. Where corrections were applied

| Document | Change |
|---|---|
| PRD v1.4 | New §36 "Errata v1.4.1 — Implementation Clarifications"; inline notes at FR-D11, FR-C06, §7.1 step 5. |
| Design v1.6 | New §42 "Errata v1.6.1"; inline notes at §5.1 filters, §12.1, §32.1, §34. |
| New | `docs/architecture/*` (ADR-16+, system architecture, data dictionary, state machines, security model). |
| New | `docs/audit/open-decisions-and-blockers.md`. |

## 5. Implementation consistency follow-up — 3 Dec 2026

Booking and collaboration tasks now specify what remains committed after a late deposit, which identities a CRM record represents, and how resource and casting occupancy survive swaps and disputes. The [state transitions](../architecture/state-machines.md) and [booking tasks](../implementation/tasks/M03-booking-engine.md) contain the corresponding regression cases.

Guest reads, administrative authorization and portfolio withdrawal now have matching SQL and Storage contracts in the [architecture decisions](../architecture/architecture-decisions.md) and [security model](../architecture/security-model.md). The [execution order](../implementation/execution-order.md) reflects the revised task dependencies. The [release gates](../implementation/milestones-and-release-gates.md) specify required staging runs, approved providers, and domain verification. The [decision register](open-decisions-and-blockers.md) records the approvals still outstanding.
