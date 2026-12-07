# M8 — Notifications, Safety, Retention & Account Management

Goal: transactional inbox + push for every booking and collaboration event, preference center, report/block/appeal, home-visit safety, first-party retention events, and account self-service.

---

### M8-01 — Notifications backend (inbox, templates, push)
- **Depends on:** M3-11, M1-07, M6-13, M6-14 · **Requirements:** FR-N01, FR-N02, FR-N03, FR-RT07, Design §10 · **AT:** AT-40 · **UI reference:** —
- **Files:** migration `m8_01_notifications.sql` (`notifications` + Realtime publication for this table only + owner-only RLS `UPDATE` with a column grant on `read_at` only — the explicit exception listed in `security-model.md` §4 / ADR-17 item 6), `supabase/functions/jobs-dispatch/handlers/notify.ts`, `supabase/functions/_shared/adapters/push/{PushAdapter.ts,FcmHttpV1.ts,FakePush.ts}`, `supabase/functions/_shared/notification_templates.ts` (Arabic templates keyed by event), tests
- **Steps:**
  1. Map outbox events to recipients: booking (requested, confirmed, rejected, awaiting deposit, deposit marked sent, verified, hold expiring/expired, rescheduled, cancelled, completed, review available, dispute updates) and collaboration (application, invitation, offer/counter, approvals, verification required/result, confirmed, session reminder, deliverable due/submitted, payment events, review window, disputes, impactful report outcome) — PRD FR-N02/N03.
  2. Insert `notifications` (idempotent on `(user_id, event_id)`), params without phone/address.
  3. Push via FCM HTTP v1 (service account from secrets; `FakePush` outside prod); decrypt token in Edge; drop revoked/invalid tokens on FCM `UNREGISTERED`.
  4. Quiet hours apply only to non-transactional categories (MARKETING is not sent in V1 at all).
  5. Manual external customers (no account) never receive notifications.
