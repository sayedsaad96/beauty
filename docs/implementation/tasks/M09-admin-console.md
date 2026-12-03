# M9 — Platform Owner Admin Panel (internal web, P0)

Goal: a separately deployed, MFA-protected console for `OWNER_SUPERADMIN` and `TRUST_SAFETY` to run safety, content, founder invites, grants, plans, flags and audit — through authorized commands only (no SQL editing, no impersonation, no secrets in the browser).

All pages: P0 navigation only (admin-console §3.0 X-9); page-level loading/empty/error/permission-denied; reason-code picklist + free text (never pre-filled) on destructive actions; step-up MFA for sensitive actions; audit timeline; Arabic labels with enum as secondary mono text; Vitest for components, Playwright for the main path; visual language from the admin prototype (plum sidebar, ivory cards, pills, editorial headings).

---

### M9-01 — Admin shell, navigation, page templates, environment badge
- **Depends on:** M1-13 · **Requirements:** FR-A19, Design §39.5 · **AT:** AT-57 · **UI reference:** AD-05; NS-40
- **Files:** `admin/src/app/Layout.tsx`, `admin/src/design/components/**` (DataTable with `aria-sort`, Dialog with focus trap, ReasonPicker, ConfirmWithReason, StepUpMfa, StatusPill, PageState), `admin/src/app/nav.ts`, tests
- **Steps:** sidebar groups: نظرة عامة · الحسابات · السلامة (البلاغات، مراجعة أول Casting، ثقة البراندات، النزاعات، الاستئنافات، استرداد الملكية) · المحتوى (CMS، التصنيفات، المناطق) · دعوات المؤسسين · منح Pro · الخطط والمزايا · النظام (الصحة، الأعلام والإعدادات، الوثائق القانونية، الموظفون، سجل التدقيق); items hidden when `v_admin_me` lacks permission; environment badge (LOCAL/STAGING/PRODUCTION) and data scope indicator; session timer.
- **Acceptance criteria:** TRUST_SAFETY does not see grants/invites/CMS publish/flags/staff items.
- **Tests:** Vitest nav by role; Playwright smoke.
- **DoD:** no P1 items rendered.

### M9-02 — Owner overview dashboard
- **Depends on:** M9-01, M8-07, M3-11 · **Requirements:** FR-A11, FR-A05 · **AT:** AT-21, AT-57 · **UI reference:** AD-06 (P0-reduced); NS-38
- **Files:** migration `m9_02_admin_overview.sql` (`v_admin_overview` aggregates: accounts by role registered/activated, brands/branches by status, models by eligibility, booking requests by status (7/30 days), castings open/pending first review, reports by severity open, OTP sends/failures (from hook log table `private.otp_events` — add in this task), outbox lag/dead, grants active/expiring, invites issued/claimed/activated/granted/expired), `admin/src/features/overview/**`, tests
- **Steps:** tiles with source + refresh time; "test data excluded" note (`is_test`); no MRR/financial cards (P1); links to queues.
- **Acceptance criteria:** numbers match SQL fixture counts; test accounts excluded.
- **Tests:** pgTAP for aggregates; Vitest render.
- **DoD:** read-only.

### M9-03 — Accounts search and Account 360 (privacy-scoped)
- **Depends on:** M9-01, M8-04 · **Requirements:** FR-A12, FR-A02, §14.3 · **AT:** AT-57, AT-42 · **UI reference:** AD-07, AD-08, AD-09, AD-10, AD-11, AD-12 (read-only); gap G-08; NS-40
- **Files:** migration `m9_03_admin_accounts.sql` (`v_admin_accounts` search over normalized name/ID/area/role, masked phone; `admin_restrict_account`, `admin_unrestrict_account`, `admin_reveal_sensitive` (permission `SENSITIVE_REVEAL`, reason, time-boxed, audited)), `admin/src/features/accounts/**`, tests
- **Steps:** search + filters; Account 360 tabs: overview (status, roles, restrictions), brand (status, trust, branches, services counts, grant), model (eligibility state, verification status only, collab counts), bookings/collabs summaries (read-only), moderation history, audit; actions: restrict/suspend/unrestrict with scope + reason + appeal link; sensitive reveal flow (masked by default). No "view as user", no password reset, no editing bookings/agreements/payments/reviews.
- **Acceptance criteria:** reveal creates an audit event with reason; TRUST_SAFETY without `SENSITIVE_REVEAL` cannot reveal.
- **Tests:** pgTAP; Playwright restrict flow.
- **DoD:** non-overridable limits (§14.3) have no UI.

