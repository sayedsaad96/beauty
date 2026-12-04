# Technical & Delivery Risk Register

Complements PRD §19 (product/legal risks) and Design §16. Review at every milestone gate. Likelihood/Impact: H/M/L.

| ID | Risk | L | I | Mitigation in the plan | Owner | Trigger to re-plan |
|---|---|---|---|---|---|---|
| R-01 | Double booking from concurrency bugs in SQL (capacity >1 peak logic, hold expiry, session vs booking) | M | H | Single reservation table + EXCLUDE for capacity 1, ordered locks, sweep peak calc (M3-04); ≥200-iteration race suites (M3-10, M6-10); G2 gate | Tech Lead | any race-test failure |
| R-02 | `SECURITY DEFINER` commands bypass RLS incorrectly (privilege escalation / cross-tenant) | M | H | Commands in non-exposed `command` schema, only `edge_command` executes, actor re-check inside SQL, pinned search_path; privilege tests (M10-01) | Tech Lead | any helper used without tests |
| R-03 | Edge Function limits (timeouts, cold starts) on preview/confirm | M | M | All heavy logic in single SQL calls; pooled connections; measure in M10-04; preview returns ≤40 slots | Backend | p95 > target |
| R-04 | Supabase Flutter/Auth/API changes (keys, SDK breaking changes) | M | M | Pin versions (M0-02), changelog review per milestone (Design §36), contract tests | Tech Lead | major SDK release |
| R-05 | Liveness provider unavailable/unsuitable in Egypt or legally not approved | H | H | Adapter + synthetic-only non-production fake; confirmation blocked in any real-person environment until OD-02 approval, real integration and staging evidence; collaborations remain testable synthetically | Owner + Legal | OD-02 not closed by G4 planning |
| R-06 | Legal decision on 18–20 delayed | H | M | Policy is configuration; synthetic development can continue under the age-band default; G4 and G5 require OD-01 approval | Owner + Legal | G4 approaching without OD-01 |
| R-07 | OTP cost/abuse (SMS pumping) | M | H | Egypt-only prefix, quotas, cost alerts (M1-06, M10-09); approved provider integration and staging delivery evidence required for G3 | Ops | spend alert |
| R-08 | Arabic search quality insufficient | M | M | Normalization + trigram (M2-11); test corpus; iterate with beta feedback | Backend | beta complaints |
| R-09 | Low-end device performance (imagery-heavy Figma identity) | M | M | thumbnails, low-end profile disabling heavy effects, device QA (M10-06) | Android | jank/ANR in beta |
| R-10 | Scope creep from prototype P1 features (promoted, campaigns, paid plans) | H | M | Flags default OFF, gap analysis §4, Commerce/P1 guards, task-scope rule in agent protocol | Product | PRs touching P1 without a P1 task |
| R-11 | AI agents guessing outside task scope | M | M | Atomic tasks with explicit files/steps; progress protocol; DoD checks; code review | Tech Lead | repeated out-of-scope diffs |
| R-12 | Storage public URL caching after rights withdrawal | M | H | opaque keys per publication generation, retryable deletion on withdrawal, short cache (ADR-25, DOC-33) | Backend | takedown SLA miss |
| R-13 | Data residency / cross-border transfer not approved | M | H | synthetic data only until OD-04 | Owner + Legal | beta date set |
| R-14 | Single admin operator blocks two-person recovery | H | M | recovery stays pending; OD-09 before prod | Owner | first recovery request |
| R-15 | Developer toolchain version mismatch or isolated hosted test target unavailable | H (now) | M | Verify the pinned tools in M0-03 and the hosted backend test workflow in M0-12 | Developer | Backend checks cannot run before G0 |
| R-16 | FCM / Firebase project setup delays push | L | M | inbox works without push; push adapter with fake in dev | Android | — |
| R-17 | Admin hosting/allowlist undecided | M | M | admin runs locally/staging; OD-19 before G3 | Owner | G3 planning |
| R-18 | Timezone/DST errors in Egypt | M | M | UTC storage, branch tz, DST fixtures from tzdata (M1-08, M3-03, M10-03) | Backend | DST test failure |
