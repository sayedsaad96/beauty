# M6 — Beauty Collaborations (backend)

Goal: models, brand trust, Model Directory, castings with first-casting review, applications/invitations, multi-model sessions with independent versioned agreements (rights, compensation, deliverables, payment), verification gate, atomic confirmation sharing resources with bookings, disputes, blind reviews, rebook collaboration — with strict isolation between models.

Every command task: route in `supabase/functions/collab-command/` (created in the first task that needs it) or the function named in the task; contracts + fixtures; pgTAP + Deno with idempotent replay. Rules are in `state-machines.md` §C–D.

---

### M6-01 — Model tables, eligibility policy and computation
- **Depends on:** M1-02, M2-04, M1-01 · **Requirements:** §4.3, FR-B10, FR-S01…S04, FR-V04, FR-V06, PD-10, PD-11 · **AT:** AT-31, AT-22 (schema), AT-49 · **UI reference:** —
- **Files:** migration `m6_01_model_tables.sql`; pgTAP `collab/m6_01_model_tables.test.sql`
- **Steps:**
  1. Tables `model_profiles`, `private.model_birthdates`, `model_portfolio_items`, `model_open_calls`, `verification_checks`, `private.webhook_inbox` (data dictionary §7).
  2. `command.recompute_model_eligibility(user_id)` per state-machines §D using the latest APPROVED `eligibility_policies` (seeded in M1-01 as UNRESOLVED for 18–20).
  3. RLS: model reads/writes nothing directly except via commands; reads own rows; **no grants to anon**; clients have no policy granting access.
  4. Extend `v_my_capabilities` with `is_model`, eligibility state, verification status (no DOB).
- **Acceptance criteria:** client JWT selecting `model_profiles` returns 0 rows; DOB never selectable by any API role.
- **Tests:** RLS deny for anon/client/untrusted brand; eligibility truth table: age 25 → ELIGIBLE, 19 → PENDING_REVIEW, 17 → INELIGIBLE.
- **DoD:** no hijab or other sensitive attribute columns (OD-20).

### M6-02 — Model registration, profile, open call, model portfolio
- **Depends on:** M6-01, M2-08 · **Requirements:** §4.3 steps 1–3, FR-CL04, FR-B10 · **AT:** AT-24, AT-07 (model part) · **UI reference:** —
- **Files:** migration `m6_02_model_commands.sql`; `account-command` handlers `model.register`, `model.updateProfile`; `collab-command` handler `model.setOpenCall`; `media-command` handler `model.portfolioUpsert`; contracts; tests
- **Steps:** `register`: flag `model_registration_enabled`; display name, DOB (stored privately), adult declaration consent (≥ 18 by declared DOB, else `INELIGIBLE` and registration rejected with `VALIDATION_ERROR` `UNDER_MINIMUM_AGE`), terms consent, one profile photo media (model-media bucket); creates `user_roles(MODEL)`, runs eligibility; `setOpenCall`: one row per model, activate/deactivate; model portfolio items go to `model-media` (never public).
- **Acceptance criteria:** registration does not require selfie or ID; profile photo is never copied to a public bucket.
- **Tests:** pgTAP + Deno.
- **DoD:** badges derivable: `phone_verified` (auth), photo verification status (from checks).

### M6-03 — Brand professional trust gate
- **Depends on:** M2-05, M6-01, M1-14, M1-15 · **Requirements:** §4.2 step 6, FR-CL01, FR-S05, FR-S09, ADR-06 · **AT:** AT-32, AT-22 · **UI reference:** —
- **Files:** migration `m6_03_brand_trust.sql` (`command.brand_request_professional_access`, `command._run_brand_trust_checks`, `command.admin_review_brand_trust`); handlers in `brand-command` and `ops-command`; contracts; tests
- **Steps:** owner requests; automatic checks (phone verified, profile complete, ≥1 published service, location set, ≥ N published portfolio items (config `trust_min_portfolio_items`, default 3), no active restrictions, account age ≥ config days (default 0, tunable)); all PASS and no risk flag → `ACTIVE` (with "new brand" lower quotas); otherwise `PENDING_REVIEW` + `moderation_cases(BRAND_TRUST_REVIEW)`; admin approve/restrict/revoke with reason; notification outbox.
- **Acceptance criteria:** a brand with only OTP + published profile but 0 portfolio items is not ACTIVE; publishing a brand never changes trust.
- **Tests:** pgTAP for each check and admin decision; Deno.
- **DoD:** trust changes audited.

