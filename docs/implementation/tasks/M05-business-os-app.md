# M5 — Business OS (Makeup Artist & Beauty Center, Android)

Goal: the daily value loop for professionals — what needs action today, a unified calendar of in-app and external bookings, a few-step manual booking, booking actions incl. manual deposits, private CRM, review replies, honest insights — with branch-scoped permissions.

---

### M5-01 — Business shell and "today" dashboard
- **Depends on:** M3-06, M3-07, M2-12 · **Requirements:** FR-C03, FR-C07, FR-RT04, FR-RT05 · **AT:** AT-21, AT-53 · **UI reference:** BZ-00 branch banner, BZ-01 dashboard; business-and-plans §5 (hero card, quick-action tiles, counter tiles)
- **Files:** migration `m5_01_business_today.sql` (`v_business_today` security-invoker view: pending approvals, deposits awaiting verification, today/next bookings, expiring holds, upcoming sessions/offers/deliverables placeholders filled in M7), `lib/features/business_dashboard/**`, tests
- **Steps:** branch switcher strip (all branches or one; only branches the member can view; lock icon for others not shown — simply absent); hero "اليوم" card; action list ("يحتاج إجراء اليوم") with deep links to booking detail; quick actions: add external booking (primary), block time, share brand link; counters split by origin (Marketplace / Brand link / Manual) for the selected period — counts only, **no GMV-as-revenue**; grant banner if a promo grant expires within 14 days (M2-19 link).
- **Acceptance criteria:** a manager with one branch sees only that branch's items; counters equal the SQL counts per origin.
- **Tests:** pgTAP for view scoping; widget tests (owner, manager, empty day, error, offline); golden.
- **DoD:** single dashboard (no parallel retention dashboard — FR-RT04).

### M5-02 — Unified calendar (day / week)
- **Depends on:** M5-01 · **Requirements:** FR-C03, FR-C06, PD-16, Design §31.2 · **AT:** AT-21, AT-15 (calendar side) · **UI reference:** BZ-03, BZ-04
- **Files:** migration `m5_02_calendar_view.sql` (`v_brand_calendar`: bookings + time blocks + collaboration sessions (empty until M6) per branch/resource with source badge), `lib/features/calendar/**`, tests
- **Steps:** day strip (66dp cells with counts), day timeline per resource and week overview; blocks colour-coded by source (marketplace / brand link / manual / collaboration / blocked) with legend and text labels (not colour only); filters (branch, resource, status); tap → booking detail; long-press empty slot → quick add (M5-03) or block time (M2-16 sheet); times in branch timezone.
- **Acceptance criteria:** manual and in-app bookings appear on the same timeline; DST day renders correctly.
- **Tests:** widget tests with fixtures incl. DST; golden for day view.
- **DoD:** performance: 200 events/week render without jank on a mid device (profile mode check noted).

### M5-03 — Manual (external) booking builder
- **Depends on:** M5-02, M3-05 · **Requirements:** FR-BO07, FR-C02, FR-C06, FR-RT05, FR-B07 · **AT:** AT-15, AT-18, AT-53 · **UI reference:** BZ-02, BZ-05; NS-11, NS-18
- **Files:** `lib/features/manual_booking/**`, tests, `integration_test/business/manual_booking_test.dart`
- **Steps:** quick path (≤ 4 inputs): customer (search existing CRM or type name; phone optional), service(s)/units, time (slot list from preview for the chosen day or "custom time" validated by preview), channel (WhatsApp / phone / walk-in / other); advanced: multiple items with sequential/parallel; deposit status at creation (not required / already received → recorded as `VERIFIED_MANUALLY` only when the actor also has `DEPOSITS_VERIFY` / awaiting); conflict state with alternatives; confirmation shows it does **not** create a client account, review, or commission.
- **Acceptance criteria:** created booking has origin `MANUAL_EXTERNAL` and the chosen channel; overlapping slot rejected with alternatives; a creator without `DEPOSITS_VERIFY` cannot record an already received deposit and can select awaiting deposit instead.
- **Tests:** widget tests; integration test creating a manual booking then attempting an overlapping client booking (rejected).
- **DoD:** ≤ 4 taps+inputs for the quick path (UX-RC-02).

