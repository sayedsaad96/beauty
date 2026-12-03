# Business Roles & Plans — Screen Inventory and Gap Analysis

## 1. Header

**Scope.** Business-side screens of the Figma Make prototype for the Makeup Artist (MUA) and Beauty Center roles, including Branch Manager / staff views: the daily dashboard, calendar, services, the "More" hub, CRM, branches, team permissions, portfolio, and the subscription and growth area. Collaboration screens (`CollaborationsBusinessScreens.tsx`) and the shared booking detail screen are outside this review. They are referenced only where a business flow depends on them.

**Source files reviewed (read in full):**
- `docs/design/figma-make-source/src/components/screens/BusinessScreens.tsx` (2,733 lines). Referenced below as `BS:<line>`.
- `docs/design/figma-make-source/src/components/screens/SubscriptionGrowthScreens.tsx` (909 lines). Referenced below as `SG:<line>`.

**Supporting context consulted:**
- `src/App.tsx`. Tabs at `App:164-176` (MUA tabs are Overview/Calendar/Portfolio/Collaborations/More; Center tabs are Overview/Calendar/Branches/Collaborations/More). Routes at `App:290-305`.
- `src/types/prototype.ts` (`T:<line>`).
- `src/store/PrototypeContext.tsx` (`PC:<line>`).
- `src/data/mockData.ts` (`MD:<line>`).
- `src/data/adminAndRetentionData.ts` (`AR:<line>`).
- `src/components/screens/ClientScreens.tsx` `BookingDetailScreen` (`CS:<line>`). This screen is shared with business viewers.

**Canonical references:**
- PRD v1.4: FR-B01..B14, FR-BO01..BO14, FR-C01..C07, FR-R04, FR-S05/S12, FR-M01..M05, FR-A16/A17, FR-RT04/RT05, FR-SC01, §33.3, AT-05..AT-21, AT-43..AT-48, AT-53.
- Design v1.6: §5.5 (business UI), §6.1–6.4 (branches/services/resources), RBAC row at line 734.

**Drift note.** The prototype was built against PRD v1.3 / Design v1.5. The drift that matters most for the Flutter build:
- **Booking origin enum:** `T:15-19` still contains `RETURNING_CLIENT` and lacks `UNKNOWN`. It also uses a parallel `source: "in_app" | "external_manual"` field (`T:216`).
- **Deposit status enum:** `T:39-45` lacks `INSTRUCTIONS_SHOWN`, `FAILED_OR_DISPUTED`, and `REFUNDED`.
- **Capacity:** modelled as `branch.studioChairs` / `vipRooms` (`T:55-56`) and `service.maxUnitsPerSlot` (`T:74`). There are no resources.
- **Team permissions:** a single `collaborations` boolean (`T:142-149`).
- **Subscriptions:** treated as live, priced plans with trial, renewal, and receipts (`T:442-477`, `MD:1693-1740`).

Treat the prototype as **visual reference only**. All enums, state machines, and permissions must come from PRD v1.4 / Design v1.6.

Severity scale: **Critical** means it violates a P0 rule or legal/commercial guardrail, or would ship a false claim. **High** means a P0 functional gap or a wrong data model surfaced in the UI. **Medium** means a UX or flow defect. **Low** means polish.

---

## 2. Screen Inventory