### M9-04 — Moderation queues, case detail and appeals
- **Depends on:** M9-03 · **Requirements:** FR-A01, FR-A02, FR-A03, FR-A07, FR-A14, FR-S13 · **AT:** AT-35, AT-30, AT-42 · **UI reference:** AD-14, AD-15; NS-36
- **Files:** migration `m9_04_moderation_commands.sql` (`admin_assign_case`, `admin_decide_case` with decision codes `NO_ACTION`, `HIDE_CONTENT`, `REQUEST_CHANGES`, `RESTRICT_SCOPE`, `SUSPEND_ACCOUNT`, `ESCALATE`; `admin_moderate_content` hide/restore portfolio/review/casting with reason; appeal decisions `UPHOLD`/`MODIFY`/`REVERSE` by a different reviewer where available), `admin/src/features/moderation/**`, `docs/implementation/runbooks/moderation-playbooks.md` (templates per category; SLAs as config — OD-08), tests
- **Steps:** queues by category and severity; case detail with masked reporter, target snapshot (public fields), evidence list, linked reports, timeline; decision form; owner cannot decide a case targeting themselves; user notified with reason and appeal path.
- **Acceptance criteria:** decisions never silently edit user content (only hide/restore with reason).
- **Tests:** pgTAP decision effects; Playwright decide + appeal.
- **DoD:** playbooks marked draft pending OD-08.

### M9-05 — First-casting review and brand trust review
- **Depends on:** M9-04, M6-05, M6-03 · **Requirements:** FR-A10, FR-S10, FR-S05, PD-25 · **AT:** AT-23, AT-32 · **UI reference:** AD-14 first-casting filter; AD-15 guard note
- **Files:** `admin/src/features/casting-review/**`, `admin/src/features/brand-trust/**`, tests
- **Steps:** queue of pending castings (brand info, trust checks, venue type/area, brief, schedule, slots, compensation); approve / request changes / reject with reason; note that approval ≠ model eligibility; brand trust queue with checklist results → approve/restrict/revoke. No model private data shown.
- **Acceptance criteria:** approving makes the casting visible to models (end-to-end test with M7-08 fixture).
- **Tests:** Playwright.
- **DoD:** locked flag prevents disabling first-casting review from UI.

### M9-06 — Disputes resolution (bookings and collaborations)
- **Depends on:** M9-04, M6-13, M3-09 · **Requirements:** FR-BO08, FR-CL13, FR-CL21, FR-A03 · **AT:** AT-16, AT-29, AT-39 · **UI reference:** —
- **Files:** migration `m9_06_admin_disputes.sql` (`admin_resolve_booking_dispute`), `admin/src/features/disputes/**`, tests
- **Steps:** list of open disputes with SLA age (escalation at `collab_dispute_escalation_days`), parties (masked), timeline of events/payment acknowledgements/deliverables; resolution codes; effects: unfreeze reviews, close fulfillment by resolution, refund status suggestions (admin cannot forge payment receipts — §14.3).
- **Acceptance criteria:** resolution never writes a payment `RECEIVED_CONFIRMED` on behalf of a party.
- **Tests:** pgTAP + Playwright.
- **DoD:** resolution audited with reason.

### M9-07 — CMS basic and reference data
- **Depends on:** M9-01, M2-20 · **Requirements:** FR-A13, FR-A14, FR-A21 · **AT:** AT-58 · **UI reference:** AD-13 (P0-reduced: no scheduling, no audience targeting beyond area); NS-39
- **Files:** migration `m9_07_cms_commands.sql` (`admin_upsert_editorial`, `admin_publish_editorial` (Owner, `CMS_PUBLISH`, rights_verified required, reason), `admin_archive_editorial`, `admin_manage_categories`, `admin_manage_areas`), `admin/src/features/cms/**`, `admin/src/features/reference-data/**`, tests
- **Steps:** list by placement/status; editor (title, subtitle, cover from platform media upload or a published portfolio item with brand license, area scope, items); static RTL Android preview built from public fields; publish/archive with reason; home-section and category ordering/visibility; areas manager (add/rename/deactivate districts).
- **Acceptance criteria:** publishing without `rights_verified` fails (`CONTENT_RIGHTS_DENIED`); published hero appears in the app Home (M4-01) after refresh.
- **Tests:** pgTAP; Playwright publish flow.
- **DoD:** P1 scheduling/review fields absent.