### M6-04 — Model Directory access and search
- **Depends on:** M6-03, M6-02, M2-10 · **Requirements:** FR-CL01, FR-CL02, FR-S07, FR-S08 · **AT:** AT-22, AT-24 · **UI reference:** —
- **Files:** migration `m6_04_directory.sql` (`command.directory_search`, `command.directory_profile`), `collab-command` handlers `directory.search`, `directory.profile`; extend the M2-10 link handlers and contracts for model-owned `/m/{token}` links; tests
- **Steps:** requires brand trust ACTIVE + `COLLAB_DIRECTORY_VIEW`; filters area, work type, compensation type, has open call; page size ≤ 20, max offset 200; per-brand daily quota (views + searches) → `RATE_LIMITED` with reset time; profile returns public-to-professionals fields, open call, model portfolio thumbnails as signed URLs (TTL short), published collaboration rating with sample size; never phone/DOB/eligibility details beyond "eligible to confirm: yes/pending"; audit each profile view (`directory.profile_viewed`, no PII).
- **Acceptance criteria:** client/guest/untrusted brand receive `NOT_TRUSTED`/`FORBIDDEN_SCOPE`; quota enforced.
- **Tests:** Deno for gating and quota; pgTAP for projection columns.
- **DoD:** a model may issue or rotate their own profile token. Opening it rechecks directory access, blocks and quota before disclosing profile data; unauthenticated and unauthorized resolutions omit the target ID.

### M6-05 — Castings, sessions and first-casting review
- **Depends on:** M6-03, M1-15, M2-09, M2-03, M2-10 · **Requirements:** FR-CL03, FR-CL06, FR-S06, FR-S10, FR-A10, PD-25 · **AT:** AT-23 · **UI reference:** —
- **Files:** migration `m6_05_castings.sql` (tables `castings`, `casting_applications`, `collaboration_sessions`, `session_resource_requirements`; commands `casting_publish`, `casting_submit_for_review`, `casting_close`, `casting_cancel`, `admin_review_casting`; view `v_model_castings`, `v_brand_castings` with derived `casting_review_state` and `is_filled`); casting handlers, restricted `/c/{token}` link issuance/resolution, contracts and tests
- **Steps:** create/edit draft (COLLAB_CASTING_WRITE, trust ACTIVE, venue_type ∈ professional types only, area, time window, model_slots, compensation type/summary, visibility); `publish`: monthly entitlement `castings_published_per_month`; under a brand-level lock check whether the brand has a previously approved first casting; if not, or if brand flagged high-risk, enforce locked `first_casting_review_required` → create review case and keep DRAFT (`PENDING`); else `PUBLISHED` + session `SCHEDULED` + optional session resource requirements (branch resources); `admin.reviewCasting` approve → PUBLISHED, request changes, reject (reason); close/cancel per §C.1 (cancel cascades); `v_model_castings` requires a PUBLISHED casting, approval of the current revision whenever review is required, an ACTIVE model profile and no mutual block. For INVITE_ONLY also require this model's invitation; an invitation never bypasses pending review. Return zero occupied seats until M6-07 adds agreements.
- **Acceptance criteria:** first casting invisible to models until approved (AT-23); later non-high-risk casting is publishable without first-casting review; high-risk casting still requires review; concurrent publish attempts before the first approval all remain pending review, including retries; private home venue impossible to select.
- **Tests:** pgTAP for review path, visibility, entitlement; Deno.
- **DoD:** casting `FILLED` remains derived. The owning brand can issue a casting link; resolving it checks current visibility, review, blocks and invitation scope using the same rules as the feed. Test an invited model before and after review and an uninvited viewer.