| Screen ID | Component (file:line) | Role(s) | Purpose | Key UI elements & CTAs | States covered | Mapped FR IDs |
|---|---|---|---|---|---|---|
| BZ-00 | `ActiveBranchBanner` BS:101-186 | Center (Owner / Manager / Staff) | Header strip for the active branch, plus a prototype role-persona simulator | Branch chips with lock icon for out-of-scope branches (BS:126-148); persona switcher «عرض بصلاحية:» (BS:150-183) | Locked-branch chip only | FR-B02, FR-B04 |
| BZ-01 | `BusinessDashboardScreen` BS:189-1010 | MUA, Center Owner, Manager | Daily dashboard: "what needs action today" | Hero «مواعيد النهارده وإدارة يومكِ» (BS:328-381) with «إضافة حجز خارجي» and «التقويم الموحّد»; «رابط البراند» share (BS:340-351); founding-pro grant card (BS:384-438); 5 quick actions (BS:441-522); 4 counters (BS:525-554); multi-branch summary (BS:557-606); request/deposit queue (BS:609-695); «مواعيد النهارده» (BS:698-734); tools grid (BS:737-770); collab summary (BS:773-786); insights strip (BS:789-823); mini CRM (BS:826-859); plan card (BS:862-886); confirmed upcoming (BS:889-913) | Loading (BS:231-232), error (BS:233), auth-expired (BS:234-244), offline banner (BS:299), branch-restricted (BS:301-313), empty (BS:314-324) | FR-C03, FR-C06, FR-C07, FR-RT04, FR-RT05, FR-BO04, FR-A16/A17 |
| BZ-02 | Add External Booking sheet (dashboard) BS:918-1007 | MUA, Center, Manager | Manual booking from WhatsApp or phone | Service select, client name, phone (dir=ltr), date (3 fixed options), time chips (4 fixed), CTA «تثبيت الحجز في التقويم وسجل العميلات» | CTA disabled while name < 2 chars (BS:987) | FR-BO07, FR-C06, FR-C02 |
| BZ-03 | `BusinessCalendarScreen` BS:1013-1511 | MUA, Center, Manager | Combined calendar of bookings, collab sessions, and blocks | AppBar «تقويم الموارد الموحّد» with «إدارة الإتاحة» and «+ خارجي» (BS:1107-1129); resource header (BS:1149-1160); day/week tabs (BS:1163-1170); day strip (BS:1173-1205); source filters (BS:1208-1225); week list (BS:1228-1284); day hourly grid with booking cards, collab banners, blocked slots, «+ حجز خارجي هنا» (BS:1286-1400) | Branch-restricted (BS:1133-1145) only | FR-C03, FR-C06, FR-BO07, FR-B05, FR-BO09 |
| BZ-04 | Availability / Block Time sheet BS:1405-1451 | MUA, Center, Manager | Block one time slot | Slot chips, reason input «سبب الحجب (يظهر لفريقك فقط)», CTA «تأكيد حجب الموعد من الحجوزات»; inline «إلغاء الحجب» in grid (BS:1360-1366) | None | Design §6.4 time blocks, FR-B02 exceptions |
| BZ-05 | Quick Add External Booking from slot BS:1454-1508 | MUA, Center, Manager | Manual booking pre-filled with the tapped slot | Service select, name, phone, CTA «تثبيت الموعد في التقويم» | Disabled while name < 2 chars | FR-BO07, FR-C06 |
| BZ-06 | `BusinessServicesCatalogScreen` BS:1514-1753 | MUA, Center Owner; Manager read-only | Service catalog with per-branch price | AppBar «إدارة الخدمات والتسعير» + «إضافة خدمة» (BS:1566-1582); read-only banner (BS:1587-1592); service cards showing branch price, duration, deposit, location (BS:1593-1639) | Read-only (permission) banner | FR-B05, FR-B06, FR-BO05 |
| BZ-07 | Service Editor sheet BS:1642-1750 | Owner | Create or edit a service and its branch price | Name, «السعر لـ {district}», duration, deposit, category (5 fixed), home-service toggle, «حفظ الخدمة والتسعير»; snapshot note (BS:1646) | Disabled while title < 3 chars | FR-B05, FR-B06, FR-B08, FR-BO05 |
| BZ-08 | `BusinessBrandManageScreen` ("More" tab) BS:1756-1995 | MUA, Center (all personas) | Brand hub and menu | Cover/avatar card, «مشاركة» (BS:1798-1809), «تعديل هوية البراند», «معاينة كعميلة» (BS:1815-1825); menu: services, CRM, «إدارة الاشتراك والعمولات والترويج», portfolio, branches (Center), team, safety, privacy, help (BS:1829-1967) | None | FR-B01, FR-B04, Design §5.5 Brand Settings |
| BZ-09 | Edit Brand Bio sheet BS:1970-1992 | Owner | Edit brand bio | Textarea + «حفظ التعديلات» | None | FR-B01 |
| BZ-10 | `BusinessCRMScreen` BS:1998-2097 | MUA, Center, Manager (branch-scoped) | Brand-private customer list | Search «ابحثي باسم العميلة أو رقم الهاتف...», filters «كل العميلات / عميلات متكررات / حجوزات واتساب وهاتف», cards with source badge «عميلة تطبيق» / «حجز خارجي (بدون حساب)» | Empty (BS:2048-2052) | FR-C01, FR-C02, FR-C05 |
| BZ-11 | `BusinessCRMClientDetailScreen` BS:2101-2278 | MUA, Center, Manager | Customer profile | Name and phone, visit badge, «مراسلة واتساب يدوية» (BS:2158-2170), «حجز موعد سريع» (BS:2171-2187), preferences chips + add (BS:2192-2228), «ملاحظات تحضيرية خاصة» (BS:2230-2250), booking history (BS:2252-2274) | None | FR-C01, FR-C04, FR-C05, FR-S12 |
| BZ-12 | `BusinessBranchesScreen` (Center tab) BS:2281-2408 | Center Owner, Manager | List of branches with summary capacity | Plan banner «خطة الفروع والاشتراك المتعدد» (BS:2308-2324); branch card: name, address, chairs/rooms/bookings, collab note, hours, «اختيار الفرع» / «تقويم موارد الفرع», «صلاحيات الفريق» | Locked branch badge «مقيد الصلاحية» (BS:2348-2352) | FR-B02, FR-B04, FR-B05 |
| BZ-13 | `BusinessTeamPermissionsScreen` BS:2411-2550 | Owner (route not gated) | Team members and permission toggles | Member card with branch scope and phone; permission chips «إدارة الحجوزات / تأكيد العربون / الخدمات / تعديل الأسعار / معرض الأعمال / التعاونات والموديلز» (BS:2419-2426, BS:2468-2486) | None | FR-B04, Design §22 / RBAC line 734 |
| BZ-14 | Invite Manager sheet BS:2493-2547 | Owner | Invite a branch manager or coordinator | Name, free-text role title, phone, CTA «إرسال الدعوة وتفعيل الصلاحيات المحددة» | Disabled while name < 2 chars | FR-B04 |
| BZ-15 | `BusinessPortfolioManageScreen` (MUA tab / Center sub-screen) BS:2553-2733 | MUA, Center | Manage portfolio items | Rights rule banner (BS:2595-2598); 2-column grid showing linked service; «معاينة في اكتشاف العميلة» (BS:2621-2633); «إضافة عمل» | None (no empty state) | FR-B09, FR-B11, FR-B12, FR-B13, FR-B14 |
| BZ-16 | Portfolio Upload & Link sheet BS:2640-2730 | MUA, Center | Add a look and link it to a service | Title, caption, category, single service link, «نتج هذا العمل عن تعاون موثّق الحقوق» checkbox, rights acknowledgement checkbox, CTA «نشر ومعاينة الإطلالة فوراً كعميلة» | Disabled unless rights box checked and title ≥ 3 chars | FR-B09, FR-B11, FR-B12, FR-B13 |
| BZ-17 *(dependency, outside scope)* | `BookingDetailScreen` business branch CS:2880-3192 | MUA, Center, Manager | Booking actions for the business | Approve «الموافقة على الطلب» / decline «الاعتذار عن الموعد» (CS:3026-3032); complete / reschedule / cancel (CS:3034-3046); deposit verify «تأكيد استلام العربون يدوياً وتثبيت الحجز» (CS:2984-2990); WhatsApp reminder (CS:3049-3061) | None | FR-BO04, FR-BO06, FR-BO08, FR-C04 |
| SB-01 | `SubscriptionAndGrowthScreen` shell SG:33-909 | Owner (route not gated) | Plans, ledger, and promotions hub | AppBar «إدارة الاشتراك ونمو الأعمال» + «تعديل الفرضيات» (SG:92-105); hypothesis banner «افتراضات تسعير بحثية للاختبار — ليست لائحة أسعار نهائية» (SG:108-124); 4 tabs (SG:126-135) | None | FR-M01, FR-M02, FR-A16, FR-A17 |
| SB-02 | Tab «نظرة عامة» SG:138-407 | Owner | Grant status, effective entitlement, lifecycle | Grant hero (SG:141-247) with countdown, included tools, post-expiry explanation, and simulators; entitlement-origin card (SG:251-336); lifecycle simulator (SG:340-375); «سجل الفوترة والاشتراك» (SG:378-406) | Grant ACTIVE / EXPIRED / REVOKED; sub FREE / TRIAL_ACTIVE / PRO_ACTIVE / BILLING_PENDING / CANCEL_SCHEDULED / TRIAL_EXPIRED | FR-A16, FR-A17, FR-M01, FR-A08, AT-43, AT-59 |
| SB-03 | Tab «الباقات» SG:411-538 | Owner | Compare plans | Free card; Artist Pro «فرضية بحثية: ٢٩٩ – ٣٩٩ ج.م» + «ابدئي تجربة ١٤ يوماً» / «طلب ترقية (اختباري)»; Center Pro «فرضية بحثية: ٥٩٩ – ٨٩٩ ج.م» + «تجربة باقة السنتر» / «سياسة الفوترة الرقمية» | None | FR-M01, FR-M02, §33.3 |
| SB-04 | Tab «العمولات والفواتير» SG:542-616 | Owner | Attribution / fee ledger | Explainer, entries with origin badge, value, fee, «اعتراض على المصدر» | DISPUTED entry | FR-BO12, FR-M03 (P1) |
| SB-05 | Tab «الترويج» SG:619-768 | Owner | Featured placement and promoted casting | Featured card with «مُروَّج» preview and activation toggle; insights «نتائج التفاعل الفعلية (بدون وعود أرباح مضمونة)»; promoted-casting list with «ترويج الفرصة» | No-castings CTA (SG:736-744) | FR-M04, FR-M05 (P1) |
| SB-06 | Edit Pricing Assumptions sheet SG:773-843 | Owner (should be Admin only) | Edit test prices | 5 numeric inputs with ranges; «حفظ وتحديث الأسعار الاختبارية» | None | (none; internal tool) |
| SB-07 | Upgrade & Play Billing Policy sheet SG:846-870 | Owner | Billing disclosure | Two-point explanation; «فهمت، العودة للباقات» | None | FR-M02, PD-21 |
| SB-08 | Fee Dispute sheet SG:873-896 | Owner | Dispute an attribution entry | Reason textarea, «إرسال الاعتراض للمراجعة» | None | FR-M03 (P1) |
| SB-09 | Cancel Renewal dialog SG:899-907 | Owner | Cancel auto-renewal | «تأكيد إلغاء التجديد التلقائي» | None | FR-M02 (P1) |

---

## 3. Per-Screen Findings

Each finding uses the format: **ID · [TAG] · Severity · Rule/FR** → evidence → **Required Flutter treatment**.

### BZ-00 ActiveBranchBanner

- **F-BZ00-1 · [CONTRADICTION] · Critical · FR-B04, AT-05, AT-49.** Permissions are hard-coded on the client from a persona: branch IDs at BS:74-78, `canEditPricing = owner` at BS:81, `canVerifyDeposits = persona !== "authorized_staff"` at BS:82, `canManageCollabs = owner` at BS:83. The member's explicit permission set is never read. A branch manager can therefore verify deposits whatever the owner granted.
  **Treatment:** derive every capability from the server-issued membership: `brand_members` + `branch_scope` + permission keys (`BOOKING_*`, `SERVICES`, `PRICING`, `DEPOSIT_VERIFY`, `MEDIA`, `COLLAB_CASTING_WRITE`, `COLLAB_AGREEMENT_APPROVE`/`SIGN_COLLABORATION`, `COLLAB_FINANCE_ACK`, `COLLAB_CONTACT_VIEW`). Enforce with RLS/RPC. The UI only hides or disables.
