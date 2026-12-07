# M3 — Service Booking Engine (backend)

Goal: availability preview, atomic request/confirm with first-confirm-wins, holds, manual deposits, reschedule, cancel, completion, no-show, disputes, attribution — with zero double booking under concurrency. All logic in SQL commands; Edge only gates and validates.

Common to every command task in this milestone: add the route to `supabase/functions/booking-command/` (create from `_template` in the first task), add request/response schemas + fixtures under `contracts/`, write pgTAP for SQL rules and a Deno integration test including an idempotent replay.

---

### M3-01 — Booking tables
- **Depends on:** M2-03, M2-09 · **Requirements:** FR-B07, FR-BO01, FR-BO05, FR-BO10, FR-S11 · **AT:** AT-09, AT-14, AT-18, AT-49 · **UI reference:** —
- **Files:** migration `m3_01_booking_tables.sql`; pgTAP `booking/m3_01_booking_tables.test.sql`
- **Steps:**
  1. Tables `service_bookings`, `booking_items`, `booking_item_allocations`, `booking_private_details`, `booking_deposits`, `booking_events` (append-only), `booking_disputes`, `booking_source_attributions`, `attribution_policy_versions` (seed v1 = rules in state-machines §B.1), `rebook_source_links` — data dictionary §5.
  2. Checks: `external_channel` not null iff `booking_origin='MANUAL_EXTERNAL'`; `scheduled_end_at > scheduled_start_at`; immutable `booking_origin` (trigger).
  3. FK from bookings to `policies(id, version)`; enable the policies immutability trigger from M2-02.
  4. RLS: client reads own bookings/items/deposit/events (event `note` filtered by view `v_my_booking_events`); brand members read bookings of branches where they hold `BOOKINGS_VIEW`; `booking_private_details` per security model §4 (status-dependent).
  5. Views: `v_my_bookings` (client), `v_brand_bookings` (members; includes `customer_relationship`, origin, channel; customer phone masked unless `CRM_CONTACT_VIEW`).
- **Acceptance criteria:** manager of branch A cannot read branch B bookings; client cannot read another client's booking by id.
- **Tests:** RLS allow/deny matrix (client A/B, owner, manager A/B, anon); home address hidden before CONFIRMED.
- **DoD:** no write grants to `authenticated`.

### M3-02 — CRM tables
- **Depends on:** M3-01 · **Requirements:** FR-C01, FR-C02, FR-C05, FR-S12 · **AT:** AT-15, AT-20, AT-34 · **UI reference:** —
- **Files:** migration `m3_02_crm_tables.sql`; pgTAP `crm/m3_02_crm_tables.test.sql`
- **Steps:** tables `brand_customers`, `customer_consents`, `brand_customer_notes`; FK `service_bookings.brand_customer_id`; view `v_brand_customers` (phone masked unless `CRM_CONTACT_VIEW`; managers only see customers that have bookings in their branches); keep external and verified in-app identities separate; do not merge/link external records by matching phone in V1. Phone is nullable and can repeat across distinct identities; enforce a unique `(brand_id, linked_user_id)` for non-null `linked_user_id` on non-erased in-app records.
- **Acceptance criteria:** brand B can never see brand A's customers even with same phone; an in-app booking with the same phone as an external record does not merge or link it.
- **Tests:** RLS matrix; masking; uniqueness.
- **DoD:** note length check ≤ 500.

