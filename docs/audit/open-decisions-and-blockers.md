# Open Decisions & Blockers Register

These are decisions the documents explicitly leave to the Owner, legal counsel, or operations (PRD §22, §29, §35; Design §19, §29, §35). **The implementation must not resolve them silently.** Each row states the safe default the software must implement until a dated, written decision is recorded here.

How to close an item: add the decision, date, approver, and evidence link in the "Decision" column, then open a change task that updates configuration (not code paths) wherever possible.

| ID | Decision needed | Owner | Blocks | Safe default until decided | Decision |
|---|---|---|---|---|---|
| OD-01 | Contract eligibility for ages 18–20 (or adopt 21+ for confirming agreements) | Egyptian counsel + Owner | Gate G4 (real collaborations), AT-31 sign-off | 18–20 → `PENDING_REVIEW`; `collaboration.confirmAgreement` returns `ELIGIBILITY_PENDING`. Registration, browsing, applying stay open. Policy is a versioned row in `eligibility_policies`, not code. | OPEN |
| OD-02 | Liveness + Face Match provider, DPA and PDPL data-flow approval; whether any manual fallback has equivalent assurance | Legal + DPO/Security + Tech Lead | Gate G4, AT-36, AT-37 sign-off | `FakeProvider` is permitted only for synthetic data in non-production, enforced by guards; any environment handling real people must refuse it. Without the approved, integrated provider, confirmation returns `CONFIRMATION_BLOCKED`. M6-09 and M7-11 own integration and staging evidence after approval. | OPEN |
| OD-03 | SMS/OTP provider for Egypt (quotes, delivery rate) | Owner + Tech Lead | Staging with real phones, Gate G3 | Local/dev use synthetic Supabase test OTP numbers; log-only provider is restricted to synthetic non-production tests. M1-06 integrates the approved provider and records staging delivery evidence before G3 using a controlled provider-owned test line and synthetic test identity; OD-04 approval is required before any real personal data is used. | OPEN |
| OD-04 | Supabase region and cross-border transfer basis under Egyptian PDPL (Law 151/2020) | Legal + Owner | Any environment with real personal data (Closed Beta, prod) | Only synthetic data in every cloud project. | OPEN |
| OD-05 | App Links / share domain name | Owner | FR-D07/FR-N05 end-to-end (AT-03, AT-41) | Custom-scheme deep links in dev; a placeholder cannot verify Android App Links. Use a controlled staging domain with hosted assetlinks for real-device staging evidence; final production-domain verification remains gated on OD-05. | OPEN |
| OD-06 | Trade name, Android `applicationId`, Play Console account | Owner | First Play upload (Gate G5) | `com.example.beauty` locally; working name "Beauty" in UI strings via l10n key only. | OPEN |
| OD-07 | Privacy policy, Terms of Service, content policy texts (Egypt) — FR-S13, NFR-15 | Legal | Gate G4/G5; consent screens cannot go live with placeholder text | `legal_documents` table holds versioned texts; staging uses clearly marked draft texts; prod release blocked by gate check. | OPEN |
| OD-08 | Moderation operating procedures, SLAs, escalation, appeal policy (FR-A07) | Owner + Ops | Gate G4 (and G5) | Admin queues and appeal flows are built; SLA timers are configuration. | OPEN |
| OD-09 | At least two admin staff with MFA for two-person recovery (FR-A06) | Owner | Ownership recovery in prod | Recovery requests stay `PENDING_SECOND_REVIEW` until a different authorized reviewer approves. | OPEN |
| OD-10 | Hold TTL, booking request TTL, review windows (14/7/30 days), deposit dispute windows, media quotas | Tech + Ops (pilot calibration) | None for building; calibration before Beta | Values in `app_config` with documented pilot defaults (see data dictionary §App config). | OPEN (defaults set) |
| OD-11 | Beta Pro benefit matrix values (PRD §33.3 is illustrative) | Owner | Promising benefits to founders (G4 if promised in beta; otherwise G5 if promoted) | Seeded as `benefit_bundles` version 1 with the illustrative values and `status = DRAFT`; Admin cannot issue grants against a DRAFT bundle in prod. | OPEN |
| OD-12 | Founder grant default duration (30/60/90) and seat caps | Owner | Founder campaign launch (G4 if promised in beta; otherwise G5 if promoted) | Admin must type duration per grant; no default preselected. | OPEN |
| OD-13 | Subscription pricing, trial duration, Google Play Billing applicability, tax | Owner + Finance + Play policy review | FR-M02 (P1), any paid UI | Flag `PAID_SUBSCRIPTIONS = OFF`; no purchase UI; trial duration has no default (trial cannot be started until set). | OPEN |
| OD-14 | Marketplace commission activation | Owner/Finance | FR-BO12, FR-M03 (P1) | Flag `MARKETPLACE_COMMISSION = OFF`; attribution is recorded; no fee ledger rows. | OPEN (P1) |
| OD-15 | Static download page / iOS waitlist | Owner | Optional growth item | Not built. Link domain shows a static "Android only" notice for non-Android devices. | OPEN |
| OD-16 | Analytics, crash reporting vendors and their DPAs | Tech Lead + DPO | NFR-16 sign-off | First-party analytics in Postgres (`retention_event_facts`); crash reporting integrated behind a flag with PII scrubbing; enabled after DPA. | OPEN |
| OD-17 | Client self-reschedule rule (DOC-16) | Product Owner | None for building | Proposed default in `state-machines.md` §A.3. | OPEN (default proposed) |
| OD-18 | Git hosting and CI provider (GitHub vs Cursor Origin vs other) | Owner + Tech Lead | M0-12 CI | CI logic lives in provider-agnostic scripts under `tool/ci/`; a GitHub Actions workflow is the reference wrapper. | OPEN |
| OD-19 | Admin site hosting + network allowlist mechanism | Tech Lead + Owner | Gate G3 for admin | Local/staging only; allowlist documented as a deployment prerequisite. | OPEN |
| OD-20 | Sensitive profile attributes for Models (e.g., hijab styling preference in the prototype) — whether collected at all under PDPL sensitive-data rules | Legal | Model profile fields beyond the PRD §4.3 minimum | Not collected in V1. Only fields listed in PRD §4.3 and FR-CL04 are built. | OPEN |
| OD-21 | First pilot geography (Greater Cairo cluster) | Marketing/Ops | Seed data for `areas`, CMS content | All Egyptian governorates seeded; pilot districts flagged in config, not hard-coded. | OPEN |

## Release-gate view

| Gate | Cannot pass while open |
|---|---|
| G3 Staging with real devices | OD-03, OD-19 (admin) |
| G4 Real collaborations (closed beta with real people) | G3 decisions + OD-01, OD-02, OD-04, OD-07, OD-08; OD-11 and OD-12 if founder offers are promised |
| G5 Public Android release | All of G4 + OD-05, OD-06, OD-09, OD-16; OD-11 and OD-12 if founder offers are promoted |
| P1 enablement | OD-13 (billing), OD-14 (commission) per feature |
