# M4 — Client & Guest Experience (Android)

Goal: a guest discovers looks and brands, opens a look, picks a service/branch/time, signs in with OTP at the last step, and books; a client tracks bookings, deposits, reschedules/cancels, saves looks/brands, rebooks, and reviews eligible bookings.

All screens: Figma visual identity per `design-system.md`; `AsyncStateView` for loading/empty/error/offline/not-found/forbidden (gap G-02); strings in ARB; RTL; widget tests per state + golden for the primary state.

---

### M4-01 — Home (portfolio-led discovery)
- **Depends on:** M1-11, M2-11, M2-20, M3-01 · **Requirements:** FR-D02, FR-D09, FR-D10, FR-A13 (render), PD-15 · **AT:** AT-01, AT-04 · **UI reference:** CL-01, CL-02 (states); client-and-auth §5
- **Files:** `lib/features/discovery/home/**`, tests
- **Steps:** AppBar with wordmark + notifications bell (signed-in); guest banner; area chips (from `v_public_areas`, default from last choice); CMS hero (magazine cover) and banners from `v_public_home_content`; categories arch rail → Explore with category; trending looks staggered grid (`v_public_portfolio`, price pill only when `bookable_now`); artists rail and centers list (`search_catalog` kind BRAND); rebook card for signed-in clients with a past completed booking (data from `v_my_bookings`). **Not in V1:** "مُروَّج" badges, Collections rail (flag OFF), follow/digest.
- **Acceptance criteria:** guest sees content without sign-in; no model/casting content anywhere; each section has its own empty state.
- **Tests:** widget states; golden; test asserting no "مُروَّج"/sponsored labels render when P1 flags OFF.
- **DoD:** images use thumbnails first; Ken-Burns respects reduced motion.

### M4-02 — Explore and search
- **Depends on:** M4-01 · **Requirements:** FR-D01, FR-D06, FR-D02 · **AT:** AT-01, AT-02 · **UI reference:** CL-06, CL-07, CL-08
- **Files:** `lib/features/search/**`, tests
- **Steps:** search field (debounced 300 ms; Arabic input), Looks/Brands segmented tabs, category chips, filter sheet with **only** area, location mode (in-branch / at home), price range; results grid/list with pagination; empty with reset; brand card shows real verified rating only when sample ≥ threshold, else "لا توجد تقييمات كافية بعد".
- **Acceptance criteria:** no date/time filter control exists; normalized Arabic queries return expected seeds.
- **Tests:** widget tests incl. empty/reset; repository test hitting local stack.
- **DoD:** filter sheet subtitle explains exact availability is checked during booking.

### M4-03 — Look (portfolio item) detail
- **Depends on:** M4-01, M2-18, M2-10 · **Requirements:** FR-D05, FR-D08, FR-D09, FR-D10, FR-B13 · **AT:** AT-04 · **UI reference:** CL-04 (linked), CL-05 (unlinked), CL-14 lightbox
- **Files:** `lib/features/portfolio_view/**`, tests
- **Steps:** reuse the M2-18 look CTA widget; build the immersive hero with back/save/share/report glass buttons; caption, brand card → brand profile; if linked & `bookable_now`: branch chips (only branches where linked service is active), linked-service conversion card with branch price/duration, sticky "احجزي موعدك" → booking wizard prefilled (`source_portfolio_id`); keep the server-issued `SHARE_LINK` token for entries through a resolved look link, otherwise use `attribution.touch(DISCOVERY)`; if not bookable: neutral card "عرض الخدمات" → brand services; other works of the brand; lightbox on image tap. Share opens the native sheet with the current `/l/{token}` URL supplied by the public look projection. Unknown/hidden id → not-found (never another item).
- **Acceptance criteria:** CTA logic matches FR-D08/D10 for linked, unlinked, linked-but-inactive cases.
- **Tests:** widget tests for the three cases + not found.
- **DoD:** report opens the safety report sheet (M8-05) with target PORTFOLIO_ITEM; until M8-05 lands, the button is hidden behind a compile-time feature toggle.

### M4-04 — Brand profile
- **Depends on:** M4-01, M2-10 · **Requirements:** FR-D03, FR-D04, FR-D05, FR-B02, FR-B06, FR-R06, FR-C04, FR-N04 · **AT:** AT-01, AT-02, AT-06 · **UI reference:** CL-09…CL-13; NS-16 (reviews empty/insufficient)
- **Files:** `lib/features/brand_profile/**`, tests
- **Steps:** cover/avatar/name/area/rating (threshold rule), "no competitor ads" (no other brands rendered on this page), branch selector (required when prices differ; shows "السعر يختلف حسب الفرع" until chosen), tabs Services (per selected branch; deposit/approval/home chips; book CTA), Works (portfolio grid), Reviews (verified only; brand reply; empty/insufficient states), Branches (address, hours, home coverage areas + fee); WhatsApp button opens `wa.me` with prefilled Arabic inquiry (never "sent"); share (brand share link) and report. On open: `attribution.touch` (DISCOVERY) or the SHARE_LINK token if opened from a link (M4-11).
- **Acceptance criteria:** paused/unpublished brand shows "غير متاح حاليًا" landing; price shown is the selected branch's.
- **Tests:** widget tests per tab + unavailable state; golden.
- **DoD:** WhatsApp intent tested with `url_launcher` mock.