- **F-BZ00-2 · [CONTRADICTION] · High · FR-B04.** The persona simulator «عرض بصلاحية:» (BS:150-183) lets any user switch to «المالكة (كل الفروع)». It also introduces a third role, `authorized_staff` (T:13), which does not exist in canon.
  **Treatment:** remove from the product. Keep the dark branch-chip strip visually (BS:116-148) as the **branch switcher**, with lock icons for branches outside the user's scope. Canon has Owner plus Branch Manager with a permission set; "staff" is just a manager with fewer permissions.
- **F-BZ00-3 · [UX] · Low.** The label «الفرع النشط وصلاحية المستخدمة:» (BS:120) mixes two concepts, and the count «{n} فروع» (BS:122) has no "All branches" option.
  **Treatment:** add a «كل الفروع» chip for owners (Design §5.5 asks for an all-branches filter) and show the role as a separate small badge.

### BZ-01 Business Dashboard

- **F-BZ01-1 · [CONTRADICTION] · Critical · FR-BO10, AT-18.** `RETURNING_CLIENT` is used as a booking origin in the returning count (BS:280-282), the per-branch «عائدة» count (BS:577-579, BS:596), and `BookingOriginBadge` (BS:635, BS:722).
  **Treatment:** origin is limited to `MARKETPLACE_DISCOVERY | BRAND_SHARE_LINK | MANUAL_EXTERNAL | UNKNOWN`, decided server-side. "Returning" must come from `customer_relationship` (NEW / RETURNING / UNKNOWN) and be shown as a separate chip.
- **F-BZ01-2 · [CONTRADICTION] · High · FR-C07, Design §5.5.** There are only two channel counters: «من المنصة» (`source === "in_app"`, BS:540-546) and «واتساب/هاتف» (BS:547-553). Marketplace and Brand Link are merged.
  **Treatment:** show three separate counters (Marketplace / Brand Link / Manual) plus optional Unknown. Keep the 4-tile visual (BS:525-554) as a 2×2 or 3+1 layout.
- **F-BZ01-3 · [CONTRADICTION] · High · FR-B05, Design §6.2.** The multi-branch summary shows `studioChairs` / `vipRooms` as capacity (BS:599).
  **Treatment:** show utilisation derived from `resources` (for example «٣ موارد • ٦٥٪ إشغال اليوم»). Never show a standalone chair counter.
- **F-BZ01-4 · [MISSING] · High · FR-RT04, AT-53.** The action queue (BS:609-695) covers only `REQUESTED` and deposits that are `MARKED_SENT`. Collaboration actions (agreements to approve, deliverables due, applications to review), expiring requests, and offers appear only as a passive summary card (BS:773-786), not as action items. The notifications inbox is a separate icon (BS:295).
  **Treatment:** build one «يحتاج إجراء اليوم» list that merges booking, deposit, collab, and deliverable actions from the same sources as the calendar and inbox. Show each item only when the user has the matching permission. Do not build a parallel dashboard.
- **F-BZ01-5 · [CONTRADICTION] · High · FR-S07, FR-B04.** `pendingCollabApps` is not filtered by brand (BS:273-275) and is shown to every persona (BS:776-777).
  **Treatment:** scope to the brand and gate on `COLLAB_CASTING_WRITE` (applications) or the collab view permission.
- **F-BZ01-6 · [CONTRADICTION] · High · FR-S05.** The quick action «إنشاء فرصة تعاون» with subtitle «Casting معتمد للموديلز» (BS:490-502), and «دعوة موديل مرة تانية» (BS:503-520), are shown with no trust-level or permission check. «معتمد» implies the casting is already approved.
  **Treatment:** show these only when the brand has passed the collaboration trust level and the user holds `COLLAB_CASTING_WRITE`. Otherwise show a locked tile linking to the trust-gate screen. Drop the word «معتمد».
- **F-BZ01-7 · [P1-LEAK] · Medium · FR-M03, FR-BO12.** The copy «٠٪ عمولة» (BS:461, BS:552), the hero line «بدون أي عمولة منصة» (BS:355-356), and the plan card «حالة المزايا، المنح الترويجية، والعمولات» (BS:871) all imply that a commission model exists.
  **Treatment:** while `MARKETPLACE_COMMISSION` is OFF, remove commission wording. Keep "no client account required" messaging.
- **F-BZ01-8 · [CONTRADICTION] · Medium · FR-B01 (share link via Android App Links).** Share uses a custom scheme, `app://beautystudio.eg/brand/${slug}` (BS:344), and a toast instead of the system share sheet.
  **Treatment:** use an `https://<domain>/b/<token>` App Link with the Android share intent and a copy fallback. Keep the pill button «رابط البراند» (BS:340-351).
- **F-BZ01-9 · [CONTRADICTION] · Medium · FR-A16, §33.4/33.5.** The grant card hard-codes the founder programme framing («أهلًا بيكي في برنامج المحترفين المؤسسين», BS:402) and shows `durationDays` (mock 90, AR:176). That is acceptable as data, but the card does not show the benefit bundle version or limits.
  **Treatment:** keep the visual (gradient card, progress bar BS:423-430, the no-charge copy at BS:410-413 and BS:432-434). Bind all values to `promotional_grants` (benefit_bundle_id/version, starts_at/expires_at). Add an «ماذا يتغير عند الانتهاء» link to the grant status screen.
- **F-BZ01-10 · [CONTRADICTION] · Medium · FR-C05, FR-S12.** The mini CRM preview shows free-text client notes on the dashboard (BS:854) to any persona.
  **Treatment:** show only name and last/next visit. Notes stay inside the customer profile (BZ-11) and are gated by permission.
- **F-BZ01-11 · [UX] · Medium.** «مواعيد النهارده» (BS:698-734) and «المواعيد المؤكدة القادمة» (BS:889-913) overlap. Requests also appear both in the queue and in today's list (BS:252-256).
  **Treatment:** use one chronological "today" list with status chips, plus an "upcoming" section that excludes today.
- **F-BZ01-12 · [CONTRADICTION] · Medium · FR-BO09.** Today is a hard-coded Arabic label (BS:246) and items are matched by label string (BS:254).
  **Treatment:** store times in UTC and compute "today" in `Africa/Cairo`.
- **F-BZ01-13 · [UX] · Low.** The request card offers only «قبول الطلب» (BS:644-646). Rejecting requires opening details.
  **Treatment:** add a secondary «اعتذار» with a reason picker, or a swipe action. Gate on `BOOKING_MANAGE`.
- **F-BZ01-14 · [A11Y] · Medium · NFR.** Several clickable `<div>`s have no button semantics (BS:386, BS:714, BS:840, BS:864, BS:895). Micro text is 9.5–10.5px in `#AA8065` / `#6E6268` on white (BS:531, BS:539, BS:552, BS:461), which fails 4.5:1 contrast at that size.
  **Treatment:** use `InkWell` + `Semantics(button: true)`, a minimum 12sp, and darken the accent text for small labels.

### BZ-02 Add External Booking sheet (dashboard)

- **F-BZ02-1 · [MISSING] · High · FR-C06, FR-BO10.** There is no **channel** field (`WHATSAPP | PHONE | WALK_IN | OTHER`). The title assumes «واتساب أو هاتف» (BS:921).
  **Treatment:** add a 4-chip channel selector, stored as `external_channel` with origin `MANUAL_EXTERNAL`.
