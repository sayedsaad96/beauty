# M7 — Collaborations Experience (Business & Model, Android)

Goal: business users run castings and multi-model sessions; models build a private professional profile, discover opportunities, apply free without a selfie, negotiate, verify only at first confirmation, and track agreements — with honest status copy and isolation between models.

All screens: visual identity from collaborations-and-model §5 (dark grain hero cards, casting cover cards, asymmetric portfolio grid, stepper bars, isolation banner, selfie overlay); canonical status pills; `AsyncStateView`; ARB strings; widget tests per state + golden.

---

### M7-01 — Business collaborations hub and trust gate
- **Depends on:** M6-03, M6-07, M5-01, M5-02 · **Requirements:** FR-CL01, FR-S05, FR-S09, FR-RT04 · **AT:** AT-22, AT-32, AT-53 · **UI reference:** CB-01, CB-01b; AU-21; gap G-06
- **Files:** `lib/features/collab_business/hub/**`, migration `m7_01_business_views_collab.sql` (`create or replace` of `v_business_today` adding pending applications, agreements awaiting the brand's signature, deliverables due, upcoming sessions; and of `v_brand_calendar` adding confirmed collaboration sessions), tests
- **Steps:** extend the two views above (M5-01/M5-02 screens pick them up without UI changes beyond new item types); tab "التعاونات" root: if trust ≠ ACTIVE → trust status screen (read-only checklist from `brand_trust_checks`, "request professional access" button, pending review state, restricted state with appeal link) — never self-clearable; if ACTIVE → sections Castings | Model Directory | Applications | Sessions with counts; managers without collab permissions → `RestrictedView`.
- **Acceptance criteria:** UI never toggles trust locally.
- **Tests:** widget tests for each trust status and permission variant.
- **DoD:** copy: publishing the brand ≠ professional access.

### M7-02 — Model Directory and model profile (business view)
- **Depends on:** M7-01, M6-04, M6-06 · **Requirements:** FR-CL01, FR-CL02, FR-CL05, FR-S07, FR-S08 · **AT:** AT-22, AT-24 · **UI reference:** CB-02, CB-03, CB-03a; NS-30
- **Files:** `lib/features/collab_business/directory/**`, tests
- **Steps:** filters (area, work type, Paid/TFP, open-to-collaborate only); result cards (photo, area, work types, open call headline, "جاهزة للتأكيد/قيد المراجعة" only as allowed); quota reached state with reset time; profile: portfolio (signed URLs), open call, collaboration rating with sample size, report/block; "invite to casting" → choose own published/draft casting or create INVITE_ONLY casting (M7-03).
- **Acceptance criteria:** no phone, DOB, eligibility internals displayed; no "AI match" claims.
- **Tests:** widget tests incl. quota and forbidden.
- **DoD:** pagination cap respected in UI (no infinite scroll beyond server cap).

### M7-03 — Create/edit casting, review states, close/cancel
- **Depends on:** M7-01, M6-05 · **Requirements:** FR-CL03, FR-S06, FR-S10 · **AT:** AT-23 · **UI reference:** CB-05; NS-23; gap G-05
- **Files:** `lib/features/collab_business/castings/**`, tests
- **Steps:** stepper (1) idea/title/description/work type, (2) venue type (studio / salon premises / professional venue only) + venue name/address + area + branch resource (optional) + date/time window, (3) model slots + compensation type + summary + visibility; save draft; publish → result states: published, **pending review** (explains first-casting review), changes requested (shows reviewer note), rejected; casting list with derived "اكتمل العدد"; close and cancel (with cascade warning).
- **Acceptance criteria:** pending-review casting shows to the brand only; monthly quota reached state.
- **Tests:** widget tests per state.
- **DoD:** no private-home option anywhere.

### M7-04 — Applications management and offer/counter composer
- **Depends on:** M7-03, M6-08 · **Requirements:** FR-CL05, FR-CL07, FR-CL12, FR-CL15, FR-CL16 · **AT:** AT-25, AT-08 · **UI reference:** CB-06, CB-06a, CB-06b
- **Files:** `lib/features/collab_business/applications/**`, `lib/features/collab_shared/terms_editor/**`, tests
- **Steps:** applications per casting (submitted/shortlisted/offered/countered/accepted/declined/withdrawn/expired); actions shortlist/decline/offer; terms editor (shared with model counter): model time window within session, compensation (paid/TFP/negotiable, payer, payee, amount, due), TFP deliverables list, responsibilities, rights matrix (4 scopes; paid ads & other commercial default off with explanation; duration/limits), version badge; send offer.
- **Acceptance criteria:** editing terms after the other party signed shows "this creates a new version; both must approve again".
- **Tests:** widget tests; unit tests for terms validation.
- **DoD:** rights matrix uses switches with semantics (not colour-only).

### M7-05 — Session and agreement management (business side)
- **Depends on:** M7-04, M6-10, M6-11, M6-12, M6-13, M6-14 · **Requirements:** FR-CL06…CL14, FR-CL19…CL22, FR-S09 · **AT:** AT-26, AT-27, AT-28, AT-29, AT-39 · **UI reference:** CB-07, CB-07a, CB-08; NS-26…NS-30
- **Files:** `lib/features/collab_business/sessions/**`, `lib/features/collab_shared/agreement/**`, tests
- **Steps:** session detail: shared resource, time window, per-model agreement cards (each isolated), server occupancy counter including disputed participants whose confirmed seats are retained; agreement detail: version timeline + **diff view** between versions, signatures, status; confirm button only in `READY_TO_CONFIRM` with signer permission (else explains signer requirement / phone verification), atomic result handling (`CASTING_FULL`, `SLOT_UNAVAILABLE`, `ELIGIBILITY_PENDING`, `CONFIRMATION_BLOCKED`); amend agreement/session (shows affected parties and that old terms stay until all approve); cancel agreement/session with reason and resource-release explanation; phone consent toggle + reveal counterpart (if granted); payments (mark sent if brand pays / confirm received if brand is payee; dispute); deliverables (submit link / receive / request revision / waive / dispute); disputes list; review window states (opens on…, waiting for the other party until…, frozen by dispute).
- **Acceptance criteria:** brand manager without `COLLAB_FINANCE_ACK` sees no amounts; one model's card never shows another's data; the brand sees only "eligibility pending" — never the model's age, age band (e.g. "18–20") or the reason (gap G-11).
- **Tests:** widget tests per agreement status; golden for session detail.
- **DoD:** honest copy: "إقرار يدوي — لا يمثل تحققًا بنكيًا".

### M7-06 — Repeat collaboration invite
- **Depends on:** M6-16, M7-02 · **Requirements:** FR-RT02 · **AT:** AT-52 · **UI reference:** CB-04
- **Files:** `lib/features/collab_business/rebook/**`, tests
- **Steps:** from a past agreement or model profile: preview of prefilled proposal (editable), banner "new agreement — new approvals and rights, nothing carries over", trust/eligibility status of the model ("سيُطلب التحقق عند التأكيد إن لزم"), send.
- **Acceptance criteria:** no previous signature indicator shown as valid.
- **Tests:** widget tests.
- **DoD:** emits `rebook_collab_started` via command.

### M7-07 — Model onboarding (registration)
- **Depends on:** M6-02, M1-10 · **Requirements:** §4.3 steps 1–3, FR-S01, FR-S02, FR-S03 · **AT:** AT-31 · **UI reference:** AU-08 (corrected: no hijab field), NS-25 (eligibility summary); gap analysis §4 sensitive attribute
- **Files:** `lib/features/model/onboarding/**`, tests, `integration_test/model/register_and_apply_test.dart` (completed in M7-08)
- **Steps:** name, DOB (date picker), 18+ declaration, terms (COLLABORATION_TERMS + PRIVACY), one profile photo (compress → model-media), optional email (not stored unless provided); under-18 → blocking screen; result: badges "Phone Verified", "Photo Verification Pending"; eligibility summary (e.g., "you can apply now; confirming agreements requires…") with honest wording; no selfie.
- **Acceptance criteria:** the whole registration has ≤ 6 inputs.
- **Tests:** widget tests incl. under-18 and pending eligibility.
- **DoD:** no ID document upload.

### M7-08 — Model: opportunities feed, casting detail, apply
- **Depends on:** M7-07, M6-06 · **Requirements:** FR-CL03, FR-CL05, FR-CL09 · **AT:** AT-25, AT-23 (model side visibility) · **UI reference:** MD-01, MD-01a, MD-02, MD-02a, MD-02b
- **Files:** `lib/features/model/castings/**`, tests
- **Steps:** feed from `v_model_castings` (cover cards, compensation chips, area, date window, slots left; derived filled hides apply); filters area/work type/compensation; detail (brief, venue type, time window, compensation summary, brand profile summary with collab rating, report/block); apply sheet (optional note ≤ 300; copy "التقديم مجاني ولا يحجز وقتكِ"); already applied state; restricted states (account restricted, blocked).
- **Acceptance criteria:** applying never prompts verification; no indicator of reports filed against a casting or brand is shown to models (unproven reports are not public — gap G-12); a model never sees the eligibility state set by anyone but the server.
- **Tests:** widget tests; integration test register → apply on local stack.
- **DoD:** "مُروَّج" never shown (P1 flag OFF).

### M7-09 — Model: applications and invitations
- **Depends on:** M7-08, M6-08 · **Requirements:** FR-CL05, FR-CL07, FR-CL08 · **AT:** AT-25 · **UI reference:** MD-04; NS-24
- **Files:** `lib/features/model/applications/**`, tests
- **Steps:** tabs: applications / invitations; statuses incl. withdrawn/expired; withdraw or decline the invitation; show a pending proposal until an authorized signer sends terms. For a sent offer, show terms and version, accept that version via `collaboration.approveTerms`, decline, or counter in the shared terms editor.
- **Acceptance criteria:** stale-version approval shows the "terms changed" state and the new diff.
- **Tests:** widget tests per status.
- **DoD:** badges use canonical application statuses.

### M7-10 — Model: my collaborations and agreement detail
- **Depends on:** M7-09, M6-10…M6-14 · **Requirements:** FR-CL06…CL14, FR-CL19…CL22, FR-R05 · **AT:** AT-26 (model view), AT-27, AT-28, AT-29, AT-39 · **UI reference:** MD-05, CB-08 (model side); NS-25, NS-27…NS-29
- **Files:** `lib/features/model/collaborations/**` (reuses `collab_shared/agreement`), tests
- **Steps:** list of agreements (upcoming/past) and personal schedule (busy slots); agreement detail with isolation banner ("تظهر لكِ هنا بنودكِ وأجركِ ووقتكِ الخاص فقط"); approve/counter; verification prompt when `AWAITING_VERIFICATION` (→ M7-11); eligibility blocked states (`PENDING_REVIEW` with explanation that the legal policy is pending; `ADDITIONAL_EVIDENCE_REQUIRED` with instructions — no upload in V1 unless approved, contact support); phone consent; payments (confirm received / dispute when model is payee; mark sent when model pays); deliverables (submit link if owed by model; receive/revision/waive if owed to model); disputes; amendment approvals; cancel own participation; review window states.
- **Acceptance criteria:** no other model's information visible anywhere in the model app (widget test with multi-model fixture).
- **Tests:** widget tests per status combination (agreement × payment × deliverable × review gate).
- **DoD:** "Photo Verified" never paired with "age/identity verified" wording.

### M7-11 — Verification UX (live selfie flow)
- **Depends on:** M6-09, M7-07 · **Requirements:** FR-V01, FR-V02, FR-V05, FR-V07, FR-S03, §4.3 steps 4–6 · **AT:** AT-36, AT-37 · **UI reference:** AU-25…AU-30 (dark overlay, oval frame)
- **Files:** `lib/features/verification/**` (provider SDK behind `VerificationSdk`; fake only for synthetic dev/staging tests), `pubspec.yaml` and Android SDK integration files required by the approved provider, tests
- **Steps:** instructions + consent (what is checked, retention per provider, not shown to anyone); camera step via provider SDK; processing (polls `verification_checks` status; result comes only from server); failed with guidance + retry + cooldown/attempt limit messaging; success with honest caveat; expiry/re-check prompt; optional early verification from profile.
- **Acceptance criteria:** app never sends a "passed" value; UI state derives from server status only.
- **Tests:** widget tests for each state with fake SDK; unit test that the repository has no method to set result.
- **DoD:** real-person builds exclude `FakeVerificationSdk` (compile-time flavor and environment guard tests). After OD-02 approval integrate the selected SDK and capture staging end-to-end session, server callback, failure and retry evidence before G4; synthetic completion stays GATED until then.

### M7-12 — Model profile, portfolio and Open to Collaborate
- **Depends on:** M7-07, M6-02, M6-04 · **Requirements:** FR-B10, FR-CL04 · **AT:** AT-24, AT-07 (model) · **UI reference:** MD-03, MD-06, MD-07
- **Files:** `lib/features/model/profile/**`, `lib/features/model/portfolio/**`, `lib/features/model/open_call/**`, tests
- **Steps:** profile (name, area, bio, work types, compensation preference, badges with explanation sheets, eligibility summary); portfolio grid (private; upload/hide; "visible only to you and authorized professionals"); collaboration-sourced images require rights note; Open to Collaborate editor (project types, areas, availability note, compensation type, bio, active switch); share profile link (opens restricted for unauthorized viewers).
- **Acceptance criteria:** portfolio never offers a "public" toggle.
- **Tests:** widget tests.
- **DoD:** no hijab/sensitive attribute fields (OD-20).
