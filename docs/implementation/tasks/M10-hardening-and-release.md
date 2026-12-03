# M10 — Hardening, Verification & Release

Goal: prove the Go/No-Go gates of PRD §21 with evidence: complete AT coverage, adversarial security, concurrency, recovery, DST, performance, accessibility, privacy, observability, and a reproducible release pipeline.

---

### M10-01 — Complete RLS / Storage / privilege adversarial suite
- **Depends on:** all backend tasks M1–M9 · **Requirements:** NFR-03, PRD §21 gate 3 · **AT:** AT-49, AT-22, AT-20, AT-27 · **UI reference:** —
- **Files:** `supabase/tests/database/security/rls_matrix.test.sql` (generated from `security-model.md` §4 table), `supabase/tests/database/security/privileges.test.sql`, `supabase/functions/_shared/tests/idor.test.ts`, `tool/codegen/rls_matrix_from_md.ts`
- **Steps:** generate allow/deny assertions for every table × principal; assert no table in `public` without RLS; no `SECURITY DEFINER` function in exposed `public`; non-exposed helper schema usage and EXECUTE limited to required roles; `authenticated` lacks EXECUTE on `command.*`; Storage: anon/other-user access to every private bucket path pattern denied; IDOR: every Edge command with another tenant's ids → `FORBIDDEN_SCOPE`/`NOT_FOUND`; Realtime: subscribe to another user's notifications denied. Exercise real anon, authenticated, owner, manager, model, aal1 staff and aal2 staff roles against raw tables, direct safe projections and invoker views; test publication, edits, unpublish/restriction/rights withdrawal, rollback and concurrent reads across commit. Edge integration tests verify actor/aal/recent-MFA propagation on the same pooled transaction, missing/forged context denial, revoked staff and no identity leakage on reuse after commit or rollback.
- **Acceptance criteria:** 0 failures; matrix generator in CI so new tables without matrix rows fail.
- **Tests:** these suites.
- **DoD:** report attached to gate evidence (M10-13).

### M10-02 — Failure, retry and recovery drills
- **Depends on:** M3-11, M8-01 · **Requirements:** NFR-06, FR-A05, Design §14 item 10 · **AT:** AT-50, AT-44 · **UI reference:** —
- **Files:** `supabase/functions/_shared/tests/failure_modes.test.ts`, `tool/dev/restore_drill.md`, `tool/dev/restore_drill.ps1/.sh`
- **Steps:** simulate lost response (call, drop, retry same key → same result), duplicate outbox delivery, provider webhook replay, cron outage (confirmations still correct), DB restore of a staging snapshot + one Storage object with permission check and re-application of takedowns before reads.
- **Acceptance criteria:** documented drill executed on staging with timings.
- **Tests:** Deno suites; drill log.
- **DoD:** restore steps reproducible by another person.

### M10-03 — Time & DST sweep
- **Depends on:** M3-03, M5-02 · **Requirements:** FR-BO09, NFR-09 · **AT:** AT-17 · **UI reference:** —
- **Files:** `supabase/tests/database/booking/dst.test.sql`, `test/core/time/dst_ui_test.dart`
- **Steps:** fixtures for Egypt DST start and end of the current and next year (read transition dates from the tz database at test time, not hard-coded); bookings spanning transitions; calendar rendering; reminders.
- **Acceptance criteria:** no overlapping or missing intervals unexplained; UI shows correct local times.
- **Tests:** these.
- **DoD:** tzdata version recorded.

### M10-04 — Performance and load
- **Depends on:** M4-05, M5-04, M6-10 · **Requirements:** NFR-05, NFR-11 · **AT:** — (NFR evidence) · **UI reference:** —
- **Files:** `tool/load/*.ts` (k6-style scripts in Deno), `docs/implementation/performance-report.md`
- **Steps:** seed realistic volume (e.g., 300 brands, 2,000 services, 50k bookings, 500 models) synthetically; measure p50/p95 for search, preview, request, confirm, directory search under concurrency on staging; review indexes with Supabase advisors; fix regressions in dedicated follow-up tasks.
- **Acceptance criteria:** measured numbers documented against the proposed target (95% of common calls < 1 s); deviations have tickets.
- **Tests:** load runs.
- **DoD:** no production data used.