### M9-08 — Founder invites (issue, revoke, claim)
- **Depends on:** M9-01, M2-09 · **Requirements:** FR-A15, FR-A20 (P0 counts), PRD §33.2 · **AT:** AT-59, AT-61 (P0 part) · **UI reference:** AD-18 (P0-reduced), AD-NEW-14; NS-39
- **Files:** migration `m9_08_founder_invites.sql` (`admin_issue_founder_invite` (Owner, seat limit, expiry, batch id, campaign id, target role), `admin_revoke_founder_invite`, `founder_claim_invite` (lock invite row; check status/expiry/seats; one claim per user; retry returns existing claim)), `supabase/functions/founder-command/**`, `admin/src/features/invites/**`, Flutter claim entry `lib/features/onboarding/founder_code/**`, tests, `supabase/tests/concurrency/founder_last_seat.test.ts`
- **Steps:** admin: create invite (code shown once; stored hashed), batch list with counts issued/claimed/activated/granted/expired, revoke; app: "have a founder code?" field in brand onboarding (and link handler `/i/{code}`), claim after OTP; claim ≠ grant (grant is M9-09).
- **Acceptance criteria:** last seat race → exactly one claim; retry by the same user does not consume a second seat (AT-59).
- **Tests:** race test; pgTAP; Playwright; Flutter widget test.
- **DoD:** no bulk messaging from the console.

### M9-09 — Promotional Pro grants (single target)
- **Depends on:** M9-08 · **Requirements:** FR-A16, FR-A17, FR-A18, FR-A24, ADR-15 · **AT:** AT-59, AT-60, AT-62 · **UI reference:** AD-19, AD-20, AD-21 (P0-reduced)
- **Files:** migration `m9_09_grants.sql` (`admin_grant_promo` (Owner only, `GRANTS_MANAGE`, target BRAND eligible: PUBLISHED and not RESTRICTED; bundle APPROVED; explicit starts/expires; reason; idempotency; no overlap; actor ≠ beneficiary owner), `admin_extend_or_revoke_promo`; job handler for expiry reminders at 14/3 days), `admin/src/features/grants/**`, tests
- **Steps:** composer with preview (target, bundle version + limits, period, "0 ج.م — not revenue, no auto-charge"), confirm with step-up MFA; ledger with derived "expiring soon"; detail with immutable history; extend/revoke with reason. USER-target disabled until an approved USER bundle exists (DOC-17).
- **Acceptance criteria:** self-grant rejected; overlapping grant → `GRANT_OVERLAP`; grant to a Client/Model user labelled "Professional Pro" impossible (AT-62).
- **Tests:** pgTAP; Playwright.
- **DoD:** no bulk grant UI.

### M9-10 — Plans and benefit bundle versions
- **Depends on:** M9-09 · **Requirements:** FR-A08, FR-M01, PRD §33.3, FR-A21 · **AT:** AT-43, AT-46 (P0 part) · **UI reference:** AD-NEW-05, AD-NEW-06; NS-37
- **Files:** migration `m9_10_bundles.sql` (`admin_upsert_benefit_bundle_draft`, `admin_approve_benefit_bundle` (Owner; records approval reference — OD-11), `admin_retire_benefit_bundle`), `admin/src/features/plans/**`, tests
- **Steps:** plans list (Free, Professional Pro) with mapped bundle versions; bundle editor (limits keys fixed; values editable in DRAFT only); impact preview (brands currently above new limits — data is never deleted); approve creates immutable version; "Billing OFF" banner; trial duration field disabled until OD-13.
- **Acceptance criteria:** editing an APPROVED bundle is impossible (new version required).
- **Tests:** pgTAP; Playwright.
- **DoD:** no prices editable as "final" (labelled hypotheses).