### M6-06 — Applications and invitations
- **Depends on:** M6-05, M6-04, M6-07 · **Requirements:** FR-CL05, FR-CL09 · **AT:** AT-25 · **UI reference:** —
- **Files:** migration `m6_06_applications.sql` (`casting_apply`, `casting_invite_model`, `casting_respond_to_application`); handlers; contracts; tests
- **Steps:** apply: model ACTIVE, casting visible, not blocked, unique per casting, rate limit `applications_per_model_per_day`, note ≤ 300; invite: directory access + `COLLAB_CASTING_WRITE`, rate limit invites/day, creates application `origin=INVITED`; an optional proposal creates an unsigned agreement/version DRAFT with no signatures until an authorized signer sends it; an invitation can be declined or withdrawn but its unsent draft cannot be accepted or countered and binds neither party; respond: shortlist/decline (brand), withdraw/decline invitation (model), expiry when casting closes; **no reservation** at any step.
- **Acceptance criteria:** duplicate apply returns the existing application (idempotent) not a second row; blocked pair cannot interact.
- **Tests:** pgTAP transitions per §C.2; Deno.
- **DoD:** spam controls configurable.

### M6-07 — Agreements, versions, signatures, rights, busy slots (schema + isolation)
- **Depends on:** M6-05 · **Requirements:** FR-CL06, FR-CL07, FR-CL15…CL17, FR-S07 · **AT:** AT-26 (isolation), AT-49, AT-08 (schema) · **UI reference:** —
- **Files:** migration `m6_07_agreements_schema.sql` (tables `collaboration_agreements`, `agreement_versions` immutable, `agreement_signatures`, `agreement_rights`, `phone_share_consents`, `model_busy_slots` with EXCLUDE, `agreement_payment_events`, `agreement_payment_summaries`, `collaboration_deliverables`, `agreement_fulfillments`, `fulfillment_events`, `agreement_disputes`; views `v_model_agreements` (own only), `v_brand_session_agreements` (brand side), `v_session_shared` (fields safe to show to every model in the session: time window, venue, brand, own slot only)); pgTAP `collab/m6_07_isolation.test.sql`
- **Steps:** add the shared occupancy calculation (a confirmed version with unreleased participation, including a subsequent dispute) to `v_model_castings`/`v_brand_castings` and the later confirm/cancel commands. Define tables + RLS so a model can read only rows of her agreement; brand members need relevant permissions (finance fields need `COLLAB_FINANCE_ACK`, contact needs `COLLAB_CONTACT_VIEW`); version immutability trigger.
- **Acceptance criteria:** in a 3-model session, model A cannot read B's fee, rights, contact, notes, deliverables (AT-26 isolation).
- **Tests:** pgTAP with 3 models + 2 brand members (with/without finance permission).
- **DoD:** no write grants.

