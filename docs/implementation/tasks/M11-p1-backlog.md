# M11 — P1 Backlog (flag-gated, not required for the first public release)

PRD §18: P1 need not be enabled at launch, but behaviour must be proven before enabling for the public. Each task below ships **behind its flag, default OFF**, and some are additionally blocked by open decisions. None may start before the P0 milestone it extends is `DONE`.

---

### P1-01 — Editorial Collections rail (client)
- **Depends on:** M9-07, M4-01 · **Requirements:** FR-D11 · **AT:** AT-04 (P1 part) · **Flag:** `editorial_collections_rail` · **UI reference:** CL-03
- **Files:** `lib/features/discovery/collections/**`, admin collection item picker extension
- **Steps:** rail on Home + collection sheet; only licensed, published items; occasion labels (سوارية، خطوبة، عرائس) from CMS.
- **Acceptance criteria:** rail hidden when flag OFF or collection empty.
- **Tests:** widget tests; pgTAP for view filter.
- **DoD:** no UGC from clients.

### P1-02 — Short video in portfolio
- **Depends on:** M2-08, M2-18 · **Requirements:** FR-B09, FR-B14, NFR-10 · **AT:** AT-07 (video part) · **Flag:** `PORTFOLIO_VIDEO` · **Blocked by:** cost/safety decision (FR-B14)
- **Files:** media pipeline extension (duration/size limits, poster frame, external or on-device transcoding choice ADR), Flutter player (no autoplay on cellular)
- **Acceptance criteria:** videos rejected while flag OFF; limits enforced server-side.
- **Tests:** Deno + widget.
- **DoD:** cost estimate documented before enabling.

### P1-03 — CMS scheduling and multi-editor review
- **Depends on:** M9-07, P1-13 · **Requirements:** FR-A13 (P1 part) · **AT:** AT-58 (P1 part) · **Flag:** `cms_scheduling`
- **Steps:** `IN_REVIEW`, `SCHEDULED` statuses; scheduled publish job; second-editor approval; archived legal policy versions in editor.
- **Tests:** pgTAP + Playwright.

### P1-04 — Commission ledger and disputes
- **Depends on:** M3-05, M9-12 · **Requirements:** FR-BO12, FR-M03, PD-20 · **AT:** AT-19 · **Flag:** `MARKETPLACE_COMMISSION` · **Blocked by:** OD-14
- **Steps:** `fee_ledger` (new migration), eligibility only `MARKETPLACE_DISCOVERY` + NEW + confidence ≥ MEDIUM + brand accepted fee policy version; brand dispute flow; never counts GMV as revenue.
- **Tests:** pgTAP for eligibility matrix (manual/share/unknown/returning = no fee).

### P1-05 — Paid digital subscriptions
- **Depends on:** M9-10 · **Requirements:** FR-M02, PD-21 · **AT:** AT-45, AT-46 (P1 part) · **Flag:** `PAID_SUBSCRIPTIONS` · **Blocked by:** OD-13
- **Steps:** billing channel per approved decision (e.g., Google Play Billing), server receipt verification, restore/cancel/refund states, tax handling, entitlement precedence `paid verified` first.
- **Tests:** receipt verification with sandbox; precedence tests.

### P1-06 — Featured placement (labelled)
- **Depends on:** M2-11, P1-05 · **Requirements:** FR-M04 · **AT:** AT-47 · **Flag:** `featured_placement`
- **Steps:** clearly labelled "مُروَّج/إعلان" slots; never alters safety ranking or review order; admin approval.
- **Tests:** widget test for label; search ranking test.

### P1-07 — Promoted casting
- **Depends on:** M6-05, P1-05 · **Requirements:** FR-M05 · **AT:** AT-48 · **Flag:** `promoted_casting`
- **Steps:** only trusted brands with reviewed castings; labelled; no completion guarantee copy.
- **Tests:** pgTAP eligibility; widget label.

### P1-08 — Loyalty / repeat-booking offers
- **Depends on:** M4-09 · **Requirements:** FR-RT08 · **AT:** AT-56 · **Flag:** `loyalty_offers`
- **Steps:** brand- or platform-funded offers with budget, validity, eligibility; no rewards for reviews; abuse limits.
- **Tests:** pgTAP abuse rules.

### P1-09 — Follow professionals and weekly digest
- **Depends on:** M8-03 · **Requirements:** FR-RT09 · **AT:** AT-55 (P1 part) · **Flag:** `follow_and_digest`
- **Steps:** follows respecting trust/permissions (no model directory leak to clients); opt-in digest with quiet hours/cap.
- **Tests:** RLS + scheduling tests.

### P1-10 — Marketing campaigns, segments, scheduled messages
- **Depends on:** M8-03, P1-13 · **Requirements:** FR-A22, FR-RT07 · **AT:** AT-55, AT-61 (P1) · **Flag:** `marketing_campaigns`
- **Steps:** segment builder (role/city/engagement/profile type/marketing consent), preview & dry run, frequency cap, quiet hours, opt-out, cost estimate; approval workflow.
- **Tests:** consent suppression tests.

### P1-11 — Referral / ambassador program
- **Depends on:** M9-08 · **Requirements:** FR-A23 · **AT:** AT-56, AT-61 (P1) · **Flag:** `verified_referral_program`
- **Steps:** trackable referrals, reward limits, duplicate/fraud detection, terms acceptance.
- **Tests:** fraud rule tests.

### P1-12 — Advanced campaign analytics and cohorts
- **Depends on:** M8-07, M9-08 · **Requirements:** FR-A20 · **AT:** AT-61 (P1) · **Flag:** `advanced_analytics`
- **Steps:** invite → onboarding → first booking/casting → week-4 return → trial-to-paid funnels by segment; campaign cost; privacy-safe aggregates.
- **Tests:** view tests.

### P1-13 — Additional admin roles, bulk grants with dual approval, SSO
- **Depends on:** M9-15 · **Requirements:** FR-A19 (P1 part), Design §39.1 · **AT:** AT-60 (bulk extension)
- **Steps:** `CONTENT_MANAGER`, `GROWTH_MARKETER`, `SUPPORT`, `FINANCE_READ`; `admin_action_requests` for dual approval; cost caps; SSO provider.
- **Tests:** permission matrix tests.

### P1-14 — CRM bulk import and consent-based account linking
- **Depends on:** M5-05 · **Requirements:** FR-C06 (bulk part), FR-C02 (linking) · **AT:** AT-15, AT-34 (extensions) · **Flag:** `crm_bulk_import`
- **Steps:** CSV import with validation and purpose notice; client-initiated link request with proof of phone ownership (OTP) and consent; never automatic.
- **Tests:** import validation; linking consent tests.
