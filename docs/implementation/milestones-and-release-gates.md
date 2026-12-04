# Milestones & Release Gates

Internal milestones are build stages, **not** release stages: the first public Android release contains all four roles, Service Bookings and Collaborations together (PRD §2 governing rule, PD-01/PD-03, §20). Commercial numbers are hypotheses and never release gates (DOC-04).

## 1. Milestones

| ID | Name | Tasks | Exit criteria (all required) |
|---|---|---|---|
| M0 | Repository, toolchain & skeletons | 13 | Git initialized, toolchain pinned, hosted Supabase connection verified, clean migration replay passes on the isolated hosted test target, Flutter dev flavor runs RTL, Admin SPA builds, CI `verify` and `backend` pass, secret scan and Commerce guard active |
| M1 | Identity, command framework & platform core | 15 | OTP sign-in on emulator via test numbers; Edge→SQL command pipeline with idempotency/audit/outbox tested; admin login with TOTP (aal2) + staff management; design-system components with goldens; role-aware shells with server-derived capabilities |
| M2 | Brands, catalog, resources, media & entitlements | 20 | a Center publishes with 2 branches, services, resources, portfolio images, a manager with branch-scoped permissions; Free/Pro limits enforced server-side; Arabic search returns published data only; RLS cross-tenant tests pass (**PRD §20 Foundation gate**) |
| M3 | Booking engine | 11 | preview/request/confirm/deposit/reschedule/cancel/complete/no-show/dispute implemented in SQL; **booking race suites 0 violations** (AT-10 booking scope, AT-11/12/13/14); cross-domain AT-10 follows in M6-10; DST fixtures pass; jobs dispatch running |
| M4 | Client & guest experience | 11 | guest → look → service → OTP → booking with re-check (AT-01, AT-04, AT-09, AT-12 E2E); my bookings with full status/deposit lifecycle; saves; rebook; reviews from eligible bookings only; App Links code complete |
| M5 | Business OS | 8 | today dashboard, unified calendar, ≤4-step manual booking, booking actions incl. manual deposit verification, CRM with masking/erasure, review replies, insights without GMV-as-revenue (**PRD §20 Booking + Business OS gate**) |
| M6 | Collaborations backend | 16 | trust gate, directory quotas, first-casting review, versioned agreements with isolation, verification adapter (fake provider), atomic confirmation (race tests incl. session vs booking), payments/deliverables/disputes, blind reviews, rights publishing rules, rebook collaboration |
| M7 | Collaborations experience | 12 | business and model flows complete for a 3-model session incl. amend/cancel/dispute and phone consent (AT-25…AT-29, AT-52 E2E); model never sees other models' data |
| M8 | Notifications, safety, retention, account | 9 | inbox + push for all booking/collab events; preference center; report/block/appeal; home-visit safety; retention facts with no PII; account self-service; ownership recovery request |
| M9 | Admin console | 15 | P0 admin surfaces operational with MFA, audit, reason codes and permission-denied states; first-casting and trust review; CMS; founder invites (last-seat race) and single grants; plans/bundles; flags; health; recovery two-person review; emergency and restricted export (**PRD §20 Admin & retention gate**) |
| M10 | Hardening & release | 13 | all P0 ATs evidenced by executed staging results (M0-13 release enforcement joins required cases to runner artifacts); security, privacy, performance, accessibility, device QA reports; restore drill; release pipeline; Go/No-Go evidence pack |
| M11 | P1 backlog (flag-gated) | 14 | each P1 item proven in staging before its flag is enabled; billing/commission only after OD-13/OD-14 |

## 2. Release gates