### M4-05 — Booking wizard with guest OTP gate and re-check
- **Depends on:** M4-04, M3-05, M3-06, M3-07, M1-10 · **Requirements:** §7.1, §4.1 step 2, FR-B07, FR-B08, FR-BO05, FR-BO11, FR-BO13, FR-S11 · **AT:** AT-09, AT-12, AT-18 (client side), AT-01 (acceptance summary) · **UI reference:** CL-15…CL-20; NS-10, NS-11; ui-ux-gap-analysis §6 item 2
- **Files:** `lib/features/booking/**`, `integration_test/client/book_from_look_test.dart`, tests
- **Steps:**
  1. Step 1 branch + services/persons (quantity steppers 48dp; multi-service).
  2. Step 2 location (in-branch / home with client district from coverage; address collected here, shown only to the client until confirmed) + execution mode for multi-person (parallel/sequential) + date picker.
  3. Step 3 slots from `booking.preview`; slots marked `SEQUENTIAL_ALTERNATIVE` show the itinerary and require explicit acceptance; itinerary card shows per-item times and total span.
  4. Step 4 review: line items, travel fee, total, deposit amount + "payment happens outside the app", policy snapshot text, approval note ("سيتم تأكيد الحجز بعد موافقة البراند" if required), notes.
  5. Guest at step 4 → save draft locally (TTL = `attribution_ttl_days` or 2 h, whichever shorter) → OTP flow → back to step 4 → automatic re-preview: show NS-10 states (price changed → accept new quote; slot taken → pick from alternatives; draft expired → restart).
  6. Submit via `booking.request` with idempotency key bound to the draft; never queue offline (blocked with message).
  7. Success screen with status/deposit pills and next steps (deposit instructions → booking detail).
- **Acceptance criteria:** AT-01 summary: guest finds brand → look → service → sign in → books with re-checked availability in the same context.
- **Tests:** widget tests per step/state; integration test on local stack (guest → OTP → booking REQUESTED/CONFIRMED depending on seed); test that request payload contains no origin field.
- **DoD:** double-tap submit creates one booking (idempotency).

### M4-06 — My bookings and booking detail (client)
- **Depends on:** M4-05, M3-08, M3-09 · **Requirements:** FR-BO04, FR-BO06, FR-BO08, FR-B08, FR-R03, FR-N02 · **AT:** AT-13 (client side), AT-14, AT-16 · **UI reference:** CL-24…CL-29; NS-12, NS-13
- **Files:** `lib/features/client_bookings/**`, tests, `integration_test/client/manage_booking_test.dart`
- **Steps:** list Upcoming/Past (guest gate); detail: status explainer for each `booking_status`; deposit panel driven by `deposit_status` (instructions → "عرضت التعليمات" event; "أرسلت العربون" → `MARKED_SENT`; awaiting verification; failed/disputed; refund pending/refunded; hold expired with rebook CTA); items snapshot; policy; reschedule sheet (preview-backed; shows "original kept until new is secured"; failure state); cancel sheet with policy consequence from server; completion acknowledgement prompt when COMPLETED & not acknowledged; dispute entry (reason codes); review CTA only when `review_eligible_at` set (M4-10); home-visit safety panel placeholder (M8-06).
- **Acceptance criteria:** every canonical booking/deposit status has a rendered explainer (test iterates enums).
- **Tests:** widget tests per status; integration test for reschedule failure keeping the original.
- **DoD:** no text claims a bank verified anything.

### M4-07 — Saves backend (`portfolio.save`, `user_saves`)
- **Depends on:** M2-04, M1-04 · **Requirements:** FR-RT03, FR-D07 · **AT:** AT-51 (save part) · **UI reference:** —
- **Files:** migration `m4_07_user_saves.sql` (`user_saves` + `command.save_item_tx`); `supabase/functions/retention-command/**` (create); contracts `portfolio.save`; tests
- **Steps:** set desired state `{target_type BRAND|LOOK, target_id, saved: bool}`; only PUBLISHED targets can be saved; view `v_my_saves` re-checks visibility at read time and returns `available=false` (with no private media) when target became unavailable.
- **Acceptance criteria:** saving a model profile id is impossible (type not allowed); unpublished target returns available=false without data.
- **Tests:** pgTAP + Deno.
- **DoD:** table name `user_saves` only.