- **Acceptance criteria:** every listed event produces exactly one inbox row per recipient even when dispatched twice; no promise of push delivery anywhere in copy.
- **Tests:** Deno handler tests (dedupe, recipient mapping, isolation: model A never notified about model B's agreement); pgTAP for mark-read RLS.
- **DoD:** template keys mirrored in ARB for in-app rendering.

### M8-02 — Flutter notifications: permission, FCM, inbox, routing
- **Depends on:** M8-01, M1-11 · **Requirements:** FR-N01 · **AT:** AT-40 · **UI reference:** AU-09, AU-12; NS-32
- **Files:** `lib/features/notifications/**`, `android/app` Firebase config (google-services.json **not committed**; per-flavor injection documented), tests
- **Steps:** pre-permission education screen (after first meaningful action, not at launch); Android 13+ runtime permission; denied state with settings link; token registration via `account.registerPushDevice` (rotate on refresh, unregister on sign-out); inbox with categories, unread dot, mark all read, empty state; realtime badge; tap → deep link route (resolving access like M4-11).
- **Acceptance criteria:** sign-out unregisters the device; notification tap on a restricted target shows restricted view.
- **Tests:** widget tests; unit tests for token lifecycle with mocks.
- **DoD:** works with notifications disabled (inbox only).

### M8-03 — Preference center
- **Depends on:** M8-01 · **Requirements:** FR-RT07, FR-RT09 (P1 hidden), NFR-16 · **AT:** AT-55 (P0 part) · **UI reference:** AU-16 (P0-scoped); NS-32
- **Files:** migration `m8_03_preferences.sql` (`retention_update_preferences`), `retention-command` handler, `lib/features/account/preferences/**`, tests
- **Steps:** transactional & safety rows shown locked ON with explanation; collaboration operational toggle (models/brands); rebook reminders opt-in; marketing opt-in (default off; nothing sent in V1); quiet hours window; weekly cap selector (stored for P1); analytics consent toggle (`ANALYTICS` consent); hide weekly digest/follow (P1).
- **Acceptance criteria:** transactional cannot be disabled via API (server rejects).
- **Tests:** pgTAP + widget.
- **DoD:** copy explains marketing messages are not sent yet.

### M8-04 — Safety backend: report, block, appeal
- **Depends on:** M1-15 · **Requirements:** FR-S08, FR-CL22, FR-A01, FR-A02, FR-S13 · **AT:** AT-35, AT-33 (report part), AT-30 (report part) · **UI reference:** —
- **Files:** migration `m8_04_safety_commands.sql` (`safety_report`, `safety_block`, `safety_unblock`, `safety_appeal`; triage rule mapping reason → severity and auto-case creation for CRITICAL/HIGH); `supabase/functions/safety-command/**`; contracts; tests
- **Steps:** report any target type with reason codes (`IMPERSONATION`, `UNSAFE_LOCATION`, `HARASSMENT`, `MINOR_RISK`, `RIGHTS_VIOLATION`, `FAKE_REVIEW`, `SPAM`, `OTHER`) + optional note. Also accept `HOME_VISIT_SAFETY` for a `BOOKING` with `location_mode=CLIENT_HOME` from the client or authorized business participant. Route it to the `HOME_VISIT_SAFETY` moderation queue without copying the home address into the report; rate limit; duplicate reports by the same user on the same target are merged; no automatic penalty from a single report (only `MINOR_RISK`/`UNSAFE_LOCATION` on castings trigger a **preventive restriction** pending review — **[proposed default]**, Product Owner to confirm); block: mutual invisibility in directory/castings/applications and no new invitations/applications between the two users/brand owner; appeal: links to a decision, creates `APPEAL` case.
Before the first preventive restriction ships, stop exposing `account_restrictions.created_by` and `moderation_case_id` to the restricted user: replace the M1-02 own-row table read with a `security_invoker` view of scope, reason code and dates only.
- **Acceptance criteria:** blocked model does not see the blocking brand's castings and vice versa.
- **Tests:** pgTAP for block effects; Deno for rate limits and the home-visit reason/target contract (both parties accepted; unrelated user, in-branch booking and wrong target rejected).
- **DoD:** reporter identity masked in all admin views except with `SENSITIVE_REVEAL`.

### M8-05 — Flutter safety: report sheet, block, safety center, reports & appeals
- **Depends on:** M8-04 · **Requirements:** FR-S08, FR-CL22, FR-S13 · **AT:** AT-35 · **UI reference:** AU-13, AU-14, AU-15, AU-24; NS-31
- **Files:** `lib/features/safety/**`, tests
- **Steps:** context-aware report sheet (reasons filtered by target type), block/unblock with confirmation, blocked list, safety center (rules + badge legend), my reports (status only), account standing (server-derived) and appeal form; remove prototype "simulate decision" buttons.
- **Acceptance criteria:** report available on look, brand, review, casting, model profile, agreement, session, booking.
- **Tests:** widget tests.
- **DoD:** enable the report buttons hidden in M4-03/M4-04/M7.

### M8-06 — Home-visit safety (FR-S11)
- **Depends on:** M4-06, M5-04, M8-05 · **Requirements:** FR-S11, Design §6.3, §26 · **AT:** AT-33 · **UI reference:** NS-14
- **Files:** `lib/features/booking/home_visit_safety/**`, migration `m8_06_home_visit.sql` (verify address reveal rule; `v_home_visit_card` for business), tests
- **Steps:** business side (MUA with CLIENT_HOME booking): address revealed only after CONFIRMED; "share visit details with a trusted contact" (Android share sheet text: time window, area — no continuous location); guidance for unable-to-enter/withdrawal; safety report shortcut (reason `HOME_VISIT_SAFETY`); client side: safety panel with the same report shortcut; legal doc HOME_VISIT_SAFETY linked.
- **Acceptance criteria:** before confirmation the business sees only the area, not the address (AT-33).
- **Tests:** pgTAP for reveal; an AT-33 integration test submits the report from each party's shortcut and verifies the report status and moderation category.
- **DoD:** no location tracking permission requested by the app.

### M8-07 — Retention events and role retention views
- **Depends on:** M3-11, M6-10 · **Requirements:** FR-RT06, FR-RT10, PRD §17.2, NFR-16 · **AT:** AT-54 · **UI reference:** —
- **Files:** migration `m8_07_retention_facts.sql` (`retention_event_facts`, salted hash function with salt from `app_config`(server-only), `v_admin_role_retention_weekly`), handler `jobs-dispatch/handlers/retention_facts.ts`, `docs/architecture/analytics-events.md` (event catalogue: name, trigger command, props, PII = none), tests
- **Steps:** map domain events to PRD §17.2 names (`booking_confirmed`, `rebook_service_confirmed`, `casting_published`, `agreement_confirmed`, `invite_claimed`, `promo_grant_issued`, …); meaningful actions per role (Design §38.3); `is_test` from account flag (`profiles.is_test`, add column; seeded/test accounts true); weekly active professionals, model 30-day meaningful return, client 60-day repeat booking.
- **Acceptance criteria:** facts contain no phone/name/address; test accounts excluded from views.
- **Tests:** pgTAP for views; Deno handler idempotency.
- **DoD:** promo grants never counted as revenue in any view.

### M8-08 — Account management (profile, phone change, deletion, export, legal docs)
- **Depends on:** M1-10, M1-07 · **Requirements:** §4.1 step 4, NFR-07, NFR-15, FR-S12 · **AT:** AT-42 (recovery part) · **UI reference:** AU-10, AU-17, AU-18; NS-33
- **Files:** `lib/features/account/**`, migration `m8_08_account_requests.sql` (`account_request_data_export` recording requests), tests
- **Steps:** edit name/avatar; phone change via Supabase phone change flow (OTP to new number) after re-auth; delete account request (explains consequences: bookings/agreements history retained per policy, profile anonymized); data export request (recorded; fulfilled manually by ops in V1); help & support (FAQ + contact via WhatsApp/email link — no in-app chat); legal documents viewer with versions.
- **Acceptance criteria:** phone change requires OTP on the new number.
- **Tests:** widget tests; integration for phone change with test OTP numbers.
- **DoD:** deletion processing job is M10-07.

### M8-09 — Brand ownership recovery (user side + review backend)
- **Depends on:** M2-01, M1-14 · **Requirements:** FR-A06, FR-A19 · **AT:** AT-05 (recovery), AT-42 · **UI reference:** AU-18 (recovery section); NS-34
- **Files:** migration `m8_09_ownership_recovery.sql` (`brand_request_ownership_recovery`, `admin_review_recovery` with first/second reviewer rules), handlers (`brand-command`, `ops-command`), `lib/features/account/recovery/**`, tests
- **Steps:** requester (signed in with the new phone) submits brand slug + evidence checklist (free-text references, no document upload in V1); case `OWNERSHIP_RECOVERY`; first reviewer recommends; **second reviewer must differ from first, requester and current owner** → approve transfers ownership (old owner membership REVOKED, new OWNER ACTIVE) atomically, notifies both numbers; status visible to requester.
- **Acceptance criteria:** same staff member cannot perform both reviews; knowledge of the old number alone is never sufficient.
- **Tests:** pgTAP for reviewer constraints and atomic transfer.
- **DoD:** admin UI in M9-13.