- **F-BZ02-2 · [MISSING] · High · FR-B07, FR-C06.** The sheet allows a single service with no units/quantity (BS:926-937). The store hard-codes `units: 1` (PC:1280).
  **Treatment:** allow a service plus quantity, with optional "+ add item" (for example bride + 2 bridesmaids). The server computes the sequential/parallel schedule and allocations.
- **F-BZ02-3 · [CONTRADICTION] · High · FR-BO01/BO02/BO07.** Times are four hard-coded chips (BS:975) and dates are three hard-coded options (BS:967-969). There is no availability or conflict check. The store writes `CONFIRMED` directly (PC:1290).
  **Treatment:** offer slots from the same availability RPC that client booking uses. Use an atomic reservation. On conflict, show a «الموعد اتحجز / بدائل متاحة» state.
- **F-BZ02-4 · [CONTRADICTION] · High · FR-C01, FR-C05, FR-S12.** An empty phone defaults to a fake `"01000000000"` (BS:993). Every manual booking creates a new CRM row with no de-duplication (PC:1313-1327). The client name is mutated with the suffix «(حجز هاتفي/واتساب)» (PC:1271).
  **Treatment:** phone is optional and stored only if provided, with a consent/purpose hint. Match an existing brand customer by phone (search-as-you-type picker). Keep the name clean and show the channel as a badge.
- **F-BZ02-5 · [P1-LEAK] · Medium · FR-BO12.** Each manual booking writes a fee-ledger entry (PC:1298-1312).
  **Treatment:** do not create ledger rows in V1. Commission eligibility is derived server-side behind the flag.
- **F-BZ02-6 · [MISSING] · Medium · FR-B02/B06.** There is no branch picker (the active branch is assumed, BS:991), no location type (branch vs. client home, with zone and travel fee), and no notes field.
  **Treatment:** for owners with more than one branch, show branch at the top. Add an optional "at client's home" toggle with a zone picker. Add a short non-sensitive note.
- **F-BZ02-7 · [UX] · Low.** The field order is service → name → phone → date → time (BS:926-983), while the spec order is name → service/units → time → channel.
  **Treatment:** reorder to the spec. Keep the numbered labels «١. … ٥.» visual style.

### BZ-03 Business Calendar

- **F-BZ03-1 · [CONTRADICTION] · Critical · FR-B05, Design §6.2/6.4.** Capacity is shown as `studioChairs` / `vipRooms` (BS:1153). Free slots say «متاح للحجز ({studioChairs} سعة متوفرة)» (BS:1373). The badge «منع تعارض نشط» (BS:1158) claims a guarantee the UI cannot back.
  **Treatment:** add resource lanes or a resource filter (person/room/chair/studio/aggregate). Free capacity comes from the availability RPC. Remove the claim badge.
- **F-BZ03-2 · [CONTRADICTION] · High · FR-B07, FR-BO09.** Bookings are placed only by matching the start label to a fixed hour list (BS:1044-1054, BS:1313). Duration and end time are ignored, the hours are irregular (02:30, 03:30…), and a collab session's coverage is hard-coded to 10:00 (BS:1315).
  **Treatment:** use a true time grid with blocks spanning `start_at..end_at`, multiple lanes for parallel items, and Cairo-local rendering of UTC times.
- **F-BZ03-3 · [CONTRADICTION] · Medium · FR-C07.** The source filter «منصة / رابط» merges Marketplace and Brand Link (BS:1212). It filters on `source` rather than origin (BS:1088-1089).
  **Treatment:** use filter chips for Marketplace, Brand Link, Manual, Collab, and Blocks. Keep the badges on each card.
- **F-BZ03-4 · [MISSING] · High · NFR.** There are no loading, error, offline, or empty-day states. Only the restricted state exists (BS:1133-1145).
  **Treatment:** add a skeleton, error/retry, offline banner with cached read-only view, and an empty day with the «إضافة حجز خارجي» CTA.
- **F-BZ03-5 · [UX] · Medium.** Cancelled and rejected bookings are hidden (BS:1077), but `EXPIRED` and `NO_SHOW` still occupy slots. There is no toggle to show cancelled bookings.
  **Treatment:** only capacity-holding statuses (CONFIRMED, plus AWAITING_DEPOSIT per hold policy) occupy the grid. Others appear in a dimmed "history" layer.
- **F-BZ03-6 · [MISSING] · Medium · FR-C03.** There is no booking list view (Design §5.5 «قائمة وتقويم») and no date picker beyond the fixed week (BS:1035-1042).
  **Treatment:** add a List/Day/Week toggle and a month date picker.
- **F-BZ03-7 · [UX] · Low.** The primary action «+ خارجي» (BS:1119-1127) is a tiny 11px pill in the app bar.
  **Treatment:** use a FAB «إضافة حجز خارجي» (primary quick action per §5.5). Keep the dark plum pill styling.
- **F-BZ03-8 · [A11Y] · Low.** Week rows (BS:1237) and session banners (BS:1292) are clickable `<div>`s. Status is conveyed partly by colour alone (BS:1255-1259).
  **Treatment:** add semantics and pair colour with a text label or icon.

### BZ-04 Availability / Block Time sheet

- **F-BZ04-1 · [MISSING] · High · FR-B02, Design §6.4.** The sheet can only block one predefined slot on the selected day (BS:1414-1423). There is no editor for weekly working hours (shown as read-only text, BS:1409), date-range exceptions or holidays, all-day closure, or per-resource blocks.
  **Treatment:** build a working-hours editor per branch (weekly), an exceptions list (date range, closed or custom hours), and time blocks with start/end and an optional resource.
- **F-BZ04-2 · [UX] · Medium.** «إلغاء الحجب» removes a block instantly with no confirmation or undo (BS:1360-1366).
  **Treatment:** show an undo snackbar.

### BZ-05 Quick Add from slot

- **F-BZ05-1 · [MISSING] · High · FR-C06.** Same gaps as BZ-02, made worse: there is no channel and no units, and the selects have no labels (BS:1461-1486).
  **Treatment:** reuse one shared «إضافة حجز خارجي» sheet component with the slot pre-filled.
- **F-BZ05-2 · [CONTRADICTION] · Medium · FR-C01.** Fake phone default (BS:1495).
  **Treatment:** same as F-BZ02-4.

### BZ-06 / BZ-07 Services Catalog & Editor

- **F-BZ06-1 · [CONTRADICTION] · Critical · FR-B05, Design §6.2.** The editor saves `maxUnitsPerSlot: 2` (BS:1741). This is a parallel capacity counter, and it is hidden.
  **Treatment:** replace it with **resource consumption rules** per branch service (which resource types and units, sequential/parallel). Remove `maxUnitsPerSlot`.
- **F-BZ06-2 · [CONTRADICTION] · High · FR-B05.** Duration and deposit are saved globally (BS:1737-1738), while only price is per-branch (BS:1731-1736). The service-level `allowsHomeService` toggle (BS:1711-1719) bypasses branch coverage. There is no per-branch availability (on/off).
  **Treatment:** split the screen into a catalog item (name, category, description, media) and a branch-service matrix (enabled, price, duration, deposit rule, location modes, resource rules) for each branch.
- **F-BZ06-3 · [CONTRADICTION] · High · FR-B04.** «إضافة خدمة» and edit are tied to `canEditPricing` (owner only, BS:1526, BS:1576, BS:1626-1629). The separate `services` and `pricing` permissions are conflated.
  **Treatment:** `SERVICES` controls catalog/branch-service edits in the user's branches, and `PRICING` controls price fields only. Show disabled fields with a lock tooltip. Keep the read-only banner visual (BS:1587-1592).
- **F-BZ06-4 · [MISSING] · Medium · FR-B08, FR-BO04.** `instantConfirm: false` is hard-coded (BS:1740). There is no booking-mode choice (instant / request / deposit-required) and no per-service cancellation policy.
  **Treatment:** add a booking-mode selector and a policy reference. Brand defaults live in brand settings.