### M3-03 — Availability preview (`booking.preview`)
- **Depends on:** M3-01 · **Requirements:** FR-B07, FR-BO09, FR-BO13, FR-D06, §7.1 steps 1–3, Design §7.1 · **AT:** AT-09, AT-17, AT-02, AT-06 · **UI reference:** CL-15/16 (consumer), BZ-05
- **Files:** migration `m3_03_booking_preview.sql` (`command.booking_preview`, internal `command._candidate_slots`, `command._plan_itinerary`, `command._quote`); `booking-command` handler `preview.ts` (anon allowed, IP/device rate limit); contracts `booking.preview.*`; tests
- **Steps:**
  1. Input: `branch_id`, `items[{branch_service_id, quantity}]`, `execution_mode` per group, `location_mode`, `client_area_id?`, `date` (local), optional `attribution_token`.
  2. Validate brand PUBLISHED, branch ACTIVE, services active in branch, location mode allowed, coverage for client area (travel fee + buffer).
  3. Generate candidate start times on a 15-minute grid inside working hours (branch timezone → UTC), excluding time blocks.
  4. For each candidate, plan items: PARALLEL groups need enough distinct resource units at the same time; SEQUENTIAL chains follow order with buffers; compute per-resource peak demand vs `capacity_units` minus ACTIVE reservations (excluding expired holds by `hold_expires_at > now()`).
  5. If PARALLEL infeasible but SEQUENTIAL feasible, return the slot with `plan_kind: "SEQUENTIAL_ALTERNATIVE"` — never silently switched.
  6. Quote: per-item snapshot (price, duration, deposit), travel fee, total, deposit total, policy version, `requires_approval`, `hold_policy`.
  7. Return up to 40 slots `{start_at_utc, end_at_utc, plan_kind, items[{start,end}]}` + quote + `branch_timezone`. Read-only: no writes.
- **Acceptance criteria:** bride + bridesmaid (2 makeup in PARALLEL) with only one makeup artist resource returns only `SEQUENTIAL_ALTERNATIVE` slots (PRD §7.4 scenario); total duration = max end − min start.
- **Tests (pgTAP):** scenario fixtures for AT-09 (parallel vs sequential), capacity >1 partial overlap (AT-11 read side), time blocks, coverage fee, Cairo DST transition day: no slot skipped/duplicated unexpectedly (AT-17).
- **DoD:** p95 under 300 ms on seed data locally (measured, noted; formal targets in M10-04).

### M3-04 — Reservation core (locks, hold expiry, exclusion, peak capacity)
- **Depends on:** M3-01 · **Requirements:** FR-BO01, FR-BO02, FR-BO03, FR-BO04 paragraph, NFR-01, NFR-02, Design §7.2–7.3 · **AT:** AT-10, AT-11, AT-13 · **UI reference:** —
- **Files:** migration `m3_04_reservation_core.sql` (`command._reserve_resources(p_allocations jsonb, p_kind, p_hold_expires_at, p_source_type, p_source_id)`, `command._release_reservations(p_source_type, p_source_id, p_to_status)`, `command._consume_hold(p_source…)`, `command._expire_stale_holds(p_resource_ids uuid[])`); pgTAP `capacity/m3_04_reservation_core.test.sql`
- **Steps:**
  1. Lock involved `resources` rows `FOR UPDATE` ordered by `id` (deadlock-safe).
  2. Expire stale holds on those resources (`TEMP_HOLD ACTIVE` with `hold_expires_at <= now()` → `EXPIRED`) before any check.
  3. Check `time_blocks` overlap → `SLOT_UNAVAILABLE`.
  4. For every capacity reject an allocation larger than capacity and validate combined demand across the entire call. Capacity 1: insert and rely on the EXCLUDE constraint; catch `exclusion_violation` → `SLOT_UNAVAILABLE`.
  5. Capacity > 1: compute peak concurrent units over the requested interval using boundary points of overlapping ACTIVE reservations (sweep), reject if `peak + units > capacity_units`.
  6. All allocation failures roll back the entire allocation attempt (all-or-nothing, FR-BO13); a late deposit verification is a committed domain outcome, not an allocation exception that rolls back its deposit/event/expiry writes.
  7. `_consume_hold`: TEMP_HOLD ACTIVE → CONSUMED and insert CONFIRMED_* rows in the same call; if the hold is expired or already expired by sweep → return `HOLD_EXPIRED` as a committed result to the caller, without creating confirmed rows. The deposit command records verification and expiry atomically and stores the result for idempotent replay.
  8. Deadlock/serialization failure surfaces as `CONFLICT_RETRY` (retryable).
- **Acceptance criteria:** partial overlap on capacity 2 (A 10–12, B 11–13, new 11:30–12:30) is rejected (peak 3) while 12–13 is accepted (peak 2).
- **Tests:** pgTAP truth tables for capacity 1 and >1, hold expiry under lock without cron, consumed holds not counted.
- **DoD:** functions not executable by `authenticated`.

