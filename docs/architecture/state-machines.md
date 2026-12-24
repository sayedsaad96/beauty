# State Machines & Derivation Rules

Required by Design v1.6 §25.4 item 2 before SQL. Status values are canonical (PRD §7.2, §9.7). Every transition below is implemented **only** inside the named `command.*` function, writes an event row (`booking_events` / `fulfillment_events` / `audit_events`) and an outbox event, and checks `expected_version`. Any transition not listed is illegal and returns `ILLEGAL_TRANSITION`.

Rows marked **[proposed default]** fill gaps the documents left open (DOC-10, DOC-11, DOC-16); they need Product Owner confirmation (OD-17) but do not contradict any approved rule.

Legend — Actor: **C** Client who owns the booking · **B(p)** brand member holding permission *p* (Owner holds all) · **SYS** system (lazy check under lock, or job) · **TS** admin with moderation permission · **M** the Model party · **BS** brand signer with `SIGN_COLLABORATION`.

---

## A. Service booking

### A.1 `booking_status`

| # | From → To | Command | Actor | Guards | Capacity effect |
|---|---|---|---|---|---|
| 1 | ∅ → `REQUESTED` | `booking.request` | C | any item `requires_approval`; snapshots valid; client not restricted | none (no hold) — FR-BO03 |
| 2 | ∅ → `AWAITING_DEPOSIT` | `booking.request` | C or B(`MANUAL_BOOKING_CREATE`) | client requires no approval; manual actor can choose awaiting deposit; deposit required; capacity available | `TEMP_HOLD` ACTIVE for all allocations, `hold_expires_at = now + hold_ttl` |
| 3 | ∅ → `CONFIRMED` | `booking.request` | C or B(`MANUAL_BOOKING_CREATE`) | client requires no approval; manual actor can confirm; no deposit (or manual booking with deposit recorded as `VERIFIED_MANUALLY` by B holding both `MANUAL_BOOKING_CREATE` and `DEPOSITS_VERIFY`); capacity available | `CONFIRMED_BOOKING` ACTIVE |
| 4 | `REQUESTED` → `AWAITING_DEPOSIT` | `booking.confirm` | B(`BOOKINGS_MANAGE`) | deposit required; capacity available now | `TEMP_HOLD` ACTIVE |
| 5 | `REQUESTED` → `CONFIRMED` | `booking.confirm` | B(`BOOKINGS_MANAGE`) | no deposit; capacity available now (first confirm wins, AT-12) | `CONFIRMED_BOOKING` ACTIVE |
| 6 | `AWAITING_DEPOSIT` → `CONFIRMED` | `booking.depositEvent(VERIFIED_MANUALLY)` | B(`DEPOSITS_VERIFY`) | hold still ACTIVE and `hold_expires_at > now` under lock (DOC-09) | hold → `CONSUMED`; `CONFIRMED_BOOKING` ACTIVE (same tx) |
| 7 | `REQUESTED` → `REJECTED` | `booking.reject` | B(`BOOKINGS_MANAGE`) | reason code; optional alternative slots | none |
| 8 | `REQUESTED` → `EXPIRED` | SYS | — | `now > request_expires_at` | none |
| 9 | `AWAITING_DEPOSIT` → `EXPIRED` | SYS | — | hold expired (lazy under lock or job) | hold → `EXPIRED` |
| 10 | `REQUESTED`/`AWAITING_DEPOSIT`/`CONFIRMED` → `CANCELLED_BY_CLIENT` | `booking.cancel` | C | policy snapshot allows; deposit consequences per policy | hold/confirmed → `RELEASED` |
| 11 | `REQUESTED`/`AWAITING_DEPOSIT`/`CONFIRMED` → `CANCELLED_BY_BUSINESS` | `booking.cancel` | B(`BOOKINGS_MANAGE`) | reason code required | → `RELEASED` |
| 12 | `CONFIRMED` → `COMPLETED` | `booking.complete` | B(`BOOKINGS_MANAGE`) | `now ≥ scheduled_start_at`; sets `review_eligible_at` per §A.5 | reservation stays (history) |
| 13 | `CONFIRMED` → `NO_SHOW` | `booking.markNoShow` | B(`BOOKINGS_MANAGE`) | `now ≥ scheduled_start_at + grace`; client may dispute within window | reservation stays |
| 14 | `CONFIRMED` → `CONFIRMED` (new time) | `booking.reschedule` | B(`BOOKINGS_MANAGE`); C per §A.3 | under ordered locks validate replacement excluding only this booking’s old allocations, then swap in the same transaction (FR-BO06) | new ACTIVE, old `RELEASED`; on failure nothing changes |