- **F-BZ06-5 · [UX] · Medium.** A `description` state exists but has no input (BS:1531, BS:1543). Categories are a fixed list of five (BS:1697-1703). There is no archive or deactivate action and no empty state.
  **Treatment:** add a description field, archive/deactivate, and an empty state with «أضيفي أول خدمة».
- **F-BZ06-6 · [MISSING] · Medium · FR-B06.** Home service has no coverage zones or travel fees. Branch data has `homeZones` (T:58), but no screen edits them.
  **Treatment:** add a zones and fees editor under branch settings, and reference it from the service.
- *Keep:* the snapshot note «تُحفظ أسعار الحجوزات السابقة كـ Snapshot ولا تتغير بأثر رجعي» (BS:1646), which matches FR-BO05.

### BZ-08 / BZ-09 More Hub & Bio edit

- **F-BZ08-1 · [MISSING] · High · Design §5.5 Brand Settings, FR-B01.** There is no brand settings section. Missing: brand state (DRAFT/PUBLISHED/PAUSED/RESTRICTED) with publish/pause, slug, WhatsApp number, booking and deposit policy, deposit instructions, cancellation and reschedule policy, verification status. Identity editing covers bio only (BS:1970-1992).
  **Treatment:** add a «إعدادات البراند» entry with sub-pages: Identity (name, logo, cover, bio), Link & sharing, WhatsApp, Booking & deposit policy, Cancellation/reschedule, Verification & trust level, Brand status.
- **F-BZ08-2 · [MISSING] · High · FR-R04.** There is no Reviews entry.
  **Treatment:** add «التقييمات» (list, reply, report, no delete).
- **F-BZ08-3 · [MISSING] · Medium · FR-B04.** There is no activity log entry.
  **Treatment:** add «سجل النشاط» for owners.
- **F-BZ08-4 · [CONTRADICTION] · Medium · FR-B04.** Menu items are not filtered by permission. Managers see «إدارة الاشتراك…» (BS:1862-1874) and «فريق العمل وصلاحيات الفروع» (BS:1910-1925).
  **Treatment:** hide owner-only entries, or show them locked with a "permission denied" explanation.
- **F-BZ08-5 · [P1-LEAK] · Medium · FR-M03/M04.** The label «إدارة الاشتراك والعمولات والترويج» (BS:1869) mentions commission and promotions.
  **Treatment:** rename to «المزايا والمنح» and show grant/plan status only.
- **F-BZ08-6 · [CONTRADICTION] · Low · FR-B01.** Custom-scheme share link via toast (BS:1800-1806).
  **Treatment:** same as F-BZ01-8.
- **F-BZ08-7 · [MISSING] · Medium · FR-B03.** MUA has no "operating location / coverage" entry. The branches entry appears only for Center (BS:1892).
  **Treatment:** add «موقع العمل ومناطق التغطية» for MUA, editing her single logical branch (address or area, hours, zones, travel fees).

### BZ-10 CRM List

- **F-BZ10-1 · [CONTRADICTION] · High · FR-C05, AT-49.** Branch scoping happens on the client, and records without a `branchId` are visible to managers (BS:2006: `c.branchId && …`).
  **Treatment:** manager scope is enforced by RLS: customers related to bookings in the manager's branches only.
- **F-BZ10-2 · [CONTRADICTION] · Medium · FR-BO10.** The source dichotomy is `in_app` vs `whatsapp_manual` (T:158, BS:2071-2076), so walk-in and phone are labelled as WhatsApp («حجوزات واتساب وهاتف», BS:2042).
  **Treatment:** show «عميلة تطبيق» vs «عميلة خارجية (بدون حساب)» plus the channel chip. Keep the badge style.
- **F-BZ10-3 · [MISSING] · Medium · FR-S12.** There is no add/edit customer, no source or consent/purpose indicator, and no erasure or export request entry.
  **Treatment:** add a "+ customer" form (name, optional phone, source, purpose notice) and «طلب حذف بيانات» on the profile.
- **F-BZ10-4 · [UX] · Low.** Notes appear in list cards (BS:2085). There are no loading or error states.
  **Treatment:** show last/next visit only, and add skeleton and error states.
- *Keep:* the privacy subtitle «سجل عملي بسيط خاص بهذا البراند دون مشاركة مع منافسين» (BS:2020) and the empty-state copy (BS:2050-2051).

### BZ-11 CRM Client Detail

- **F-BZ11-1 · [CONTRADICTION] · High · FR-BO07, FR-C06.** «حجز موعد سريع» (BS:2171-2187) creates a confirmed booking immediately, with a hard-coded first service, date «الجمعة ٢٠ نوفمبر» and time «٠٤:٣٠ م». There is no choice, availability check, or confirmation, and it creates a duplicate CRM row (PC:1313).
  **Treatment:** open the shared external-booking sheet pre-filled with this customer.
- **F-BZ11-2 · [CONTRADICTION] · Medium · FR-C04.** The WhatsApp button only shows a toast (BS:2161-2167). It does not open WhatsApp with a prefilled message.
  **Treatment:** use a `wa.me/<E.164>?text=` intent with a template picker (reminder / deposit instructions / location). Never log it as "sent". Keep the copy «دون إرسال آلي».
- **F-BZ11-3 · [CONTRADICTION] · High · FR-C01, FR-C05.** Booking history is matched by phone **or** `clientName.includes(name)` (BS:2119-2123). This risks merging different people, and the history is not branch-scoped for managers.
  **Treatment:** history comes from `customer_id` and the brand only, filtered by the manager's branch scope server-side.
- **F-BZ11-4 · [MISSING] · Medium · FR-C01, FR-S12.** The notes title «ملاحظات تحضيرية خاصة» (BS:2233) has no guardrail against sensitive or medical data, and preference chips are free text (BS:2206-2212).
  **Treatment:** add helper text «لا تكتبي معلومات صحية أو حساسة», a character limit, and an optional soft keyword warning. Phone visibility should depend on `COLLAB_CONTACT_VIEW`-equivalent customer-contact permission (FR-C05).
- **F-BZ11-5 · [MISSING] · Medium · FR-C02, FR-S12.** There is no "linked to app account" state, no edit name/phone, no erasure, and no retention info.
  **Treatment:** add these as profile actions.

### BZ-12 Branches

- **F-BZ12-1 · [CONTRADICTION] · Critical · FR-B05.** The capacity tiles «كراسي تجهيز / جناح خاص» (BS:2355-2363) present chairs and rooms as the capacity engine.
  **Treatment:** show a resources summary that links to resource management.
- **F-BZ12-2 · [CONTRADICTION] · High · §33.3, FR-B02.** The banner «خطة الفروع والاشتراك المتعدد» with «خطة الفروع» → compare plans (BS:2308-2324) suggests multi-branch is a paid feature. Canon says multi-branch is available on Free in V1 (2 free, 5 on Pro beta) and existing branches are never removed.
  **Treatment:** replace with a neutral quota chip «٣ / ٥ فروع» from the effective entitlement. Show an upsell only when the user tries to add beyond the limit, and only as a grant or "coming soon" message while `PAID_SUBSCRIPTIONS` is OFF.
- **F-BZ12-3 · [MISSING] · High · FR-B02, FR-B06.** There is no add-branch or edit-branch flow. Missing: address with map pin, weekly hours, exceptions, home coverage zones and travel fees, branch status, assigned manager. Hours are display text only (BS:2379).
  **Treatment:** add a branch detail/editor screen (see §4).
- **F-BZ12-4 · [CONTRADICTION] · Medium · FR-C05.** Per-branch booking counts filter by `branchId` only, not brand (BS:2329). For locked branches the count is hidden, but the name and address remain visible (acceptable).
  **Treatment:** use server-side aggregates per permitted branch.
- *Keep:* the card layout, the «الفرع النشط» badge (BS:2343-2347), and the «مقيد الصلاحية» lock badge (BS:2348-2352).