### M6-08 — Offers, counters and approvals on the same version
- **Depends on:** M6-07, M6-06 · **Requirements:** FR-CL05, FR-CL07, FR-CL08, FR-CL12, FR-CL15, FR-CL16 · **AT:** AT-25, AT-08 (defaults) · **UI reference:** —
- **Files:** migration `m6_08_offers_approvals.sql` (`collaboration_offer_or_counter`, `collaboration_approve_terms`); handlers; contracts (terms schema: model window within session, venue, compensation type, payer, payee, amount/currency/due, TFP deliverables list, responsibilities, rights per scope with limits); tests
- **Steps:** offer creates or reuses the invite’s existing agreement draft and version; an authorized signer with `SIGN_COLLABORATION` and verified phone signs and sends it (DRAFT → AWAITING_APPROVALS); otherwise it remains an unsigned DRAFT and is not sent; counter creates new version, clears signatures; approve signs the current version; both signed → `AWAITING_VERIFICATION` or `READY_TO_CONFIRM` per eligibility/verification; rights default `PAID_ADVERTISING`/`OTHER_COMMERCIAL` = false; TFP requires non-empty deliverables; `TERMS_VERSION_CHANGED` when approving a stale version.
- **Acceptance criteria:** approving version 1 after version 2 exists fails; sending an invited draft reuses its agreement, creates no duplicate, and unsigned drafts remain DRAFT, cannot be accepted or countered, and bind neither party; one model's counter does not alter other agreements (AT-25).
- **Tests:** pgTAP; Deno.
- **DoD:** deliverables rows created from the confirmed version later (M6-10).

### M6-09 — Verification adapter (Liveness + Face Match)
- **Depends on:** M6-01, M1-04 · **Requirements:** FR-V01…V07, FR-S03, §4.3 steps 4–6, NFR-15 · **AT:** AT-36, AT-37 · **UI reference:** —
- **Files:** `supabase/functions/verification-command/**`, `supabase/functions/verification-webhook/**`, `supabase/functions/_shared/adapters/verification/**` (interface, fake and approved provider implementation), migration `m6_09_verification.sql` (`verification_start`, `verification_record_result`), `docs/implementation/runbooks/verification-provider.md`, tests
- **Steps:** `start`: model only; attempts/day limit; creates `verification_checks(PENDING)` with provider session id; returns provider session payload for the SDK. `webhook`: verifies provider signature, dedupes via `webhook_inbox.external_event_id`, binds to the pending check and reference photo version, records `PASSED/FAILED` with assurance level and `expires_at`; recomputes agreement readiness. `FakeProvider` only for synthetic non-production data (hard guard + test); any environment handling real people must reject it and return `CONFIRMATION_BLOCKED` without an approved integrated provider. After OD-02 approval implement the chosen provider session and signed webhook integration, configure secrets, test failure/replay and record staging evidence before G4. No images stored; only `evidence_ref`.
- **Acceptance criteria:** forged/unsigned callback rejected; replayed callback has no second effect; a client-side "passed" flag has no API (AT-36).
- **Tests:** Deno for signature, replay, env guard; pgTAP for state.
- **DoD:** runbook lists PDPL data-flow questions for OD-02 and the post-approval integration and evidence steps; local fake completion remains GATED until those steps pass.

### M6-10 — Atomic agreement confirmation
- **Depends on:** M6-08, M6-09, M3-04 · **Requirements:** §4.4, FR-CL09, FR-S04, FR-S09, FR-V01, NFR-01, NFR-02 · **AT:** AT-26, AT-31, AT-32, AT-10 (session vs booking) · **UI reference:** —
- **Files:** migration `m6_10_confirm_agreement.sql` (`collaboration_confirm_agreement`); handler; contracts; tests; `supabase/tests/concurrency/session_vs_booking.test.ts`, `casting_slots.test.ts`, `model_double_confirm.test.ts`
- **Steps:** lock casting row then session row; checks in order with typed errors: brand trust (`NOT_TRUSTED`), signer permission + verified phone (`FORBIDDEN_SCOPE`), both signatures on active version (`TERMS_VERSION_CHANGED`), model eligibility ELIGIBLE (`ELIGIBILITY_PENDING`), verification PASSED and unexpired (`CONFIRMATION_BLOCKED`), slots including agreements disputed after confirmation (`CASTING_FULL`), model busy slot insert (`SLOT_UNAVAILABLE`), shared session resources reserved via `_reserve_resources(CONFIRMED_SESSION)` only if this is the first active confirmed agreement; then `CONFIRMED`, `confirmed_version_id`, create deliverables, fulfillment `OPEN`, payment summary (`NOT_APPLICABLE` for TFP without cash else `AWAITING_PAYMENT`); audit + outbox.
- **Acceptance criteria:** any failed gate leaves no reservation/busy slot; concurrent confirm of last slot by two agreements → exactly one wins; a disputed previously confirmed agreement still occupies its slot and retains shared resources; client booking and session competing for the same studio → exactly one wins (AT-10).
- **Tests:** pgTAP per gate; race tests ≥ 200 iterations.
- **DoD:** returns `next_action` for UI (e.g., `START_VERIFICATION`).