Disputes (`booking.reportDispute`) do not change `booking_status`; they create `booking_disputes` (`OPEN` → `UNDER_REVIEW` → `RESOLVED`/`REJECTED`) and freeze review eligibility while open.

The no-show grace uses `no_show_grace_minutes` and defaults to 30 minutes after the scheduled start. For a booking marked `NO_SHOW`, the client's dispute window starts when the brand records the no-show. It uses `service_completion_dispute_window_hours`, which defaults to 72 hours. Either party can report a dispute using one of the supported reason codes.

### A.2 `deposit_status`

| From → To | Command | Actor | Notes |
|---|---|---|---|
| ∅ → `NOT_REQUIRED` / `REQUIRED` | `booking.request` | SYS | from branch_service snapshot |
| `REQUIRED` → `INSTRUCTIONS_SHOWN` | `booking.depositEvent(INSTRUCTIONS_SHOWN)` | C (app shows instructions) | instructions snapshot stored |
| `REQUIRED`/`INSTRUCTIONS_SHOWN` → `MARKED_SENT` | `booking.depositEvent(MARKED_SENT)` | C | client claim only — UI must say "you marked it as sent" |
| `REQUIRED`/`INSTRUCTIONS_SHOWN`/`MARKED_SENT` → `VERIFIED_MANUALLY` | `booking.depositEvent(VERIFIED_MANUALLY)` | B(`DEPOSITS_VERIFY`) | triggers A.1 #6; if hold expired or was already expired by a sweep: deposit recorded, booking remains/becomes `EXPIRED`, committed domain outcome `HOLD_EXPIRED`, next_action `REBOOK_OR_REFUND`; no exception rolls back these writes; check idempotent replay first and accept a stale expected version only if the sole intervening booking change was the expiry sweep; reject other stale writes (AT-13) |
| `MARKED_SENT` → `FAILED_OR_DISPUTED` | `booking.depositEvent(FAILED_OR_DISPUTED)` | B(`DEPOSITS_VERIFY`) or C | opens booking dispute |
| `VERIFIED_MANUALLY`/`FAILED_OR_DISPUTED` → `REFUND_PENDING` | `booking.refundEvent(REFUND_PENDING)` | B(`DEPOSITS_VERIFY`) | after cancellation per policy, or dispute resolution |
| `REFUND_PENDING` → `REFUNDED` | `booking.refundEvent(REFUNDED)` | B marks sent; C acknowledges; TS may close on dispute | never claims bank verification |

Both commands take the booking ID and booking version. `payload.event` selects the deposit or refund transition. The successful response returns the new deposit state and booking version. `MARKED_SENT` accepts the optional `payload.reference` (60 characters maximum), visible to the booking client and authorized deposit staff.

Cancellation-based refunds read `refund_rules.on_cancellation` on the booking's policy version. The corresponding `CANCELLED_BY_CLIENT` or `CANCELLED_BY_BUSINESS` key must explicitly contain the JSON boolean `true`. For a dispute-based refund, the brand supplies `payload.dispute_id` for a dispute on this booking resolved with `REFUND_DUE`. The `REFUNDED` transition records who made the manual confirmation. A moderation closure supplies the linked dispute ID and requires AAL2 and live `MODERATION_DECIDE` permission.