### M5-04 — Business bookings list and booking actions
- **Depends on:** M5-01, M3-06…M3-09 · **Requirements:** FR-BO04, FR-BO06, FR-BO08, FR-C04, FR-S11 · **AT:** AT-13, AT-14, AT-16, AT-20 · **UI reference:** CL-27/BZ-17 business view; NS-12, NS-17
- **Files:** `lib/features/booking_admin/**`, tests
- **Steps:** list with filters (status, origin, branch, date); detail with origin + relationship chips, items/itinerary, policy snapshot, deposit panel; actions by permission: confirm (with alternatives on failure), reject (reason codes), verify deposit (manual wording; hold timer visible), mark failed/disputed, refund pending/refunded, reschedule (atomic; failure keeps original), cancel (reason), complete, no-show (after grace), open dispute; WhatsApp reminder opens `wa.me` with template (customer phone only with `CRM_CONTACT_VIEW`; never logged as sent); home address card visible only per FR-S11.
- **Acceptance criteria:** each action button hidden/disabled exactly per permission and status (table-driven test from state-machines §A).
- **Tests:** widget tests table-driven per status×permission; golden.
- **DoD:** every destructive action confirms with a dialog.

### M5-05 — CRM (backend commands + screens)
- **Depends on:** M3-02, M5-01 · **Requirements:** FR-C01, FR-C02, FR-C05, FR-S12 · **AT:** AT-15, AT-20, AT-34 · **UI reference:** BZ-10, BZ-11; NS-19
- **Files:** migration `m5_05_crm_commands.sql` (`crm_upsert_customer`, `crm_add_note`, `crm_erase_customer`, `crm_record_consent`); handlers in `brand-command`; `lib/features/crm/**`; tests
- **Steps:** list/search (name, masked phone), customer detail (bookings with this brand only, notes, consent records, purpose notice "تُستخدم بيانات العميلة لإدارة حجوزاتها لدى البراند فقط"), add/edit (manual entry; bulk import is P1; never link or merge external records to platform accounts by matching phone in V1), notes with sensitive-data guidance, erase (anonymize name/phone, keep bookings with "عميلة محذوفة" label; audit); managers see branch-related customers only; phone requires `CRM_CONTACT_VIEW`.
- **Acceptance criteria:** erased customer's phone is null everywhere; brand B search never returns brand A customers; "book for this customer" opens the M5-03 builder prefilled with the customer — it never creates a booking directly.
- **Tests:** pgTAP for erase and scoping; widget tests.
- **DoD:** no marketing send actions exist.

### M5-06 — Reviews management (business)
- **Depends on:** M4-10 · **Requirements:** FR-R04 · **AT:** AT-38 · **UI reference:** NS-20
- **Files:** `lib/features/reviews_manage/**`, tests
- **Steps:** list of verified reviews (branch filter), reply composer (one reply; edit within 24 h — **[proposed default]**), report review; no delete/hide.
- **Acceptance criteria:** UI offers no delete action; reply visible on public profile.
- **Tests:** widget tests.
- **DoD:** permission `REVIEWS_REPLY` enforced in UI and server.

### M5-07 — Business insights (basic / extended)
- **Depends on:** M5-01, M2-09 · **Requirements:** FR-C07, PRD §33.3 insights row · **AT:** AT-21 · **UI reference:** NS-21; SB-02 "no guaranteed earnings" copy
- **Files:** migration `m5_07_insights.sql` (`v_brand_insights_basic` last 30 days; `v_brand_insights_extended` 90 days gated by entitlement `insights_level`), `lib/features/insights/**`, tests
- **Steps:** bookings by origin (counts), confirmed vs completed, cancellations/no-shows, occupancy % (reserved minutes / available minutes per resource), pending requests, returning-customer rate; label external bookings as "خارج المنصة"; no revenue claims.
- **Acceptance criteria:** Free sees 30-day basic; extended requires active grant.
- **Tests:** pgTAP calculations on seed; widget tests.
- **DoD:** numbers match SQL in tests.

### M5-08 — Brand activity log
- **Depends on:** M2-07 · **Requirements:** FR-B04 ("يُسجل النشاط"), FR-A04 · **AT:** AT-05 · **UI reference:** NS-22
- **Files:** migration `m5_08_brand_activity.sql` (`v_brand_activity` from `audit_events` filtered to brand targets, owner only, PII-minimized), `lib/features/brand_settings/activity_log_screen.dart`, tests
- **Steps:** owner-only list (actor name, action label, target, time); filter by member/action type.
- **Acceptance criteria:** managers cannot access; entries appear for permission, price, deposit and booking actions.
- **Tests:** pgTAP + widget.
- **DoD:** no before/after values containing customer phone are exposed.