### M3-05 — `booking.request` (client and manual), snapshots, origin, relationship
- **Depends on:** M3-02, M3-03, M3-04, M2-10 · **Requirements:** §7.1 steps 4–5, FR-B07, FR-B08, FR-BO03, FR-BO05, FR-BO07, FR-BO10, FR-BO11, FR-BO14, FR-C02, FR-C06, FR-RT05 · **AT:** AT-09, AT-12, AT-15, AT-18 · **UI reference:** CL-17, BZ-02
- **Files:** migration `m3_05_booking_request.sql` (`command.booking_request`); handler `request.ts` (verifies `attribution_token` via `_shared/attribution.ts` and passes verified claims to SQL); contracts; tests
- **Steps:**
  1. Recompute preview for the chosen slot inside the transaction (never trust client quote); if price/policy changed vs client's `quote_hash` → `VALIDATION_ERROR` code `QUOTE_CHANGED` with the new quote (UI shows re-check, NS-10).
  2. Actor paths: Client (`created_via=CLIENT_APP`, `client_user_id=actor`, not restricted, rate limit `booking.request`); Business (`MANUAL_BOOKING_CREATE` on branch, `created_via=BUSINESS_APP`, requires `external_channel`, customer name; select an authorized existing `brand_customer_id` within the actor’s branch/brand scope or create an external `brand_customers` record with optional phone and `phone_source=ENTERED_BY_BRAND` when present; never match or merge across sources by phone, and never creates an auth user).
  3. Derive `booking_origin` and confidence (state-machines §B.1), `customer_relationship` (§B.2), `commission_eligible=false` while flag OFF; write `booking_source_attributions`.
  4. Client in-app booking: upsert by `(brand_id, linked_user_id=client_user_id)` with `phone_source=CLIENT_ACCOUNT`; do not match an external customer by phone.
  5. For a client request, follow state-machines §A.1 rows 1–3: approval → `REQUESTED` (no reservation; `request_expires_at = now + booking_request_ttl_hours`); deposit (no approval) → `AWAITING_DEPOSIT` + `_reserve_resources(TEMP_HOLD, now + hold_ttl)`; otherwise → `CONFIRMED` + `CONFIRMED_BOOKING` reservations. Manual bookings with no deposit may be confirmed; recording a verified deposit additionally requires `DEPOSITS_VERIFY`. A required unverified deposit follows `AWAITING_DEPOSIT` with a hold; `MANUAL_BOOKING_CREATE` alone never grants verification.
  6. Snapshots on items, totals, policy version, deposit record (`NOT_REQUIRED`/`REQUIRED`, or `VERIFIED_MANUALLY` for a manual actor with both permissions); for verified manual creation persist verifier, time, deposit snapshot, booking event and audit in the same transaction; home address into `booking_private_details`.
  7. Events + audit + outbox (`booking.requested` / `booking.confirmed`).
- **Acceptance criteria:** manual creator lacking `DEPOSITS_VERIFY` is denied an already-received selection without any booking or deposit writes; verified creation records the authorized verifier and snapshot atomically; same-phone external and in-app identities stay separate; client payload containing `booking_origin` is rejected by schema; manual booking has no `client_user_id`, origin `MANUAL_EXTERNAL`; editing the catalogue later doesn't change snapshots (AT-14 part).
- **Tests:** pgTAP for each path; Deno: tampered token → origin `UNKNOWN`; replay returns same booking id; AT-18 cases.
- **DoD:** request schema has no origin/relationship fields.