### BZ-13 / BZ-14 Team Permissions & Invite

- **F-BZ13-1 · [CONTRADICTION] · Critical · FR-B04, Design RBAC (line 734).** The screen has a single «التعاونات والموديلز» toggle (BS:2425). The collaboration sub-capabilities `COLLAB_CASTING_WRITE`, `COLLAB_AGREEMENT_APPROVE`/`SIGN_COLLABORATION`, `COLLAB_FINANCE_ACK`, and `COLLAB_CONTACT_VIEW` are missing.
  **Treatment:** add a grouped permission matrix (Bookings, Deposits verify, Services, Pricing, Media, Collaborations → 4 sub-toggles). Use a signing-authority warning for `SIGN_COLLABORATION`.
- **F-BZ13-2 · [CONTRADICTION] · Critical · FR-B04 (no self-escalation, server-side, audit).** Any viewer can toggle any permission instantly (BS:2475, PC:1478-1499). There is no owner check, no confirmation, and no audit entry. The route is reachable by managers (App:298, BS:758, BS:2398).
  **Treatment:** owner-only. Managers get a permission-denied screen. Every change goes through an RPC with an activity-log entry and a confirmation sheet listing the changes.
- **F-BZ13-3 · [CONTRADICTION] · High · FR-B04.** «دعوة عضوة» is not owner-gated (BS:2434-2441), so managers could invite managers. The invite defaults `deposits: true` (BS:2533). The branch is fixed to the active branch (BS:2530). The member is added immediately with no pending state (PC:1461-1475).
  **Treatment:** owner-only invite. Use a multi-branch selector. Every permission defaults OFF and must be chosen explicitly. Invitation states are Pending / Accepted / Expired / Revoked, with OTP-verified acceptance by the invitee.
- **F-BZ13-4 · [MISSING] · High · §33.3.** There is no manager quota (Free: Owner + 1, Pro beta: + up to 5) and no over-limit handling.
  **Treatment:** show «١ / ١ مدير» and block new invites when over the limit, with an explanation. Never remove existing members automatically.
- **F-BZ13-5 · [MISSING] · Medium · FR-B04.** There is no remove/revoke member, no edit-branch-scope, and no view of the activity log.
  **Treatment:** member detail screen with revoke and scope edit.
- **F-BZ13-6 · [UX] · Low.** The role title is free text (BS:2507-2513).
  **Treatment:** role is fixed as «مديرة فرع». An optional display title is separate and has no effect on permissions.

### BZ-15 / BZ-16 Portfolio Manage & Upload

- **F-BZ15-1 · [CONTRADICTION] · Critical · FR-B12, AT-08.** «نتج هذا العمل عن تعاون موثّق الحقوق» is a self-declared checkbox, **pre-checked** (BS:2574, BS:2686-2693). The rights acknowledgement is also pre-checked (BS:2573). Collaboration media must be publishable only when the rights snapshot shows every person's consent and the photographer's rights.
  **Treatment:** collab media can only be imported from a session or agreement whose `rights_snapshot` allows portfolio use. Otherwise it is blocked, with the reason shown. The self-declaration checkbox starts unchecked.
- **F-BZ15-2 · [MISSING] · High · FR-B09, FR-B11, FR-B14.** There is no image picker, preview, compression or progress, or failure/retry state. The sheet collects metadata only (BS:2646-2703).
  **Treatment:** add a picker (camera/gallery), client-side compression, upload progress, thumbnail generation, format and size validation errors, and retry.
- **F-BZ15-3 · [CONTRADICTION] · High · FR-B13.** Only one service can be linked (BS:2674-2685) and the branch is auto-set (BS:2716).
  **Treatment:** multi-select services and branches. If a linked service is disabled, show «الخدمة غير متاحة» on the item and disable its booking CTA.
- **F-BZ15-4 · [MISSING] · High · §33.3, FR-B14.** There is no quota indicator (12 Free / 60 Pro beta) and no over-limit state.
  **Treatment:** show a counter chip «١٠ / ١٢ صورة». At the limit, disable add and explain. When a grant expires, existing photos stay.
- **F-BZ15-5 · [MISSING] · Medium · FR-B11.** Items have no hide, delete, or report actions and no rights/license status badge. `rightsApproved` exists in T:88 but is never shown.
  **Treatment:** add an item detail sheet (hide/unhide, delete, re-link, rights status).
- **F-BZ15-6 · [UX] · Medium.** Preview and publish switch the whole app role to client (BS:2624-2627, BS:2722-2724). The subtitle «يظهر فوراً» (BS:2644) ignores processing and moderation.
  **Treatment:** show an in-place preview sheet. After upload the item moves through "processing" to "published" (or "under review").
- **F-BZ15-7 · [MISSING] · Low · FR-B09.** There is no empty state or service/branch filter in the grid (BS:2600). Video is not shown, which is correct for P0.
  **Treatment:** add an empty state and a filter by service/branch. Keep video hidden unless the flag is on.
- *Keep:* the rights rule banner copy (BS:2595-2598).

### BZ-17 Booking detail (business actions; dependency)

- **F-BZ17-1 · [MISSING] · High · FR-BO08, AT-16.** There is no `NO_SHOW`, no dispute, no refund (`REFUND_PENDING`/`REFUNDED`), and no `FAILED_OR_DISPUTED` deposit path. Decline has no reason (CS:3029). The actions are limited to approve/decline/complete/reschedule/cancel (CS:3026-3046).
  **Treatment:** status-driven action sheet: REQUESTED → confirm/reject (reason); AWAITING_DEPOSIT → verify/mark failed or disputed; CONFIRMED → complete/no-show/reschedule/cancel (policy preview); post-event → open dispute; refund pending → mark refunded. Each action is permission-gated and logged.
- **F-BZ17-2 · [CONTRADICTION] · High · FR-BO04.** «تأكيد استلام العربون» shows for any business viewer with no permission check, even when `depositStatus` is `REQUIRED`, i.e. the client has not marked it sent (CS:2984-2990).
  **Treatment:** gate on `DEPOSIT_VERIFY`. Use a confirmation sheet with the amount, an optional reference note, and the copy "verified manually by you" (never "bank verified"). Record verifier and time.
- **F-BZ17-3 · [CONTRADICTION] · High · FR-BO06.** Reschedule overwrites date and time directly (PC:1214-1229) with no atomic new reservation and no failure state.
  **Treatment:** reschedule calls the atomic replacement command, which excludes only the allocations being replaced when validating the new time. On failure the original booking is kept and alternatives are shown.

### SB-01 Subscription & Growth shell

- **F-SB01-1 · [CONTRADICTION] · Critical · FR-M02, PD-21 (`PAID_SUBSCRIPTIONS` OFF).** The whole hub assumes live paid plans: tabs «الباقات» and «العمولات والفواتير» (SG:126-135), and the title «إدارة الاشتراك ونمو الأعمال» (SG:93).
  **Treatment:** while the flag is OFF, ship a single **«المزايا والمنح»** screen: effective entitlement (Free or Grant), limits and usage, grant timeline. Plans, ledger, and promotions tabs are hidden behind their flags.
- **F-SB01-2 · [CONTRADICTION] · High · internal tool leak.** «تعديل الفرضيات» opens a pricing editor in the brand's app (SG:97-103, SG:773-843).
  **Treatment:** remove from the Android app. Test pricing belongs in the Web Admin under owner approval.
- **F-SB01-3 · [MISSING] · Medium · NFR / FR-B04.** There are no loading, error, offline, or no-grant states. Managers can reach the route from the More menu (BS:1863).
  **Treatment:** add the states and an owner-only gate with a permission-denied view.
- *Keep:* the hypothesis disclosure banner style (SG:108-124). Its copy is acceptable if a WTP survey is ever shown.

### SB-02 Overview tab