### A.3 Reschedule rule [proposed default, OD-17]
Business can reschedule any `CONFIRMED` booking. A Client can self-reschedule only if (a) the original booking had `requires_approval_snapshot = false`, (b) `now` is before the policy snapshot's reschedule cutoff, (c) the new slot is available — executed atomically; otherwise the UI offers cancel (per policy) or WhatsApp contact.

Client self-reschedule reads the nonnegative integer `reschedule_rules.cutoff_minutes` from the booked policy version. The cutoff is measured before the current scheduled start. The move keeps the booked item schedule, buffers and assigned resources, and checks them against current branch hours, blocks and other reservations. The only new input is `payload.start_at_utc`.

Client cancellation requires `cancellation_rules.client_allowed = true` on the booked policy version. The optional nonnegative integer `cancellation_rules.cutoff_minutes` defaults to zero. A brand cancellation requires `payload.reason_code`. The cancel response includes `deposit_consequence` in the JSON string in `next_action`.

### A.4 Hold (`resource_reservations` with `TEMP_HOLD`)

`ACTIVE` → `CONSUMED` (confirmation) · `ACTIVE` → `RELEASED` (cancel/reject) · `ACTIVE` → `EXPIRED` (TTL, evaluated under resource lock before any overlap check; cron only cleans up). `CONSUMED`/`EXPIRED`/`RELEASED` never count toward capacity (PRD FR-BO04 paragraph).

### A.5 Service review eligibility (FR-R02, FR-R03)
`review_eligible_at` requires a `COMPLETED` booking from `MARKETPLACE_DISCOVERY` or `BRAND_SHARE_LINK` with a client account. It becomes eligible when the client acknowledges completion or the configured completion dispute window elapses. An `OPEN` or `UNDER_REVIEW` dispute clears eligibility in either case. One review per booking.

---

## B. Derivation rules (server-side only)

### B.1 `booking_origin` (FR-BO10, ADR-21)

| Condition (evaluated in order) | Origin | Confidence |
|---|---|---|
| Created by a brand member (`created_via = BUSINESS_APP`) | `MANUAL_EXTERNAL` (+ required `external_channel`) | HIGH |
| Valid `attribution_token` of kind `SHARE_LINK` for this brand within TTL | `BRAND_SHARE_LINK` | HIGH |
| Valid token of kind `DISCOVERY` for this brand within TTL | `MARKETPLACE_DISCOVERY` | MEDIUM |
| Client app request with no/invalid token | `UNKNOWN` | NONE |

Rebook (FR-RT01) follows the same table for the *current* entry; it never inherits an older origin. `commission_eligible` is always `false` while `MARKETPLACE_COMMISSION` is OFF; when P1 enables it, only `MARKETPLACE_DISCOVERY` + `customer_relationship = NEW` + confidence ≥ MEDIUM + brand accepted fee policy can be `true` (PRD §7.5).

### B.2 `customer_relationship`
`RETURNING` if the brand has a prior `COMPLETED` booking for the same `client_user_id` or the same `brand_customer_id`; `NEW` if the client/customer is identifiable and has none; `UNKNOWN` for manual bookings without a customer record.

### B.3 Booking duration
`scheduled_start_at = min(item.start_at)`, `scheduled_end_at = max(item.end_at)`; never the sum of durations (FR-B07). Parallel items require enough distinct resource units; otherwise preview returns the sequential alternative for explicit user acceptance — never a silent switch (Design §6.5).

---

## C. Collaborations

### C.1 `casting_status` (+ derived `casting_review_state`)