### M3-06 — `booking.confirm`, `booking.reject`, request expiry
- **Depends on:** M3-05 · **Requirements:** FR-BO03, FR-BO04, FR-BO14, NFR-01 · **AT:** AT-12 · **UI reference:** BZ-17 actions
- **Files:** migration `m3_06_booking_confirm_reject.sql`; handlers; contracts; tests
- **Steps:**
  1. `confirm` (B `BOOKINGS_MANAGE`, expected_version): if `now > request_expires_at` → set `EXPIRED`, return `ILLEGAL_TRANSITION` code `REQUEST_EXPIRED`; else reserve (hold if deposit required → `AWAITING_DEPOSIT`, else confirmed → `CONFIRMED`). On `SLOT_UNAVAILABLE` the booking stays `REQUESTED` and the response includes up to 5 alternative slots from preview.
  2. `reject` with `reason_code` (+ optional alternative slots text) → `REJECTED`.
  3. `command.expire_due_requests()` for the job (M3-11) — lazy expiry in commands is authoritative.
- **Acceptance criteria:** two REQUESTED bookings for the same capacity-1 slot: first confirm succeeds, second gets `SLOT_UNAVAILABLE` with alternatives (AT-12).
- **Tests:** pgTAP; Deno replay.
- **DoD:** outbox events for client notifications.

### M3-07 — Deposit and refund events
- **Depends on:** M3-06 · **Requirements:** FR-BO04, PD-09, §7.2 deposit enum · **AT:** AT-13 · **UI reference:** CL-26 deposit card, BZ deposit verify; NS-12
- **Files:** migration `m3_07_deposit_refund.sql` (`command.booking_deposit_event`, `command.booking_refund_event`); handlers; contracts; tests
- **Steps:** implement state-machines §A.2 exactly, including: client may set `INSTRUCTIONS_SHOWN`, `MARKED_SENT` (with optional reference text ≤ 60 chars, no images); business with `DEPOSITS_VERIFY` sets `VERIFIED_MANUALLY` → runs `_consume_hold` + `CONFIRMED` in the same transaction; expired hold, including one already expired by sweep → deposit recorded, booking `EXPIRED`, committed domain outcome `HOLD_EXPIRED` (no exception rolling back the writes), `next_action:"REBOOK_OR_REFUND"`. Resolve idempotency replay before version checking; when only the authoritative expiry sweep changed the expected booking version, permit this late verification under lock and record it once; reject other stale versions with `VERSION_CONFLICT` and no writes. `FAILED_OR_DISPUTED` opens a booking dispute; refunds per §A.2.
- **Acceptance criteria:** late verification before or after expiry sweep commits the event and EXPIRED status without confirming or restoring capacity; replay does not duplicate the event, sweep-only stale version succeeds, unrelated stale version is rejected without writes (AT-13); client cannot set `VERIFIED_MANUALLY`.
- **Tests:** pgTAP per transition and actor; Deno.
- **DoD:** response/UI copy keys say "manual verification" (no bank wording).

### M3-08 — Cancel and atomic reschedule
- **Depends on:** M3-06 · **Requirements:** FR-B08, FR-BO06, FR-BO08 · **AT:** AT-14, AT-16 · **UI reference:** CL-28/29; NS-13
- **Files:** migration `m3_08_cancel_reschedule.sql`; handlers; contracts; tests
- **Steps:**
  1. `cancel`: actor client → `CANCELLED_BY_CLIENT`; business → `CANCELLED_BY_BUSINESS` (reason required); release reservations; compute policy consequence from snapshot (e.g., deposit retained/refund due) and return it; outbox.
  2. `reschedule`: new slot planned (preview logic); under ordered resource locks validate against other reservations while excluding only this booking’s old allocations, then swap in the same transaction; failure leaves the original untouched and returns `SLOT_UNAVAILABLE` + alternatives. Client allowed only per state-machines §A.3 [proposed default].
- **Acceptance criteria:** reschedule to an unavailable slot keeps the original reservation ACTIVE (AT-14); a partially overlapping move on the same resource succeeds when no other demand conflicts, but another reservation still blocks it.
- **Tests:** pgTAP incl. concurrent reschedule vs new booking (also in M3-10).
- **DoD:** snapshots of price are not recalculated on reschedule (same items); if duration changed in catalogue, original snapshot duration is used.