### M4-08 — Saves screen
- **Depends on:** M4-07, M4-03, M4-04 · **Requirements:** FR-RT03, FR-D08, FR-D10 · **AT:** AT-51 · **UI reference:** CL-21…CL-23; NS-16
- **Files:** `lib/features/saves/**`, tests
- **Steps:** guest gate; tabs Looks / Professionals (artists + centers combined, filter chip by type); look cards with conditional CTA; unavailable items greyed with "لم يعد متاحًا" and remove action; "recently viewed" kept on device only (not synced).
- **Acceptance criteria:** heart/bookmark toggles reflect server state optimistically with rollback on error.
- **Tests:** widget tests incl. unavailable.
- **DoD:** UI label "المحفوظات"; code/table use `user_saves`.

### M4-09 — Rebook service
- **Depends on:** M4-05, M4-07 · **Requirements:** FR-RT01, FR-RT06, FR-BO10 · **AT:** AT-51 · **UI reference:** CL-19, CL-25 rebook card
- **Files:** migration `m4_09_rebook_service.sql` (`command.retention_rebook_service` → returns a draft: current branch_service ids, current prices/policy, availability via preview); handler in `retention-command`; `lib/features/booking/rebook/**`; tests
- **Steps:** entry points: past booking card, booking detail, saved brand/look; server validates the client owns the source booking or can access the saved item; returns current catalogue mapping (removed services flagged); wizard opens in rebook mode with banner "prices and availability are current" — no "0% commission" wording; on confirmation writes `rebook_source_links` and emits `rebook_service_started/confirmed` facts (M8-07 consumes).
- **Acceptance criteria:** a price change since the original booking is reflected; deposit status not copied.
- **Tests:** pgTAP for authorization and mapping; widget test for banner and removed-service case.
- **DoD:** origin derived per §B.1 for the current entry (never inherited).

### M4-10 — Service reviews (submit, display, reply, report)
- **Depends on:** M3-09, M4-06, M4-04 · **Requirements:** FR-R01…R04, FR-R06 · **AT:** AT-38 · **UI reference:** CL-11, CL-30
- **Files:** migration `m4_10_service_reviews.sql` (`service_reviews`, `service_review_responses`, `command.review_submit_service`, `command.review_reply`, `command.review_report`; `v_public_service_reviews` with first name + initial; rating aggregate view respecting min sample); `supabase/functions/review-command/**`; brand-command handler `review.reply`; Flutter review sheet + brand reviews tab wiring; tests
- **Steps:** submit only when `review_eligible_at` is set and no review exists; rating 1–5 + optional text ≤ 1000; brand reply (one per review, `REVIEWS_REPLY`); report creates `content_reports(SERVICE_REVIEW)`; owner cannot delete or hide.
- **Acceptance criteria:** manual booking cannot be reviewed; completed-without-ack within window cannot be reviewed yet (AT-38).
- **Tests:** pgTAP eligibility matrix; Deno; widget tests.
- **DoD:** aggregates exclude `HIDDEN_BY_MODERATION`.

### M4-11 — Android App Links and deep-link landing
- **Depends on:** M2-10, M1-11, M4-04 · **Requirements:** FR-D07, FR-N05, FR-N06, DOC-29 · **AT:** AT-03, AT-41 · **UI reference:** NS-15, AU-19
- **Files:** `android/app/src/main/AndroidManifest.xml` (intent filters `https://${LINK_DOMAIN}/b/*`, `/l/*`, `/m/*`, `/c/*` with `autoVerify`), `lib/core/links/**`, `tool/link-domain/assetlinks.template.json`, `tool/link-domain/README.md` (hosting the domain: assetlinks + redirect rules to Play Store / static "Android only" notice), tests, `integration_test/links/deep_link_test.dart`
- **Steps:** handle cold/warm links via `app_links`; resolve through `share.resolve`; route by access: PUBLIC → brand/look; AUTHORIZED → restricted model/casting screen; SIGN_IN_REQUIRED → sign-in then re-resolve; NOT_ALLOWED → `RestrictedView`; NOT_FOUND → not-found. A successfully resolved brand/look link triggers `attribution.touch(SHARE_LINK)` for the owning brand. Dev flavor additionally supports a custom scheme for local testing.
- **Acceptance criteria:** a client opening a restricted model link sees the restricted screen and no model data. M4 verifies the denied route using the M2-10 fail-closed resolver and contract fixtures. M6-04/M6-05 implement authorized restricted targets; M10-12 exercises both access paths against staging.
- **Tests:** unit tests of route resolution; integration test with `adb shell am start` documented for staging.
- **DoD:** local development scope can be `DONE` after its acceptance criteria and tests pass. Separately, G4 requires executed real-device App Link verification against a controlled staging domain with hosted assetlinks and matching staging signing certificate; a placeholder alone is not evidence. Final production-domain setup and verification remain GATED on OD-05 for G5 and do not block dependent implementation.