| From → To | Command | Actor | Guards / effects |
|---|---|---|---|
| ∅ → `DRAFT` | `casting.create` (part of `casting.publish` flow) | B(`COLLAB_CASTING_WRITE`) | brand trust `ACTIVE`; venue_type not private home; within monthly entitlement |
| `DRAFT` → `DRAFT` (review `PENDING`) | `casting.submitForReview` / `casting.publish` | same | no previously approved first casting for brand, brand flagged high-risk, or edited after rejection → under a brand-level lock creates `moderation_cases(FIRST_CASTING_REVIEW)`; not visible to models |
| `DRAFT` → `PUBLISHED` | `casting.publish` or `admin.reviewCasting(APPROVE)` | B / TS | review not required or `APPROVED` for this revision; creates the `collaboration_sessions` row (`SCHEDULED`) if absent |
| `PUBLISHED` → `CLOSED` | `casting.close` | B | stops new applications; existing agreements unaffected |
| `DRAFT`/`PUBLISHED` → `CANCELLED` | `casting.cancel` | B | cascades: open applications → `EXPIRED`; unconfirmed agreements → `CANCELLED`; confirmed agreements require `collaboration.cancelSession` |
| derived "FILLED" | — | — | `PUBLISHED` and count(active confirmed agreements including those `DISPUTED` after confirmation) ≥ `model_slots`; new confirms beyond slots fail `CASTING_FULL` under casting row lock |

Material edits to a `PUBLISHED` casting that was reviewed create a new `revision`; if the brand still requires review, the casting returns to `DRAFT` + `PENDING` [proposed default].

### C.2 `application_status`

| From → To | Command | Actor |
|---|---|---|
| ∅ → `SUBMITTED` | `casting.apply` | M (eligible, not blocked, rate-limited, no duplicate) |
| ∅ → `OFFERED` | `casting.inviteModel` (creates application with `origin=INVITED`; optional proposal is an unsigned draft until an authorized signer sends it; invitation alone permits decline/withdraw, not accept or counter of terms) | B(`COLLAB_CASTING_WRITE`) with directory access |
| `SUBMITTED` → `SHORTLISTED` / `DECLINED` | `casting.respondToApplication` | B |
| `SUBMITTED`/`SHORTLISTED` → `OFFERED` | `collaboration.offerOrCounter` | B (creates agreement `DRAFT` → `AWAITING_APPROVALS`, version 1) |
| `OFFERED` → `COUNTER_PROPOSED` | `collaboration.offerOrCounter` | M (only after a signed offer is sent; new agreement version) |
| `COUNTER_PROPOSED` → `OFFERED` | `collaboration.offerOrCounter` | B |
| `OFFERED`/`COUNTER_PROPOSED` → `ACCEPTED` | `collaboration.approveTerms` (second party approves a sent, signed current version; never an unsigned draft) | M or B |
| any non-terminal → `WITHDRAWN` | `casting.respondToApplication(WITHDRAW)` | M |
| `OFFERED` → `DECLINED` | `casting.respondToApplication(DECLINE)` | M |
| any non-terminal → `EXPIRED` | SYS | casting closed/cancelled or offer TTL passed |

No application state reserves time (FR-CL09).

`retention.rebookCollaboration` starts a separate invite-only session and unsigned draft for the same brand and model. Model-initiated drafts require an authorized brand publisher. Rebook invitations become visible and count toward the brand's invitation quota after the casting passes its publication rules. The new agreement follows the standard offer, approval and confirmation commands.

### C.3 `agreement_status`

| From → To | Trigger | Guards / effects |
|---|---|---|
| ∅ → `DRAFT` | offer/invite created | version 1 drafted |
| `DRAFT` → `AWAITING_APPROVALS` | offer sent | one party has signed the version |
| `AWAITING_APPROVALS` → `AWAITING_APPROVALS` | counter / amendment | new immutable version; prior signatures do not carry over (FR-CL07/CL08) |
| `AWAITING_APPROVALS` → `AWAITING_VERIFICATION` | both parties signed the **same** version | model verification not valid **or** eligibility ≠ `ELIGIBLE` |
| `AWAITING_APPROVALS`/`AWAITING_VERIFICATION` → `READY_TO_CONFIRM` | both signed + verification `PASSED` & unexpired + eligibility `ELIGIBLE` | — |
| `READY_TO_CONFIRM` → `CONFIRMED` | `collaboration.confirmAgreement` by BS | atomic: brand trust ACTIVE, signer permission + verified phone, slots available (casting lock), model busy slot free, session shared resources reserved if first confirmed agreement (`CONFIRMED_SESSION`), model `model_busy_slots` ACTIVE. Any failure → stays, typed error, nothing reserved (PRD §4.4) |
| any pre-confirm → `CANCELLED` | `collaboration.cancelAgreement` | either party |
| `CONFIRMED` → `CANCELLED` | `collaboration.cancelAgreement` | releases model busy slot; releases shared session reservation only if this was the last active confirmed agreement (FR-CL10) |
| `CONFIRMED` → `DISPUTED` | `collaboration.openDispute` (capacity-affecting) | **does not release** slot or resources |
| `DISPUTED` → `CONFIRMED` / `CANCELLED` | `admin.resolveDispute` (TS) or mutual resolution | release only on `CANCELLED` |