### M6-11 — Cancel/amend agreement and session; complete session
- **Depends on:** M6-10 · **Requirements:** FR-CL08, FR-CL10, FR-CL20 · **AT:** AT-26 · **UI reference:** —
- **Files:** migration `m6_11_amend_cancel_session.sql` (`collaboration_cancel_agreement`, `collaboration_amend_agreement`, `collaboration_cancel_session`, `collaboration_amend_session`, `collaboration_complete_session`); handlers; contracts; tests
- **Steps:** per state-machines §C.3/§C.4: cancel releases busy slot; releases shared reservation only on last active confirmed agreement; DISPUTED does not release; amend creates new version requiring re-signature by affected parties while the confirmed version stays in force; on full approval, under ordered locks validate replacements excluding only the old reservations/busy slots being replaced, then swap atomically; failure keeps old; session amendment lists affected agreements and needs all of them; complete session after `ends_at` sets `SESSION_COMPLETED` and moves fulfillments to `DELIVERY_PENDING` where deliverables are owed.
- **Acceptance criteria:** AT-26 full scenario (3 models; cancel one; dispute one; amend shared time with one approval missing → old stays); overlapping self-replacement succeeds when otherwise free, while a conflict with another booking leaves old allocations intact.
- **Tests:** pgTAP scenario tests.
- **DoD:** reasons required for cancellations.

### M6-12 — Phone-share consent and contact reveal
- **Depends on:** M6-10 · **Requirements:** FR-CL11, FR-N04, FR-S07, PD-08 · **AT:** AT-27 · **UI reference:** —
- **Files:** migration `m6_12_phone_share.sql` (`collab_grant_phone_share`, `collab_revoke_phone_share`, `collab_reveal_contact`); handlers; contracts; tests
- **Steps:** only after CONFIRMED; each party grants/revokes their own consent; `revealContact` returns the **counterparty's** phone only if the counterparty granted (brand side requires `COLLAB_CONTACT_VIEW`); audit each reveal; returns `wa.me` link data.
- **Acceptance criteria:** model granting does not reveal the brand's number to her unless the brand granted (one-directional).
- **Tests:** pgTAP matrix; Deno.
- **DoD:** phones never included in any other collab view.

### M6-13 — Payments, deliverables, fulfillment and disputes
- **Depends on:** M6-11 · **Requirements:** FR-CL12…CL14, FR-CL19, FR-CL20, FR-CL22 · **AT:** AT-28, AT-29 · **UI reference:** —
- **Files:** migration `m6_13_payment_deliverable_dispute.sql` (`collaboration_payment_event`, `collaboration_submit_deliverable`, `collaboration_acknowledge_deliverable`, `collaboration_open_dispute`, `command._recompute_fulfillment`, `admin_resolve_dispute`); handlers (`collab-command`, `ops-command`); contracts; tests
- **Steps:** state-machines §C.5 exactly: payer-only `MARKED_SENT`, payee-only `RECEIVED_CONFIRMED`/`DISPUTED`; deliverable links must be `https://`; receiving party `RECEIVED`/`REVISION_REQUESTED`/`WAIVED`; disputes with reason, `affects_reviews`, `affects_capacity` flags; fulfillment derived by `_recompute_fulfillment` after session completion, including direct OPEN → FULFILLED for cash-only/no-deliverable agreements when payment is received; admin resolution codes (`UPHELD_BRAND`, `UPHELD_MODEL`, `MUTUAL`, `WITHDRAWN`, `INSUFFICIENT_EVIDENCE`) closing with `CLOSED_BY_RESOLUTION` where applicable.
- **Acceptance criteria:** payer cannot mark received; fulfillment never FULFILLED by one click; cash-only agreement remains OPEN before session completion; payment-first (payee receipt then session completion) and session-first (completion then payee receipt) both reach FULFILLED only after both events.
- **Tests:** pgTAP per transition and actor. For a cash-only agreement, run both orders (payment received before session completion and after); assert `FULFILLED` only once both conditions hold, and an open affecting dispute still freezes review.
- **DoD:** all money wording keys say "إقرار يدوي".