- **F-SB02-1 · [CONTRADICTION] · Critical · FR-M02, §33.4 (no simulated receipts).** «سجل الفوترة والاشتراك» lists amounts 99 EGP and 1,147 EGP with status `SIMULATED_RECEIPT` labelled «سجل اختباري» (SG:378-406, MD:1713-1737).
  **Treatment:** remove billing history entirely in V1. If needed later, show it only from server-verified Play receipts.
- **F-SB02-2 · [CONTRADICTION] · High · FR-M02.** «إلغاء التجديد» (SG:323-330) and the cancel-renewal dialog (SG:899-907) imply auto-renewing paid plans and trials.
  **Treatment:** remove while the flag is OFF.
- **F-SB02-3 · [CONTRADICTION] · High · prototype-only controls.** The simulators «محاكاة انتهاء الـ ٩٠ يوماً الآن (Flow 9)» (SG:207-215), «استعادة المنحة النشطة (٧٨ يوماً) للمعاينة» (SG:229-235), and the lifecycle simulator (SG:340-375) are not product features.
  **Treatment:** remove. Cover these states with widget tests and debug builds only.
- **F-SB02-4 · [CONTRADICTION] · Medium · §33.5 (trial duration open), FR-M01.** The trial banner «متبقي {trialDaysLeft} يوماً في فترتكِ التجريبية» (SG:285-290) assumes a trial exists. The mock describes «(١٤ يوماً)» (MD:1708).
  **Treatment:** show the trial state only if `trial_expires_at` exists. Never hard-code a duration.
- **F-SB02-5 · [MISSING] · High · §33.3, FR-A17.** The grant card lists `includedTools` strings (SG:186-193). It has no benefit bundle version, numeric limits and usage (portfolio 12/60, branches 2/5, managers 1/5, castings 2/10 per month, insights basic/90-day), or explanation of what is blocked after expiry. The post-expiry copy says data is kept (SG:220-226) but not that only **new over-limit actions** are blocked.
  **Treatment:** build a grant status screen with a limits table (current usage / Free limit / Grant limit), the bundle version, start and expiry in Cairo time, and an «بعد الانتهاء» section. Keep the gradient hero (SG:142-163) and progress bar (SG:173-180).
- **F-SB02-6 · [UX] · Medium.** The `BILLING_PENDING` messaging (SG:292-303) and the «مقارنة الباقات والترقية» CTA (SG:320-322) push upgrade paths that do not exist yet.
  **Treatment:** replace with «الاشتراكات المدفوعة غير متاحة حالياً» informational text, or hide.
- *Keep:* the entitlement-origin separation card (SG:251-282) and its priority logic (grant > trial > paid badges at SG:267-275). Re-order to canon priority: **paid verified > valid grant > free**. The current code checks the grant first (SG:258, SG:267).

### SB-03 Plans tab

- **F-SB03-1 · [CONTRADICTION] · Critical · FR-M01/M02, §33.3–33.5.** Prices are rendered as actual monthly prices («{formatEgp(349)} شهرياً (سعر اختباري)», SG:452-455; Center 749 + 199 per branch, SG:503-508). There are trial CTAs «ابدئي تجربة ١٤ يوماً» (SG:477) and «تجربة باقة السنتر» (SG:526-531), and the pseudo-checkout «طلب ترقية (اختباري)» moves the user into `BILLING_PENDING` (SG:479-486).
  **Treatment:** do not ship in V1. If a WTP survey is approved, use a clearly labelled survey card with no purchase or trial CTA and no hard-coded price.
- **F-SB03-2 · [CONTRADICTION] · High · §33.3, FR-B02, FR-C01.** Pro bullets paywall P0 baseline features: «إدارة فروع مستقلة…» and «صلاحيات دقيقة لمديرات الفروع» (SG:512-519), «منع تعارض أجنحة الـ VIP…» (SG:520-523), and «سجل عميلات (CRM) كامل…» (SG:463-466). Others contradict quotas: «ربط غير محدود» vs 60 (SG:461), and the per-branch fee (SG:507) vs the 2/5 tier model.
  **Treatment:** any future plan comparison uses only the §33.3 matrix rows (quota differences). Multi-branch, RBAC, conflict prevention, and CRM stay in Free.
- **F-SB03-3 · [UX] · Low.** The Free card omits its limits (SG:424-437).
  **Treatment:** list the Free limits explicitly in the limits table on SB-02.

### SB-04 Ledger tab

- **F-SB04-1 · [P1-LEAK] · High · FR-BO12, FR-M03 (`MARKETPLACE_COMMISSION` OFF).** The fee ledger shows take-rate % «({marketplaceTakeRatePct}٪)» (SG:550-553), fee amounts, and disputes (SG:556-613, SG:873-896).
  **Treatment:** hide behind the flag. If it is ever enabled, it must exclude BRAND_SHARE_LINK / MANUAL_EXTERNAL / UNKNOWN / returning (only first acquired MARKETPLACE_DISCOVERY) and never present GMV as platform revenue.
- **F-SB04-2 · [CONTRADICTION] · Medium · FR-BO10.** The explainer and entries rely on «العميلات العائدات» as an origin (SG:550) and the `RETURNING_CLIENT` badge (SG:572). The label «قيمة الخدمة الخارجية» is used for every entry (SG:577).
  **Treatment:** use the canonical origin plus a `customer_relationship` chip, with the label «قيمة الحجز».

### SB-05 Promotions tab

- **F-SB05-1 · [P1-LEAK] · High · FR-M04.** Featured Placement shows a price (SG:633-635) and an activation toggle «تفعيل معاينة الترويج المميز» (SG:668-677) that flips the live `featuredPlacementActive` flag (PC:1586).
  **Treatment:** hide behind the flag. If enabled, use a paid flow via an approved billing channel. Keep the **«مُروَّج»** sponsored label preview (SG:653-655), which is required wherever it appears.
- **F-SB05-2 · [P1-LEAK] · High · FR-M05, FR-S05.** Promoted Casting shows a price (SG:732-734) and a «ترويج الفرصة» toggle (SG:757-763). The trust gate is stated in copy only (SG:726) and never checked.
  **Treatment:** hide behind the flag. When enabled, require the trust level plus a reviewed casting, with a sponsored label and no guarantee claims.
- *Keep:* the honest insights card «نتائج التفاعل الفعلية (بدون وعود أرباح مضمونة)» (SG:682-719), moved to Business Insights (basic in Free).

### SB-06 .. SB-09 Sheets

- **F-SB06-1 · [CONTRADICTION] · High.** The pricing assumptions editor is in the client-facing app (SG:773-843).
  **Treatment:** move to Web Admin.
- **F-SB07-1 · [UX] · Low.** The Play Billing disclosure (SG:851-865) is good content but is only reachable through upgrade paths.
  **Treatment:** keep the copy for a future billing gate. In V1, a short line on the grant screen is enough.
- **F-SB08-1 · [P1-LEAK] · Medium · FR-M03.** The fee dispute sheet (SG:873-896) should be hidden with the ledger.
- **F-SB09-1 · [CONTRADICTION] · Medium · FR-M02.** The cancel-renewal dialog (SG:899-907) should be removed (see F-SB02-2).

### Cross-cutting

- **F-X-1 · [COMMERCE-LEAK] · n/a · FR-SC01.** None found. Neither file contains shop, products, sellers, or checkout. ✔
- **F-X-2 · [CONTRADICTION] · High · deposit enum.** `DepositStatus` (T:39-45) lacks `INSTRUCTIONS_SHOWN`, `FAILED_OR_DISPUTED`, and `REFUNDED`, so the UI cannot express those states.
  **Treatment:** use the full canonical enum in the Flutter model and in `DepositStatusBadge`.
- **F-X-3 · [A11Y] · Medium · NFR.** Many inputs are placeholder-only with no label (BS:1473-1485, BS:2500-2521, BS:2647-2660). Checkboxes are 16px (BS:1717, BS:2691, BS:2700). Text is as small as 9.5px (BS:531).
  **Treatment:** add a visible label for every field, 48dp touch targets, a minimum 12sp, and TalkBack labels for badges.