### M9-11 — Feature flags and app config
- **Depends on:** M9-01, M1-12 · **Requirements:** FR-A21, ADR-30 · **AT:** AT-58 · **UI reference:** AD-26 (no percentage rollout)
- **Files:** migration `m9_11_flags_config.sql` (`admin_set_flag` (refuses locked), `admin_set_config` (type-validated)), `admin/src/features/flags-config/**`, tests
- **Steps:** flags per environment with stage labels; locked rows show reason and no toggle; config table with type/min/max and description; every change requires reason and is audited; `BILLING_GATED` flags cannot be enabled while OD-13 open (guarded by config `billing_approved=false`).
- **Acceptance criteria:** `PAID_SUBSCRIPTIONS` cannot be turned on in V1 builds.
- **Tests:** pgTAP; Vitest.
- **DoD:** emergency kill-switch usage documented for M9-13.

### M9-12 — Audit log, system health & cost, weekly/monthly safety dashboard
- **Depends on:** M9-02 · **Requirements:** FR-A04, FR-A05, FR-A09 · **AT:** AT-42, AT-44 · **UI reference:** AD-25, AD-NEW-07, AD-NEW-12; NS-38
- **Files:** migration `m9_12_admin_health.sql` (`v_admin_health_*`: outbox lag/dead letters, cron last runs, OTP failures, confirmation conflict counts, storage usage estimates; `v_admin_safety_weekly/monthly`), `admin/src/features/audit/**`, `admin/src/features/health/**`, tests
- **Steps:** audit search (actor, action, target, date, request id) read-only with before/after (PII-minimized); health tiles with thresholds from config and alert hints; weekly/monthly report: reports opened/closed by severity, time-to-action, first-casting approvals/rejections, activation, action-based return, completed bookings, grants issued/expired — no MRR from grants.
- **Acceptance criteria:** audit view offers no edit/delete.
- **Tests:** pgTAP for views; Vitest.
- **DoD:** dead-letter retry action (single event, reason, audited) available to Owner.

### M9-13 — Ownership recovery review, emergency response, restricted export
- **Depends on:** M9-09, M9-07, M8-09 · **Requirements:** FR-A06, FR-A25, §14.3 · **AT:** AT-42, AT-57 · **UI reference:** AD-NEW-01, AD-NEW-03, AD-NEW-04; NS-36
- **Files:** `admin/src/features/recovery/**`, `admin/src/features/emergency/**`, migration `m9_13_emergency_export.sql` (`admin_emergency_withdraw` (invite batch / single grant / CMS placement / approved kill-switch flags), `admin_export_restricted` (aggregate counts or audit extracts only; no phones/verification/CRM; owner approval; expiring signed URL; audited)), tests
- **Steps:** recovery case UI enforcing two different reviewers (pending second review state); emergency console with banner "withdrawing a campaign does not cancel signed agreements"; restricted export with redaction preview.
- **Acceptance criteria:** the same staff member cannot approve both recovery steps; export never contains phone numbers (test scans output).
- **Tests:** pgTAP; Playwright.
- **DoD:** every action requires step-up MFA.

### M9-14 — Legal documents and eligibility policy records
- **Depends on:** M9-01, M6-01 · **Requirements:** NFR-15, FR-S01, FR-S13, OD-01, OD-07 · **AT:** AT-31 (policy part), AT-35 · **UI reference:** —
- **Files:** migration `m9_14_legal_policy.sql` (`admin_publish_legal_doc` (new version; users re-consent on next sign-in when doc type requires), `admin_record_eligibility_policy` (Owner; requires legal reference text; creates new APPROVED version and retires old; triggers eligibility recompute job)), `admin/src/features/legal-docs/**`, tests
- **Steps:** versioned editors with markdown preview RTL; eligibility policy page shows current rule ("18–20: pending legal decision") and a form that requires a documented legal decision reference to change it.
- **Acceptance criteria:** changing the policy without a reference is impossible; recompute updates model eligibility states.
- **Tests:** pgTAP; Playwright.
- **DoD:** the software default remains "18–20 blocked" until an owner records OD-01.

### M9-15 — Staff management (full P0 UI)
- **Depends on:** M1-14 · **Requirements:** FR-A19, FR-A10 · **AT:** AT-57 · **UI reference:** AD-24 (two roles only), AD-NEW-09, AD-NEW-10
- **Files:** `admin/src/features/staff/**` (extends M1-14), tests
- **Steps:** staff list (role, status, MFA enrolled, last active), invite TRUST_SAFETY, permission grants (allowed set only), suspend/revoke, reset MFA (owner, audited), session revocation; allowlist status informational (OD-19).
- **Acceptance criteria:** only two roles selectable.
- **Tests:** Playwright.
- **DoD:** cannot remove last owner.