### M6-14 — Collaboration reviews with blind reveal
- **Depends on:** M6-13, M3-11 · **Requirements:** FR-CL21, FR-R01, FR-R05, FR-R06 · **AT:** AT-39 · **UI reference:** —
- **Files:** migration `m6_14_collab_reviews.sql` (`collaboration_reviews`, `review_submit_collaboration`, `command._recompute_collab_review_gate`, sweep function for the job); `review-command` handler; contracts; tests
- **Steps:** gate per state-machines §C.6; submissions `SUBMITTED_HIDDEN`; publish when both submitted or blind window passes; dispute with `affects_reviews` → `FROZEN_BY_DISPUTE`; escalation flag after configured days (creates moderation case); cancelled agreements never eligible; averages separate from service reviews with sample size.
- **Acceptance criteria:** model whose agreement was cancelled cannot review even though the session completed (AT-39).
- **Tests:** pgTAP with explicit timestamps; job sweep test.
- **DoD:** window values from `app_config`.

### M6-15 — Rights changes and collaboration media publishing
- **Depends on:** M6-13, M2-08 · **Requirements:** FR-B12, FR-B13, FR-CL15…CL18, FR-A03 · **AT:** AT-08, AT-30 · **UI reference:** —
- **Files:** migration `m6_15_rights.sql` (`rights_change_or_report`, `command._rights_allow_publish(agreement_version_ids, scope)`); `supabase/functions/rights-command/**`; update `portfolio.publish` to accept `source=COLLABORATION` with `agreement_version_ids` covering **every** pictured model + photographer declaration; tests
- **Steps:** publishing collab media to brand portfolio requires `PORTFOLIO` allowed on each listed confirmed version and `photographer_rights_declared`; paid ads/commercial never inferred; a rights withdrawal or upheld rights report unpublishes affected items (delete public copy) while keeping evidence; report path creates `moderation_cases(RIGHTS)`.
- **Acceptance criteria:** image with two models where only one granted PORTFOLIO cannot be published (AT-08).
- **Tests:** pgTAP + Deno.
- **DoD:** rights history versioned (no overwrite).

### M6-16 — Rebook collaboration
- **Depends on:** M6-08 · **Requirements:** FR-RT02, FR-RT06 · **AT:** AT-52 · **UI reference:** —
- **Files:** migration `m6_16_rebook_collab.sql` (`retention_rebook_collaboration`); `retention-command` handler; contracts; tests
- **Steps:** authorized brand member (COLLAB_CASTING_WRITE) or model with a prior `CONFIRMED`/completed agreement between the same parties; creates an INVITE_ONLY casting (subject to trust & review rules), new session, application(s) INVITED with a **draft** proposal prefilled from prior terms (non-binding suggestions), no signatures, rights reset to defaults; writes `rebook_source_links`; facts `rebook_collab_started` (and `_confirmed` on confirmation).
- **Acceptance criteria:** no signature or rights row is copied (AT-52).
- **Tests:** pgTAP.
- **DoD:** blocked pairs cannot rebook.