### M10-05 — Accessibility & RTL audit
- **Depends on:** M4–M9 UI tasks · **Requirements:** NFR-08 · **AT:** — · **UI reference:** design-system.md
- **Files:** `test/a11y/**` (guideline tests across all screens), `admin/e2e/a11y.spec.ts` (axe), `docs/implementation/a11y-report.md`
- **Steps:** automated tap-target/label/contrast guideline tests on every route; TalkBack manual pass on key flows (book from look, manual booking, apply & confirm, report); text scale 200%; admin axe scan.
- **Acceptance criteria:** no critical violations; report lists residual minor issues.
- **Tests:** these.
- **DoD:** fixes merged.

### M10-06 — Low-bandwidth and low-end device QA
- **Depends on:** M4, M5, M7 UI · **Requirements:** NFR-13 · **AT:** — · **UI reference:** —
- **Files:** `docs/implementation/device-qa-report.md`, `lib/core/perf/device_profile.dart`
- **Steps:** low-end profile disables Ken-Burns/grain/blur; image cache limits; throttled network (3G/2G) runs of top flows; offline states; APK size check (split per ABI).
- **Acceptance criteria:** flows complete on a low-end emulator profile with throttled network.
- **Tests:** manual + recorded.
- **DoD:** findings fixed or ticketed.

### M10-07 — Privacy operations
- **Depends on:** M8-08, M3-01 · **Requirements:** NFR-15, NFR-16, FR-S12, FR-V02 · **AT:** AT-34, AT-36 (storage part) · **UI reference:** —
- **Files:** migration `m10_07_retention_jobs.sql` (address blanking after policy period, deletion processing, export package assembly), `docs/architecture/privacy-data-flows.md` (input for DPIA — OD-04/OD-02), tests
- **Steps:** jobs anonymize profiles on deletion (keeping legally needed records), blank home addresses after N days (config), scan logs/analytics for PII patterns; data-flow inventory per processor (Supabase, FCM, SMS, verification, crash reporting).
- **Acceptance criteria:** deletion request processed end-to-end on staging; no PII in facts/logs scan.
- **Tests:** pgTAP for jobs; scanner test.
- **DoD:** document handed to legal (OD-04, OD-07).

### M10-08 — Security review & dependency audit
- **Depends on:** M10-01 · **Requirements:** NFR-07, FR-A25, PRD §21 gate 3 · **AT:** AT-57 · **UI reference:** —
- **Files:** `docs/implementation/security-review.md`
- **Steps:** Supabase security advisors clean; dependency vulnerability scan (pub, npm, deno); APK/admin artifact secret scan; threat model walkthrough (security-model §9); key rotation runbook (`ATTRIBUTION_HMAC_KEY`, `PUSH_TOKEN_KEY`, DB credentials); Android: `android:allowBackup=false`, no cleartext traffic, release minify; admin: CSP, no inline scripts.
- **Acceptance criteria:** no High/Critical open findings.
- **Tests:** scans.
- **DoD:** independent reviewer sign-off recorded (can be the security-review subagent + human).

### M10-09 — Observability & alerts
- **Depends on:** M9-12 · **Requirements:** NFR-06, NFR-14, FR-A05, ADR-31 · **AT:** AT-44 · **UI reference:** —
- **Files:** `supabase/functions/jobs-dispatch/handlers/alerts.ts`, `docs/implementation/runbooks/incident-response.md`, crash reporting integration `lib/core/crash/**` (flag `crash_reporting_enabled`, OFF until OD-16)
- **Steps:** alert rules (outbox lag, dead letters, OTP failure rate, confirmation conflict spikes, storage/egress budget thresholds) → email to owner; incident runbook (severity levels, contacts, comms, post-mortem).
- **Acceptance criteria:** induced dead letter triggers an alert in staging.
- **Tests:** Deno.
- **DoD:** no PII in alerts.

