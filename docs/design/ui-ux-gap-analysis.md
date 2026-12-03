# UI/UX Gap Analysis — Figma Make Prototype vs PRD v1.4 / Design v1.6

**Figma source:** [Beauty Services Marketplace Prototype (Figma Make)](https://www.figma.com/make/LCuICBLcUCldC0jjy8Ei1T/Beauty-Services-Marketplace-Prototype) — accessed through the Figma MCP on 20 Nov 2026. It is a Figma **Make** file (a React/TypeScript/Tailwind prototype, not a frame-based design file), so the review was done on its full source code, which was downloaded to `docs/design/figma-make-source/` as a read-only reference. Make files do not expose node-level screenshots through the MCP; visual review was done from the source (layout classes, tokens, copy, assets).

**Detailed evidence (file:line for every finding):**

| Area | File | Screens inventoried |
|---|---|---|
| Client / Guest + onboarding / auth / shared | `figma-screens/client-and-auth.md` | 62 (CL-01…CL-30, AU-01…AU-32) |
| Makeup Artist + Beauty Center + plans | `figma-screens/business-and-plans.md` | BZ-00…BZ-17, SB-01…SB-09 |
| Collaborations (business) + Model | `figma-screens/collaborations-and-model.md` | CB-01…CB-08, MD-01…MD-09 |
| Platform Owner Admin Panel | `figma-screens/admin-console.md` | 27 (AD-01…AD-27) + 16 missing (AD-NEW-01…16) |
| Design tokens & components | `figma-screens/design-system-extraction.md` | tokens, 30+ components |

## 1. Precedence rule applied

- **Functionality, permissions, business rules, statuses:** PRD v1.4 and Design v1.6 win. The prototype targets PRD v1.3 / Design v1.5 and is treated as non-authoritative for behaviour.
- **Visual identity, layout patterns, motion, tone of copy:** Figma wins, except where it fails accessibility (then the nearest accessible variant of the same identity is used; see `design-system.md`).
- **Prototype tooling never ships:** device frame, guided-flow strips, role launcher, design-system sheet, screen index, "simulate decision" buttons, workspace header, Commerce roadmap workspace.

## 2. Critical gaps (must be fixed by design, not copied)

| # | Gap | Evidence | Binding treatment | Task(s) |
|---|---|---|---|---|
| G-01 | Android role switcher grants any role with no server check; all roles pre-authorized | client-and-auth X-1 | Switcher lists only server capabilities from `v_my_capabilities`; "Add a professional role" starts onboarding | M1-11 |
| G-02 | Unknown IDs silently fall back to another record (could show another person's booking) | client-and-auth X-7 | Never fall back; show not-found / not-allowed / sign-in | M1-09 (state views), every screen task |
| G-03 | Admin: role chosen in the browser before login and switchable in header; any 6 digits pass MFA; credentials pre-filled; audit actor and request id generated in browser; admin reachable with auth bypass | admin-console X-2, X-3, A-1, X-6 | Real Supabase TOTP (aal2), server-derived roles, server-generated audit; separate deployable | M1-13, M1-14, M9-01 |
| G-04 | Six admin roles shown; P0 has two | admin-console X-1 | Only `OWNER_SUPERADMIN`, `TRUST_SAFETY` | M1-14, M9-15 |
| G-05 | First-Casting human review missing; publishing goes straight to visible | collaborations-and-model §4 #1 | Pending-review state for brand; admin queue | M6-05, M7-03, M9-05 |
| G-06 | Trust gate for Model Directory can be self-cleared in the UI | collaborations-and-model §4 #19 | Trust status read-only from server; request access triggers checks | M6-03, M7-01 |
| G-07 | Phone reveal shown before confirmation, brand pre-consented, mutual requirement | collaborations-and-model §4 #10 | Per-party, post-agreement, revocable, one-directional consent | M6-12, M7-05, M7-10 |
| G-08 | "Open in Android as user" from admin (impersonation) | admin-console O-4 | Removed; public-data preview only | M9-03 |
| G-09 | App sets `booking_origin` itself and uses deprecated `RETURNING_CLIENT` | client-and-auth X-2 | Server-derived origin; separate `customer_relationship` chip for business only | M3-05, M5-01 |
| G-11 | Model eligibility badge shows the "18–20" age band to brands; model can set her own eligibility | collaborations-and-model top finding 5 | Brands see only "eligibility pending"; eligibility is server-computed only | M6-01, M7-05, M7-10 |
| G-12 | Every model sees "safety report registered" on a reported casting | collaborations-and-model (S2) | No public indicator of unproven reports | M7-08, M8-04 |
| G-13 | Counter-offer and selfie success confirm agreements client-side, skipping gates | collaborations-and-model top findings 1–2 | Confirmation only via atomic `confirmAgreement` after server-verified result | M6-08, M6-10, M7-11 |
| G-10 | Simulated receipts / paid subscription states / 14-day trial / "card" flows presented as working | business-and-plans SB-02…SB-06 | Hidden while `PAID_SUBSCRIPTIONS` OFF; plan screen shows limits and grant expiry only | M2-19 |

## 3. Canonical status alignment (all badges)

| Prototype | Canonical replacement |
|---|---|
| `DepositStatus` 5 values | add `INSTRUCTIONS_SHOWN`, `FAILED_OR_DISPUTED`, `REFUNDED` |
| `AgreementStatus` 6 values | add `READY_TO_CONFIRM` |
| `DeliverableStatus` 4 values | add `DISPUTED`, `WAIVED` |
| `PaymentTrackStatus` (`TFP_EXCHANGE`, `PENDING`, `CONFIRMED_RECEIVED`) | `NOT_APPLICABLE`, `AWAITING_PAYMENT`, `MARKED_SENT`, `RECEIVED_CONFIRMED`, `DISPUTED`, `REFUND_PENDING`, `REFUNDED` |
| `CastingStatus` `OPEN`, `FILLED` stored | `DRAFT`, `PUBLISHED`, `CLOSED`, `CANCELLED`; "اكتمل العدد" derived |
| `ApplicationStatus` 6 values | add `WITHDRAWN`, `EXPIRED` |
| `FulfillmentStatus` 4 values | add `CLOSED_BY_RESOLUTION` |
| `ModelContractEligibilityState` (`ELIGIBLE_FOR_AGREEMENT`, `MANUAL_REVIEW`, `NOT_ELIGIBLE`) | `PENDING_REVIEW`, `ADDITIONAL_EVIDENCE_REQUIRED`, `ELIGIBLE`, `INELIGIBLE` |
| `BookingOriginSource` incl. `RETURNING_CLIENT` | `MARKETPLACE_DISCOVERY`, `BRAND_SHARE_LINK`, `MANUAL_EXTERNAL`, `UNKNOWN` |
| `SubscriptionState` paid states | hidden while billing is OFF |
| CMS `IN_REVIEW`, `SCHEDULED` | P1; V1 = `DRAFT`, `PUBLISHED`, `ARCHIVED` |

Every status pill is rendered from the canonical enum with an Arabic label table in ARB and an `unknown` fallback (ADR-20).

## 4. P1 / out-of-scope items visible in the prototype

Shown as live in the prototype but P1 (must be hidden or flag-gated OFF in V1): "مُروَّج" / Featured placement, Promoted casting, Collections rail (client), short video, weekly digest and follow alerts, marketing toggles beyond opt-in, commission wording ("٠٪ عمولة"), fee ledger tab, campaign builder (7 steps), segmentation, scheduled messages, cohorts/MRR cards, bulk grants, percentage rollout of flags, extra admin roles. Commerce: none found in the Android or admin screens (FR-SC01 ✔); the roadmap workspace must not ship.

Sensitive attribute: the Model onboarding collects a hijab-styling preference. Not in PRD §4.3; potential sensitive data under PDPL → **not collected in V1** (OD-20).

## 5. Missing screens and states (consolidated)

Every item below becomes part of an implementation task. IDs `NS-xx` are referenced from `screen-map.md`.

| ID | Missing screen / state | Role | FR | Task |
|---|---|---|---|---|
| NS-01 | Existing-user sign-in, OTP error states (invalid, expired, lockout, resend timer), terms/privacy acceptance | All | §4.1, NFR-07 | M1-10 |
| NS-02 | Membership-based role switcher + add professional role | All | §3.2 | M1-11 |
| NS-03 | Brand onboarding wizard (type, slug, logo/cover, WhatsApp, branch/location, first service, policy, publish checklist) | MUA, Center | §4.2, FR-B01…B08 | M2-12 |
| NS-04 | Brand settings, policies versions, pause/publish, share link + QR | MUA, Center | FR-B01, FR-B08, FR-N05 | M2-13 |
| NS-05 | Branch create/edit, hours, exceptions, coverage zones; MUA operating location | MUA, Center | FR-B02, B03, B06 | M2-14 |
| NS-06 | Resources management + branch-service resource rules | MUA, Center | FR-B05, §7.4 | M2-15, M2-16 |
| NS-07 | Team member detail, collab sub-permissions, invitation statuses, quota reached | Center/MUA owner | FR-B04 | M2-17 |
| NS-08 | Portfolio item edit, rights declaration, processing/failure, over-limit | MUA, Center | FR-B11…B14 | M2-18 |
| NS-09 | Plan & grant status (limits vs usage, expiry, no charge) | MUA, Center | FR-A16…A18 | M2-19 |
| NS-10 | Post-OTP re-check results (price changed, slot taken + alternatives, draft expired) | Client | §4.1, FR-BO11 | M4-05 |
| NS-11 | Composite itinerary with explicit sequential fallback consent | Client, Business | FR-B07 | M4-05, M5-03 |
| NS-12 | Deposit lifecycle (instructions, marked sent, awaiting, failed/disputed, refund pending/refunded, hold expired) | Client, Business | FR-BO04 | M4-06, M5-04 |
| NS-13 | Booking dispute, completion acknowledgement, status explainers (rejected/expired/no-show/cancelled by business) | Client | FR-BO08, FR-R03 | M4-06 |
| NS-14 | Home-visit safety panel (trusted-contact share, withdraw guidance, report) | Client, MUA | FR-S11 | M8-06 |
| NS-15 | Deep-link landing, unpublished/paused brand, restricted link with sign-in variant | All | FR-D07, FR-N06 | M4-11 |
| NS-16 | Saved item unavailable; reviews empty / insufficient sample | Client | FR-RT03, FR-R06 | M4-08, M4-04 |
| NS-17 | Business bookings list + action sheets (reject w/ reason, verify deposit, refund, no-show, dispute, atomic reschedule failure) | Business | FR-BO04…BO08 | M5-04 |
| NS-18 | Manual composite booking builder + conflict/alternatives | Business | FR-C06, FR-BO07 | M5-03 |
| NS-19 | CRM add/edit, consent & purpose notice, erasure request | Business | FR-C01, C02, S12 | M5-05 |
| NS-20 | Reviews management (reply/report, no delete) | Business | FR-R04 | M5-06 |
| NS-21 | Business insights (origin split, no GMV-as-revenue) | Business | FR-C07 | M5-07 |
| NS-22 | Brand activity log | Business owner | FR-B04 | M5-08 |
| NS-23 | Casting draft / pending review / changes requested / close / cancel / derived filled | Business | FR-CL03, FR-S10 | M7-03 |
| NS-24 | Withdraw / decline / expired applications; accept/decline invitation | Model | FR-CL05 | M7-09 |
| NS-25 | Eligibility blocked, additional evidence, confirmation blocked; verification cooldown and expiry | Model | FR-S04, FR-V07 | M7-10, M7-11 |
| NS-26 | READY_TO_CONFIRM + atomic confirm result (conflict, slots full) | Business | §4.4 | M7-05 |
| NS-27 | Amendment diff view + re-approval for affected parties; session amendment approvals | Business, Model | FR-CL07, CL08, CL10 | M7-05, M7-10 |
| NS-28 | Disputes (agreement, deliverable, payment) open/track; deliverable waive | Business, Model | FR-CL13, CL19, §9.7 | M7-05, M7-10 |
| NS-29 | Collaboration review blind-wait / window / frozen | Business, Model | FR-R05 | M7-05, M7-10 |
| NS-30 | Directory quota reached; signer-phone-not-verified; manager without collab permission | Business | FR-CL01, FR-S09 | M7-02, M7-05 |
| NS-31 | Block action + blocked list; my reports; appeals with outcome | All | FR-S08 | M8-05 |
| NS-32 | Notification permission denied; inbox empty / categories | All | FR-N01 | M8-02 |
| NS-33 | Profile edit, phone change (re-auth), delete account, data export request, legal documents viewer | All | §4.1, NFR-15 | M8-08 |
| NS-34 | Brand ownership recovery request with two-person review status | Brand owner | FR-A06 | M8-09 |
| NS-35 | Admin: MFA enrollment/recovery, allowlist state | Admin | FR-A10, A19 | M1-13 |
| NS-36 | Admin: ownership recovery two-person case, appeals inbox, emergency response, restricted export | Admin | FR-A06, A02, A25 | M9-04, M9-13 |
| NS-37 | Admin: plans & benefit bundle versions editor | Admin | FR-A08, A16 | M9-10 |
| NS-38 | Admin: health & cost monitoring; weekly/monthly safety dashboard; prod vs test data scope | Admin | FR-A05, A09, A11 | M9-02, M9-12 |
| NS-39 | Admin: founder batch detail; CMS categories & home sections manager; reference data (areas) | Admin | FR-A13, A15 | M9-07, M9-08 |
| NS-40 | Admin: page-level loading/empty/error/permission-denied templates; sensitive reveal flow | Admin | Design §39.5, §14.3 | M9-01, M9-03 |
| NS-41 | Loading / error / offline / permission-denied on every data screen | All | NFR-08, NFR-13 | every screen task (M1-09 provides the views) |

## 6. UX improvements adopted (beyond fixing gaps)

1. **One state scaffold** (`AsyncStateView`) for loading skeleton → content → empty → error-with-retry → offline → permission-denied, used by every screen.
2. **Booking wizard grows to the steps it really needs**: (1) branch + services/persons, (2) location + itinerary preview (shows parallel vs sequential plan), (3) time slot, (4) review + policy + deposit instructions; Guest OTP gate is inserted before submit and returns to step 4 with a re-check banner. The 3-bar stepper visual is kept and extended.
3. **Honest copy everywhere**: "you marked it as sent", "manual acknowledgement, not bank verification", "Photo verified ≠ age or identity verified", "opening WhatsApp doesn't mean a message was sent" — reuse the prototype's good honest-copy blocks (listed in each area file §5).
4. **Consumer Arabic**: remove internal jargon from UI copy ("Snapshot", "التحقق الذري", "CMS").
5. **Touch targets ≥ 48dp** while keeping the visual size of chips/icons (hit-area padding).
6. **Reduced motion**: honour `MediaQuery.disableAnimations`; Ken-Burns/foil/sparkle off on low-end devices or when disabled.
7. **Low-bandwidth**: thumbnails first, dominant-colour placeholders, no autoplay video, image sizes per ADR-25.
8. **Admin**: reasons start empty with a reason-code picklist; destructive actions require step-up MFA; masked data by default with an audited reveal flow.

## 7. Visual identity to preserve (summary)

Arch "vanity mirror" motif on imagery; plum `#2B2028` + ivory `#F7F3EF` + bronze/rose-gold foil; Amiri editorial headings + IBM Plex Sans Arabic UI + Cormorant Garamond Latin wordmark; magazine-cover hero with grain and light bloom; asymmetric editorial grid; immersive detail hero with glass buttons; linked-service conversion card; sticky bottom action bar; tonal status pills; honest trust badges with explanation sheet; bottom sheets as the secondary-flow container; 5-item bottom nav with plum gradient active pill and champagne dot; dark full-screen overlay for selfie verification; staggered rise-in entrances. Full token spec in `design-system.md`.