### M3-09 — Completion, client acknowledgement, no-show, disputes, review eligibility
- **Depends on:** M3-06 · **Requirements:** FR-BO08, FR-R02, FR-R03 · **AT:** AT-16, AT-38 (eligibility part) · **UI reference:** NS-13
- **Files:** migration `m3_09_complete_noshow_dispute.sql` (`booking_complete`, `booking_client_ack_completion`, `booking_mark_no_show`, `booking_report_dispute`, `command._recompute_review_eligibility(booking_id)`); handlers; contracts; tests
- **Steps:** implement state-machines §A.1 rows 12–13, §A.5; `reportDispute` (either party; reason codes `SERVICE_NOT_PROVIDED`, `NO_SHOW_CONTESTED`, `DEPOSIT`, `QUALITY`, `SAFETY`, `OTHER`) creates `booking_disputes(OPEN)` and freezes eligibility; client ack sets `client_completion_ack_at` and eligibility; job (M3-11) sets eligibility when the window passes.
- **Acceptance criteria:** manual bookings never get `review_eligible_at`; business-only COMPLETED without ack becomes eligible only after the window and with no open dispute.
- **Tests:** pgTAP with explicit timestamps.
- **DoD:** no-show grace period from `app_config` (`no_show_grace_minutes`, default 30 — add key).

### M3-10 — Concurrency race test suite (bookings)
- **Depends on:** M3-04…M3-09 · **Requirements:** NFR-01, NFR-02, PRD §21 gate 2 · **AT:** AT-10, AT-11, AT-12, AT-13, AT-14 · **UI reference:** —
- **Files:** `supabase/tests/concurrency/_harness.ts`, `booking_capacity1.test.ts`, `booking_capacity_n.test.ts`, `booking_first_confirm_wins.test.ts`, `booking_hold_expiry.test.ts`, `booking_reschedule_race.test.ts`
- **Steps:** local-only trusted harness opens N parallel connections as `edge_command`, begins an explicit transaction on each, installs that fixture actor's authenticated ADR-17 context transaction-locally on the same connection, and executes commands simultaneously (barrier); never expose this fixture context setter to clients. Include missing-context denial and connection reuse after commit/rollback, then, repeats each scenario ≥ 200 iterations with randomized timing; asserts invariants by querying reservations (no overlapping ACTIVE on capacity 1; per-segment units ≤ capacity), exactly-one-winner counts, no orphan holds, no partial allocations.
- **Acceptance criteria:** 0 violations across all iterations (AT-10, AT-11, AT-12); hold expiring during concurrent confirm never double-counts (AT-13).
- **Tests:** these are the tests; wired into `tool/ci/backend`.
- **DoD:** session-vs-booking race added in M6-10.

### M3-11 — Jobs: cron, outbox dispatch, expiry and eligibility sweeps
- **Depends on:** M1-03, M1-04, M3-06, M3-09 · **Requirements:** FR-BO03, FR-A05, NFR-06, ADR-26 · **AT:** AT-44, AT-50 (redelivery part) · **UI reference:** —
- **Files:** `supabase/functions/jobs-dispatch/**`; migration `m3_11_jobs.sql` (`command.claim_outbox_batch`, `command.complete_outbox`, `command.fail_outbox`, `command.sweep_expirations`, `cron.schedule` entries calling the function URL with `JOBS_CRON_SECRET`); tests
- **Steps:** claim with `FOR UPDATE SKIP LOCKED` (batch 50); handler registry by `event_type` (initial handlers: no-op logger; notifications in M8-01; retention facts in M8-07); exponential backoff; `DEAD` after 8 attempts; sweeps: expire REQUESTED past TTL, mark expired holds, compute review eligibility after windows, grant expiry reminders (M9-09 registers handler); prune `private.rate_limit_buckets` whose window has ended and `private.command_idempotency` rows older than the retention in `app_config` (keep it well above the 7-day client key purge in `CommandClient.purgeStale`).
- **Acceptance criteria:** processing the same event twice has no extra side effects (handlers idempotent on `event_id`); stopping cron does not affect correctness of confirmations (holds still expire lazily).
- **Tests:** Deno tests with injected failures; pgTAP for claim concurrency (two workers never get the same row).
- **DoD:** health view `v_admin_health_outbox` (lag, dead count) created for M9-12.