### M10-10 — Release pipeline (Android + Admin)
- **Depends on:** M0-12 · **Requirements:** PD-14, Design §11.3 · **AT:** — · **UI reference:** —
- **Files:** `tool/ci/release_android.*`, `tool/ci/deploy_admin.*`, `docs/implementation/runbooks/release.md`, `android/key.properties.example`
- **Steps:** signing via CI secrets (keystore never committed); versionCode from CI build number; AAB for prod; staging distribution channel; Play internal track upload (GATED on OD-06); admin static deploy with allowlist (GATED on OD-19); migration promotion staging → prod with backup check and manual approval.
- **Acceptance criteria:** staging release reproducible from a tag.
- **Tests:** dry run.
- **DoD:** rollback procedure documented (migrations forward-fix policy).

### M10-11 — Commerce exclusion verification
- **Depends on:** M0-12 · **Requirements:** FR-SC01 · **AT:** AT-63 · **UI reference:** —
- **Files:** `test/scope/no_commerce_test.dart`, `supabase/tests/database/scope/no_commerce.test.sql`, `admin/src/scope.test.ts`
- **Steps:** Flutter: router has no shop/product/cart/checkout/seller routes and ARB has no such keys; DB: no tables/schemas matching commerce names; admin: no such routes.
- **Acceptance criteria:** all three pass.
- **Tests:** these (tagged AT-63).
- **DoD:** included in `verify`.

### M10-12 — End-to-end suites per role and beta runbooks
- **Depends on:** M4–M9 · **Requirements:** PRD §21 gate 1, Design §17 Flutter E2E · **AT:** AT-01…AT-62 (E2E layer for P0) · **UI reference:** all flows
- **Files:** `integration_test/**` (client, business_mua, business_center, model, cross_role), `admin/e2e/**`, `docs/implementation/beta-test-plan.md`, `docs/implementation/runbooks/{moderation-playbooks.md,support.md}`
- **Steps:** scripted flows: look → booking (guest OTP); manual WhatsApp booking; center multi-branch with manager isolation; model apply → offer → verify (fake) → confirm; 3-model session with cancel/dispute; report → admin decision → appeal; founder invite → claim → grant → expiry; rebook service/collaboration. Beta plan per role with feedback forms (UX-RC-01…04). After OD-02/03 approval and integration, execute real-provider handoffs on staging; verify Android App Links on a controlled staging domain, with OD-04 approval before any real personal data. M10-11 supplies the staging Commerce-exclusion result for AT-63. Record build, environment, date, AT IDs and results.
- **Acceptance criteria:** suites green on emulator + local stack and nightly in CI; separately, required P0 suites and approved provider/domain handoffs execute successfully on staging with linked results. Local fake runs alone do not pass G4.
- **Tests:** these.
- **DoD:** each test tagged with AT ids; approved moderation playbooks are linked before G4, and staging execution evidence is linked in M10-13.

### M10-13 — Go/No-Go evidence pack
- **Depends on:** M10-01…M10-12 · **Requirements:** PRD §21, Design §20 checklist · **AT:** all P0 · **UI reference:** —
- **Files:** `docs/implementation/go-no-go/<date>.md`
- **Steps:** M0-13 release-enforced AT case report joined to dated staging runner artifacts, plus provider/domain handoff evidence, security/privacy/perf/a11y reports, open decisions status (all gate-blocking ODs closed?), beta findings, rollback plan; owner sign-off section.
- **Acceptance criteria:** every gate in `milestones-and-release-gates.md` shows PASS with evidence links or is explicitly BLOCKED.
- **Tests:** —
- **DoD:** no public release without owner sign-off.