Amendment of a `CONFIRMED` agreement (`collaboration.amendAgreement` / `amendSession`): new version → affected parties re-sign → atomic swap under ordered locks, excluding only the old reservations and busy slots being replaced when checking capacity; if approvals are missing or allocation fails, the old confirmed version and its reservations stay in force (AT-26).

Eligibility & verification failures return `ELIGIBILITY_PENDING`, `CONFIRMATION_BLOCKED`, or `NOT_TRUSTED`; browsing/applying remain possible.

### C.4 `session_status`
`SCHEDULED` → `SESSION_COMPLETED` (`collaboration.completeSession`, B after `ends_at`; each affected model may contest within window) · `SCHEDULED` → `CANCELLED` (`collaboration.cancelSession`, BS; cancels all non-terminal agreements and releases all reservations).

### C.5 Fulfillment, deliverables, payment (per agreement)

| Field | Transitions | Actor rules |
|---|---|---|
| `fulfillment_status` | `OPEN` → `DELIVERY_PENDING` (session completed and deliverables owed); after session completion `OPEN` or `DELIVERY_PENDING` → `FULFILLED` when all deliverables are `RECEIVED`/`WAIVED` (true when none are owed) and payment is `RECEIVED_CONFIRMED`/`NOT_APPLICABLE` · any → `DISPUTED` (dispute opened) → `CLOSED_BY_RESOLUTION` (TS decision) | derived by SQL from deliverables + payment + disputes; never set by a single party's click |
| `deliverable_status` | `AWAITING_DELIVERY` → `LINK_SUBMITTED` (owing party, https URL) → `RECEIVED` / `REVISION_REQUESTED` (receiving party) → `LINK_SUBMITTED` … · any → `DISPUTED` · `AWAITING_DELIVERY` → `WAIVED` (receiving party) | |
| `payment_status` | `NOT_APPLICABLE` (TFP with no cash) · `AWAITING_PAYMENT` → `MARKED_SENT` (**payer only**) → `RECEIVED_CONFIRMED` (**payee only**) · `MARKED_SENT` → `DISPUTED` (payee) · `DISPUTED`/`RECEIVED_CONFIRMED` → `REFUND_PENDING` (TS decision) → `REFUNDED` (original payer acknowledges the refund) | Payment is recorded as «إقرار يدوي» (FR-CL13) |
| `dispute_status` | `OPEN` → `UNDER_REVIEW` (TS assigned) → `RESOLVED` / `REJECTED` with `resolution_code` | owner of a report cannot decide it |

An open or under-review dispute keeps fulfillment disputed until the last active dispute closes. A capacity dispute retains existing slots and resources. An explicit cancellation in a Trust & Safety decision releases the model slot, and the shared reservation is released when no confirmed participant still occupies it.

### C.6 Collaboration review gate (FR-R05, AT-39)
Eligibility requires participation confirmed by actual session completion and excludes cancelled agreements. After completion, eligibility opens when fulfillment reaches `FULFILLED` or `CLOSED_BY_RESOLUTION`, or when `session.ends_at + collab_review_max_wait_days` is reached, whichever qualifies first. An affecting dispute that covers the opening delays eligibility until the blocker clears.