- **F-X-4 · [MISSING] · Medium · NFR.** Apart from the dashboard, none of these screens implement loading, error, offline, or permission-denied states. Only the branch-restricted view exists, on BZ-01/BZ-03.
  **Treatment:** use one shared state scaffold per screen.

---

## 4. Missing Screens (required by PRD v1.4 / Design v1.6, absent from these files)

Each item was checked against both files and the routes at `App:290-305`.

1. **Brand onboarding wizard (business).** Only a minimal name + district step exists elsewhere (OnboardingAuthScreens.tsx:479-503). Missing: brand type, slug, WhatsApp, first branch or operating location, first service, policies, and publish (DRAFT → PUBLISHED). FR-B01, B03, AT-05.
2. **Brand Settings & Policies.** Identity (name, logo, cover), slug and share link, WhatsApp number, booking mode default, deposit policy and instructions, cancellation and reschedule policy, brand state (DRAFT/PUBLISHED/PAUSED/RESTRICTED) with pause/publish. Design §5.5, FR-B01, FR-B08.
3. **Share Link screen.** App Link preview, copy, Android share sheet, optional QR. FR-B01.
4. **Verification / trust-level status for the business** (read-only status + "what unlocks Collaborations"). A trust gate exists in other files (OnboardingAuthScreens.tsx:1688, CollaborationsBusinessScreens.tsx:98-109) but is not linked from the More hub. FR-S05, FR-S09.
5. **Branch Create / Edit.** Address and map pin, weekly hours, exceptions and holidays, home coverage zones + travel fees, status, assigned manager(s). FR-B02, FR-B06.
6. **MUA Operating Location & Coverage** (single logical branch). FR-B03, FR-B06.
7. **Resources Management.** List and create resources (PERSON/ROOM/CHAIR/STUDIO/AGGREGATE, capacity units, branch), plus per-resource availability exceptions. FR-B05, Design §6.4.
8. **Branch-Service Matrix / Resource Rules.** Per-branch enable, price, duration, deposit rule, location modes, and resource consumption (sequential/parallel). FR-B05, FR-B07.
9. **Working Hours, Exceptions & Time Blocks editor** (range, all-day, per resource). FR-B02, Design §6.4.
10. **Business Bookings List** with filters by status, origin, branch, and date. Design §5.5 «قائمة وتقويم».
11. **Business booking action sheets.** Reject with reason, No-show, Dispute, Refund pending → Refunded, Deposit Failed/Disputed, Expired handling, atomic Reschedule with failure state. FR-BO06, FR-BO08, AT-14, AT-16.
12. **Deposit Verification sheet.** Amount, optional reference note, verifier stamp, "manual verification" wording, mark failed/disputed. FR-BO04, AT-13.
13. **Composite manual booking builder** (multi-item / units / sequential-parallel), plus a **conflict / alternatives** state. FR-B07, FR-BO01, AT-09.
14. **Reviews Management.** Verified reviews list, reply, report, no delete. FR-R04, AT-38.
15. **Team Member Detail.** Collaboration sub-permission matrix, branch scope edit, revoke; **Invitation status** list (Pending/Accepted/Expired/Revoked); **manager quota / over-limit** state. FR-B04, §33.3.
16. **Activity Log** (brand-level audit of permission, price, deposit, and booking actions). FR-B04, Design §22.
17. **Permission-Denied states** for managers per module: Team, Plans, Settings, Pricing, Collaborations, Deposits. NFR, FR-B04.
18. **Promotional Grant Status / Entitlements screen.** Benefit bundle version, limits vs. usage, start/expiry, post-expiry behaviour, no charge. FR-A16, FR-A17, §33.3. (Partly covered by SB-02, which mixes in simulators and paid states.)
19. **Over-limit / quota-reached states** for portfolio (12), branches (2), managers (1), and castings per month (2): keep existing data, block only new over-limit actions. §33.3, Design §39.3.
20. **CRM: Add/Edit Customer, Consent/Purpose notice, Erasure/Export request, Link-to-account (proof of contact ownership)**, plus a `customer_relationship` indicator. FR-C01, FR-C02, FR-S12, AT-34.
21. **Business Insights** (basic in Free, 90-day in Pro beta), with Marketplace / Brand Link / Manual split and no GMV-as-revenue. FR-C07, §33.3.
22. **Portfolio Item Detail/Edit** (hide, delete, re-link services and branches, rights status, report), plus **upload processing / failure** states. FR-B11, FR-B13, FR-B14.

---

## 5. Visual Identity Notes Worth Preserving

- **Palette tokens** (used consistently): deep plum `#2B2028` (hero/primary, BS:116, BS:328), rose-gold accent `#AA8065` (BS:119, BS:137), ivory background `#F7F3EF` (BS:2014), nude surfaces `#F4ECE5` / `#EDE5E0` (BS:456, BS:495), hairline border `#DFD2CB`, ink `#262124`, muted `#6E6268`, success `#2C6650` / `#E9F3EE` (BS:542, BS:849), warning amber `#94601E` / `#FAF1E4` (BS:661), danger `#9B3737` / `#FAEDED` (BS:1353), dusty rose `#8D545A` / `#B88489` (BS:482, BS:792). Map these to Flutter `ColorScheme` + `ThemeExtension`. Darken the accent for small text (see F-BZ01-14).
- **Dark hero card** with grain and light-bloom overlays, 24px radius, soft plum shadow (BS:328-329; SG:142-143). Use it for the daily hero and the grant hero.
- **Editorial serif headings** (`font-editorial`, BS:336, BS:398, SG:150) paired with a sans body. Pick an Arabic display face for parity.
- **Sparkle micro-accent** in eyebrows (BS:333, BS:396 with `animated`). Keep it subtle and respect reduced-motion.
- **Grant progress bar**: thin 6px track with accent fill (BS:423-430, SG:173-180).
- **Quick-action tiles**: 2-column, icon in a tinted 36px rounded square plus title and subtitle, with a full-width dark tile for the hero action (BS:447-521).
- **Counter tiles**: 4-up stat strip with a tabular-number value and a coloured caption (BS:525-554). Keep the visual and fix the semantics (F-BZ01-2).
- **Branch switcher strip**: dark band with pill chips and lock icons (BS:116-148). Reuse it as the scoped branch switcher.
- **Calendar day strip**: 66px day cells with count caption (BS:1173-1205). Colour-coded booking blocks by source: manual = nude `#F7F3EF`, marketplace = plum tint, collab = rose-gold border-right 4px (BS:1293, BS:1333-1337), blocked = danger tint (BS:1353).
- **Status / origin badges** (`BookingStatusBadge`, `BookingOriginBadge`, `PromotionalGrantStatusBadge`, `EntitlementOriginBadge`) as compact pills (BS:632-635; SG:161, SG:267-275). Rebuild them against the canonical enums.
- **Restricted-access view** pattern with primary/secondary actions (BS:302-313). Reuse it as the generic permission-denied template.
- **Bottom sheets** with title + explanatory subtitle (BS:918-923, BS:1642-1647). The pattern of short honest microcopy («يُحدث التقويم الموحّد فوراً دون إلزام العميلة بحساب منصة…») fits the trust tone.
- **Honest-copy blocks** to keep: the no-auto-charge grant copy (BS:410-413, BS:432-434, SG:198-204), the rights rule banner (BS:2595-2598), the snapshot note (BS:1646), the manual-WhatsApp wording (BS:2164), and the "no guaranteed earnings" insights note (SG:715-718).
- **RTL details done right**: `ChevronLeft` used as "forward" (BS:519), `dir="ltr"` on phone inputs (BS:953, BS:1481, BS:2139), and Arabic-Indic numerals in labels with `tabular-nums`.