| Gate | When | Pass conditions | Blocking open decisions |
|---|---|---|---|
| **G0 — Foundation ready** | end of M0 | M0 exit criteria | — |
| **G1 — Secure platform core** | end of M2 | M1 + M2 exit criteria; RLS/Storage allow-deny suites for identity, brand, catalog, media pass; no `SECURITY DEFINER` in exposed schemas; admin aal2 enforced | — |
| **G2 — Booking correctness** | booking checkpoint at end of M3; cross-domain completion after M6-10 | booking race suites 0 violations over ≥ 200 iterations each; AT-09…AT-18 booking backend scope and idempotent replay tests green at checkpoint; full G2 also requires the M6-10 session-versus-booking AT-10 race | — |
| **G3 — Internal staging on real devices** | after M5 and M7 (can start earlier for booking-only internal testing) | staging project with synthetic data; APK installable by the team; admin reachable only through allowlist; OTP via approved integrated real provider with recorded staging delivery evidence using a controlled provider-owned test line and synthetic test identity (M1-06); OD-04 approval is required before any real personal data is used | OD-03, OD-19 |
| **G4 — Closed Beta with real people** | after M9 + M10-01, M10-02, M10-07, M10-08, M10-11, M10-12 and approved provider integrations | G3 complete; every P0 AT has passing executed staging evidence, including provider handoffs and controlled staging-domain App Links; security review no High/Critical; restore drill done; moderation playbooks approved; real data allowed | OD-01, OD-02, OD-04, OD-07, OD-08 (and OD-11/OD-12 if founder offers are promised) |
| **G5 — Public Android release** | after M10-13 | PRD §21 gates 1–8 all PASS with evidence (below); owner sign-off | OD-05, OD-06, OD-09, OD-16 + all G4; OD-11/OD-12 if founder offers are first promoted at launch |

### PRD §21 Go/No-Go mapping

| PRD §21 gate | Evidence |
|---|---|
| 1. Functional (all roles, Booking + Collaborations, no blocking placeholders) | M10-12 executed staging E2E results per role and provider/domain evidence; M0-13 release enforcement joins required AT cases and layers to runner artifacts and rejects incomplete or inadequate results |
| 2. Concurrency (0 double confirmations, holds, DST) | M3-10, M6-10 race suites; M10-03 DST |
| 3. Data security (RLS/Storage/Edge/RPC, no CRM/model leaks, no secrets) | M10-01, M10-08, M0-12 secret scan |
| 4. Identity & safety (legal confirmation mechanism, age/PDPL policies, brand trust, first-casting review, reports) | OD-01/OD-02/OD-07 closed; AT-22, AT-23, AT-31…AT-37 |
| 5. Operational readiness (separate admin, MFA, audit, DLQ/retry, cron, backup/restore, support, recovery, incidents) | M9 tasks; M10-02 drill; M10-09 runbooks |
| 6. Economics (WTP evidence, runway on subscriptions-only, provider quotes) | Owner/commercial evidence — **not a software gate**; recorded in the evidence pack |
| 7. Commerce / billing (paid digital purchases only through approved channel; else flags OFF) | `PAID_SUBSCRIPTIONS` OFF verified (M9-11 test); AT-63 (M10-11) |
| 8. Rollout (closed beta, security/content/safety review, owner approval) | G4 completed; beta findings closed; owner sign-off in M10-13 |

### Acceptance test evidence

The [source inventory](at-coverage.md) lists the 63 ATs and flags P0 cases without tagged test files. Regenerate it from the repository root with `deno run --allow-read --allow-write=docs/implementation/at-coverage.md tool/ci/at_coverage.ts`.

The [required case manifest](../../tool/ci/at-required-cases.json) records the staging cases for G4 and G5 by AT, layer and case ID. Test runners should export JSON files with `buildId`, `runDate`, `environment`, and `results`. Each result records `at`, `layer`, `caseId`, `status` (`passed`, `failed`, or `skipped`), and `providerMode` (`real`, `mock`, or `none`). The artifact must contain an HTTPS `artifactUrl` linking to the approved provider or controlled-domain evidence when the manifest requires `real`.

```sh
deno run --allow-read tool/ci/at_coverage.ts --enforce G4 --build-id "$CANDIDATE_BUILD" --artifacts .dart_tool/staging-evidence
```

For the [GitHub release evidence workflow](../../.github/workflows/release-evidence.yml), publish the runner JSON as `beauty-staging-acceptance` from a successful staging workflow on `main`. Use the candidate commit SHA as `buildId` and provide its staging run ID when dispatching the check. The workflow writes case results and evidence links to its run summary. The M10-13 evidence pack also records the other gate requirements in the table above.

### Technical quality thresholds used at G4/G5

- Double booking / double agreement confirmation: **0** in race suites and beta incident log.
- Cross-tenant/role data exposure: **0** failing assertions; **0** confirmed incidents.
- Open P0/P1 defects in Booking, Privacy, Safety: **0**.
- Crash-free sessions in closed beta: target documented before beta (Design §15 requires a documented target; the 99.5% figure in Design §34 is a proposal to confirm, not a fixed commitment).
- API latency: measured and reported (M10-04) against the proposed NFR-05 target; deviations need an owner-accepted plan.