Both parties share the deadline `eligible_at + collab_review_blind_days`. Reviews stay `SUBMITTED_HIDDEN` until both parties submit or that deadline arrives. An open or under-review dispute with `affects_reviews` freezes publication without moving a deadline that already opened. The scheduled sweep publishes due unpaired reviews and creates one moderation case per affecting dispute after `collab_dispute_escalation_days`.

---

## D. Trust, verification, eligibility

| Machine | Transitions |
|---|---|
| `brand_status` | `DRAFT` → `PUBLISHED` (`brand.publish`, owner; completeness checklist: name, slug, logo, ≥1 branch, ≥1 active branch_service, policy, WhatsApp) · `PUBLISHED` ↔ `PAUSED` (owner) · any → `RESTRICTED` (TS, reason, appeal) · `RESTRICTED` → previous (TS after appeal). Publishing never changes `trust_status`. |
| `brand_trust_status` | `NOT_REQUESTED` → `AUTO_CHECKS_PENDING` (`brand.requestProfessionalAccess`) → `ACTIVE` (all auto checks PASS, no risk signal) or `PENDING_REVIEW` (any FAIL/risk) → `ACTIVE`/`RESTRICTED` (TS) · `ACTIVE` → `RESTRICTED`/`REVOKED` (TS) |
| `verification_result` | `PENDING` (`verification.start`) → `PASSED`/`FAILED` (`verification.complete`, signed provider callback, deduped) · `PASSED` → `EXPIRED` (time) · `PENDING` → `CANCELLED` (user/timeout). FAILED allows retry within `verification_attempts_per_day`; never a permanent auto-reject. |
| `model_eligibility_state` | computed by `command.recompute_model_eligibility` from declared DOB (private), approved `eligibility_policies` version and evidence: age ≥ 21 → `ELIGIBLE`; 18–20 → `PENDING_REVIEW` while policy is unresolved (OD-01); evidence requested → `ADDITIONAL_EVIDENCE_REQUIRED`; < 18 or policy rejects → `INELIGIBLE`. Photo verification never changes this field (FR-V06). |

## E. Growth & admin

| Machine | Transitions |
|---|---|
| `grant_status` | ∅ → `ACTIVE` (`admin.grantPromo`; bundle must be `APPROVED`; no overlapping ACTIVE grant; Owner only; idempotent) · `ACTIVE` → `EXPIRED` (when `now ≥ expires_at`, evaluated in every entitlement check; cron only sends reminders) · `ACTIVE` → `REVOKED` (`admin.extendOrRevokePromo`, reason) · extension updates `expires_at` with audit. Expiry never deletes data; it only blocks new over-limit actions. |
| `invite_status` | `ACTIVE` → `EXHAUSTED` (last seat claimed under invite row lock; retry returns existing claim — AT-59) · `ACTIVE` → `EXPIRED` (time) · `ACTIVE` → `REVOKED` (Owner) |
| `moderation_case_status` | `OPEN` → `IN_REVIEW` → `DECIDED` → `CLOSED`; `CHANGES_REQUESTED` loops back to `OPEN` on resubmission; sensitive categories (`OWNERSHIP_RECOVERY`) require `PENDING_SECOND_REVIEW` by a different authorized staff member before `DECIDED`; appeals create a linked `APPEAL` case reviewed by a different staff member where available. |
| `cms_status` | `DRAFT` → `PUBLISHED` (`admin.publishEditorial`, Owner, `rights_verified = true`, preview viewed, reason) → `ARCHIVED`; `ARCHIVED` → `DRAFT` (copy). |

### Effective entitlement resolution (FR-A18, FR-A24)
`paid verified (P1, never while flag OFF) > ACTIVE promotional grant (now within [starts_at, expires_at)) > TRIAL_ACTIVE > FREE baseline`. No stacking. Evaluated in SQL on every gated command; never from a cache (`effective_entitlement_cache` is P1 optional).
