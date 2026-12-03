# Figma Make Prototype Review — Client/Guest Screens + Onboarding/Auth/Shared Screens

> Senior UX/product review. **No application code.** This is an inventory plus a gap analysis against the canonical specs.

## 1. Header

| Item | Value |
|---|---|
| Scope | Client (including Guest) discovery, brand profile, booking, saves, bookings, booking detail. Shared onboarding/auth (all 4 roles), account hub, notifications, safety, moderation/appeals, privacy and consents, help, account recovery, restricted routes, global sheets (role switcher, trust badges, report, live selfie). |
| Primary sources reviewed (read in full) | `docs/design/figma-make-source/src/components/screens/ClientScreens.tsx` (3,232 lines), `docs/design/figma-make-source/src/components/screens/OnboardingAuthScreens.tsx` (2,504 lines) |
| Supporting sources (targeted reads) | `src/App.tsx` (routing, bottom nav, Android back), `src/store/PrototypeContext.tsx` (auth return, booking engine, rebook, deposit, review, role switch), `src/types/prototype.ts` (enums), `src/components/ui/DesignSystem.tsx` (badges, chip/button sizes), `src/data/mockData.ts` (deposit copy, promoted flag) |
| Canonical specs | `docs/Beauty_Marketplace_PRD_v1.4_IMPLEMENTATION_READY.md` (FR IDs, §7.2 enums, §18 AT) and `docs/Beauty_Services_Marketplace_Design_v1.6_CANONICAL_ADMIN.md` (command registry §13, `user_saves`, deep links) |
| File path shorthand | `CS` = `ClientScreens.tsx`, `OA` = `OnboardingAuthScreens.tsx`, `APP` = `App.tsx`, `CTX` = `PrototypeContext.tsx`, `TY` = `types/prototype.ts`, `DS` = `ui/DesignSystem.tsx`, `MD` = `data/mockData.ts` |

**Version drift.** The prototype labels itself "PRD v1.3 / System Design v1.5" (`APP:619`, `APP:798`). The in-app screen index even says "PRD v1.1 & Design v1.3" (`OA:2240`, `OA:2472`). The canonical baseline is **PRD v1.4 / Design v1.6**. The drift that matters most for these screens:

- `booking_origin` still contains the deprecated `RETURNING_CLIENT`, and the app sets the origin itself (`TY:15-19`, `CS:2045-2048`).
- `deposit_status` has 5 of the 8 canonical values. `INSTRUCTIONS_SHOWN`, `FAILED_OR_DISPUTED` and `REFUNDED` are missing (`TY:39-44`).
- Brands have no `DRAFT/PUBLISHED/PAUSED/RESTRICTED` state (`TY:175-197`), so discovery cannot filter by publish state.
- There is no `execution_mode` (SEQUENTIAL/PARALLEL) and no `customer_relationship`.
- There is no dispute, client completion confirmation, or review eligibility window.
- Several P1 items appear live: Featured/«مُروَّج», Collections, weekly digest, follow-style alerts, and commission wording.

Severity scale: **Critical** means it violates a P0 security, privacy or integrity rule and must not ship. **High** means a canonical rule is broken or a core state is missing. **Medium** means drift or a UX risk. **Low** means polish.

---

## 2. Screen Inventory

### 2.1 Client / Guest (`ClientScreens.tsx`)

| Screen ID | Component (file:line) | Role(s) | Purpose | Key UI elements & CTAs | States covered | Mapped FR IDs |
|---|---|---|---|---|---|---|
| CL-01 | `ClientHomeScreen` CS:102-800 | Guest, Client | Portfolio-led discovery home | AppBar with wordmark, role badge and bell (CS:184-190); Guest banner «تصفحي الإطلالات والأسعار بحرية…» (CS:204-211); Cairo/Alex area chips + «بحث وفلاتر متقدمة» (CS:214-238); magazine hero «اكتشفي إطلالتكِ واحجزي بثقة» with «شوفي إطلالة الغلاف»/«كل الإطلالات» (CS:241-306); CMS campaign banners (CS:309-333); rebook card «احجزي مرة تانية» (CS:336-367); arch category rail «بأي مناسبة نحتفل؟» (CS:370-400); Collections rail (CS:403-432); asymmetric Trending grid with save + price pill (CS:435-518); Bridal strip (CS:521-570); Evening strip (CS:573-614); Artists rail with heart, «مُروَّج», rating, phone badge (CS:617-688); Centers list (CS:691-732) | normal; Guest vs Client variant; per-section empty (CS:438-444) | FR-D01, FR-D02, FR-D06, FR-D08, FR-D09, FR-D11(P1), FR-RT01, FR-RT03, FR-A13 |
| CL-02 | Home system states CS:133-145, 192, 194-200 | Guest, Client | Shared UI states | `LoadingSkeletonView`, `ErrorStateView` retry, `AuthExpiredStateView` → OTP, `OfflineNetworkBanner`, `EmptyStateView` «لا توجد براندات في هذه المنطقة حالياً» | loading, error, auth_expired, offline, empty | NFR-08, NFR-13 |
| CL-03 | Editorial Collection sheet CS:737-797 | Guest, Client | Curated look set | 2-column grid of looks with price or «عرض الخدمات»; «استكشفي كل متخصصات «…»» | open/closed | FR-D11 (P1), FR-A13 |
| CL-04 | `PortfolioDetailScreen` — linked service state CS:803-1045, 1117-1139 | Guest, Client | Look → service → branch → booking | Immersive hero, back «رجوع», save/share/report (CS:849-918); caption + brand card «شوفي ملفها» (CS:922-976); branch chips «الفرع المرتبط بالسعر والتوافر» (CS:979-995); linked service card «احجزي موعدك لهذه الخدمة» (CS:998-1045); «أعمال أخرى من …» (CS:1077-1113); sticky bar «احجزي موعدك» (CS:1117-1139) | linked + active service; multi-branch | FR-D05, FR-D08, FR-D09, FR-B13, FR-S08 |
| CL-05 | `PortfolioDetailScreen` — unlinked fallback CS:1046-1074, 1140-1153 | Guest, Client | Neutral CTA when no bookable service | «عمل تحريري غير مرتبط بخدمة منفردة», «عرض الخدمات» (outline) | unlinked/inactive service | FR-D10, FR-B13 |
| CL-06 | `ClientExploreScreen` — Looks mode CS:1160-1358 | Guest, Client | Arabic-normalized visual search | `SearchField` + filter button with count (CS:1247-1252); Looks/Brands segmented tabs (CS:1254-1261); category chips (CS:1275-1289); 2-column look grid (CS:1306-1357) | normal, empty with reset (CS:1292-1304), loading/error (CS:1239-1240), offline (CS:1245) | FR-D01, FR-D06, FR-D09 |
| CL-07 | `ClientExploreScreen` — Brands mode CS:1263-1273, 1360-1456 | Guest, Client | Brand results | Type tabs (all/MUA/center); brand card with heart, «مُروَّج», type pill, «متاح بالمنزل/الفندق», 2 service price chips, «عرض الأعمال والحجز» | normal, empty with reset (CS:1360-1373) | FR-D01, FR-D02, FR-D06 |
| CL-08 | Explore filter sheet CS:1459-1528 | Guest, Client | Filters | Area chips; home-service toggle «خدمة في عنوان العميلة / الفندق»; max-price slider; «تطبيق الفلاتر (n براند)»; subtitle «التوافر الزمني الدقيق يُفحص لحظياً داخل خطوة الحجز» | open | FR-D06 |
| CL-09 | `BrandProfileScreen` — header + Services tab CS:1534-1738, 1865-1883 | Guest, Client | In-app brand mini-site | Cover, avatar, name, rating «(n تقييم خدمة موثق)» (CS:1571-1626); bio + phone badge + «مساحة البراند المستقلة — بدون إعلانات منافسين» (CS:1630-1640); branch selector with address/hours (CS:1643-1668); tabs (CS:1671-1680); service cards with branch price/duration, deposit chip, home chip, «احجزي موعدك» (CS:1682-1738); sticky «احجزي موعدك الآن» (CS:1865-1883) | multi/single branch | FR-D03, FR-D04, FR-D05, FR-B05, FR-B06, FR-B08 |
| CL-10 | Brand Portfolio tab CS:1740-1766 | Guest, Client | Brand works grid | Hero tile + 2-column grid → portfolio detail | normal (no empty state) | FR-D03, FR-D09 |
| CL-11 | Brand Reviews tab CS:1768-1820 | Guest, Client | Service reviews | Policy banner «تُقبل التقييمات فقط من الحجوزات المكتملة فعلياً عبر التطبيق…»; review cards with «حجز موثق», flag, «رد البراند» | normal (no empty or low-sample state) | FR-R01, FR-R02, FR-R04, FR-R06 |
| CL-12 | Brand Branches tab + WhatsApp inquiry CS:1822-1861 | Guest, Client | Branch list, home zones, WhatsApp | Branch cards, «يدعم الانتقال لعنوان العميلة في: …», «فتح واتساب للاستفسار» (toast only) | normal | FR-B02, FR-B06, FR-C04, FR-N04 |
| CL-13 | Brand share sheet CS:1903-1933 | Guest, Client | Share link | `app://beautystudio.eg/brand/{slug}` + «نسخ»; install-redirect explanation | open | FR-D07, FR-N05 |
| CL-14 | `PortfolioLightbox` CS:1885-1901 | Guest, Client | Full-screen look with book CTA | Wired, but **never opened**: `setLightboxItem` is only ever called with `null` (CS:1558, 1892) | dead code | FR-D08 |
| CL-15 | `ClientBookingWizardScreen` Step 1 — services & persons CS:1939-2181 | Guest, Client | Multi-service/multi-person cart | AppBar «حجز موعد — …» «الخطوة n من ٣» (CS:2054-2061); 3-segment stepper (CS:2084-2103); branch chips (CS:2108-2122); service cards with −/+ quantity «المدة للفرد … (حد أقصى n)» (CS:2124-2176); «متابعة لاختيار المكان والموعد (subtotal)» | step 1 | FR-B07, FR-D05, FR-B05 |
| CL-16 | Wizard Step 2 — location & time CS:2183-2315 | Guest, Client | Location, zone fee, address, date, slot | In-branch vs «في عنوانكِ / الفندق» (disabled if a service disallows it) (CS:2187-2222); zone select with fee + address input (CS:2224-2255); date pills (CS:2259-2281); slot grid with busy strikethrough «المواعيد المتاحة حسب سعة الموارد (n دقيقة إجمالية)» (CS:2283-2304) | home disabled; busy slot; address validation (CS:2309) | FR-B06, FR-B07, FR-S11, FR-D06 |
| CL-17 | Wizard Step 3 — review & policy (Client) CS:2317-2424 | Client | Summary, deposit, policy, submit | Line items × units, travel fee, «الإجمالي المستحق» (CS:2329-2367); deposit + external-payment notice + policy snapshot (CS:2370-2386); notes (CS:2388-2399); «تأكيد وإرسال طلب الحجز» (CS:2413-2422) | normal | FR-B08, FR-BO04, FR-BO05 |
| CL-18 | Wizard Step 3 — Guest gate + post-OTP re-verify banner CS:2319-2327, 2401-2411 | Guest → Client | Booking-time sign-in | «سجّلي برقم هاتفكِ لتأكيد هذا الحجز» saves draft → OTP; on return, green banner «تم توثيق حسابكِ وإعادة التحقق الذري من إتاحة الموعد والسعر بنجاح» | guest; returned-after-OTP | §4.1, FR-D07, FR-BO11 |
| CL-19 | Wizard — Rebook mode CS:1962-1964, 2045-2048, 2054-2056, 2064-2081 | Client | Rebook from previous booking | Title «إعادة حجز — …»; banner «إعادة حجز من الموعد السابق (code)» + pill «عميلة عائدة • ٠٪ عمولة» + recalculation copy | rebook | FR-RT01, FR-BO10, FR-BO11 |
| CL-20 | `BookingSuccessScreen` CS:2431-2482 | Client | Post-submit confirmation | Check icon, «رقم الحجز», «تم تسجيل طلب حجزكِ بنجاح», status + deposit badges, total; «عرض تفاصيل الحجز وتعليمات العربون», «الذهاب إلى «حجوزاتي»» | REQUESTED / AWAITING_DEPOSIT / CONFIRMED (via badge) | FR-BO04, FR-N02 |
| CL-21 | `ClientFavoritesScreen` — Guest gate CS:2503-2515 | Guest | Sign-in prompt | «سجّلي الدخول لحفظ إطلالاتكِ وبرانداتكِ المفضلة» → «تسجيل الدخول برقم الهاتف» | guest | FR-D07, FR-RT03 |
| CL-22 | Saves — Looks / Artists / Centers tabs CS:2530-2689 | Client | Saved looks and brands | Chips with counts (CS:2537-2556); look cards with «احجزي الخدمة»/«عرض الخدمات» (CS:2565-2626); brand cards with heart + «احجزي موعداً» (CS:2639-2687) | per-tab empty states (CS:2560-2563, 2630-2637) | FR-RT03, FR-D08, FR-D10 |
| CL-23 | Saves — «شاهدتِ مؤخراً» tab CS:2690-2762 | Client | Recently viewed | Looks grid + brands list | empty (CS:2692-2696) | (not in canonical FR; retention helper) |
| CL-24 | `ClientBookingsListScreen` — Guest gate CS:2775-2786 | Guest | Sign-in prompt | «لا توجد حجوزات للزائرة بعد» → «تسجيل الدخول» | guest | §4.1 |
| CL-25 | Bookings list — Upcoming / Past CS:2789-2876 | Client | Track bookings | Segmented «القادمة والنشطة»/«المكتملة والسابقة» (CS:2802-2809); booking card with code, status badge, items, date, total; past-card rebook «احجزي مرة تانية» (CS:2852-2869) | upcoming, past, empty (CS:2811-2815) | FR-N02, FR-RT01 |
| CL-26 | `BookingDetailScreen` — Client view CS:2880-3117 | Client | Booking state, deposit, actions | Status + deposit badges (CS:2922-2927); party/branch/time/location (CS:2936-2952); external deposit card + «تم إرسال العربون خارجياً» (CS:2956-2982); snapshot items + policy (CS:2994-3018); «إعادة جدولة الموعد»/«إلغاء الحجز» (CS:3065-3074); «إضافة تقييم خدمة موثق» (CS:3076-3083); review submitted note (CS:3084-3089); rebook card (CS:3091-3114) | REQUESTED / AWAITING_DEPOSIT / CONFIRMED / COMPLETED / cancelled / REJECTED | FR-BO04, FR-BO05, FR-BO06, FR-B08, FR-R02, FR-RT01 |
| CL-27 | `BookingDetailScreen` — Business view (shared component) CS:2900, 2926, 2929-2934, 2984-2990, 3021-3062 | MUA, Center | Business actions on the same screen | Origin badge; manual-booking note; «تأكيد استلام العربون يدوياً وتثبيت الحجز»; approve/decline; complete; reschedule/cancel; «تذكير يدوي عبر واتساب برسالة جاهزة» | REQUESTED, CONFIRMED | FR-BO04, FR-BO07, FR-BO08, FR-C04 (out of client scope; listed because it shares the component) |
| CL-28 | Reschedule sheet CS:3120-3165 | Client, Business | Pick new date/time | Date select, 3 time chips, «تأكيد الموعد الجديد»; subtitle «يبقى موعدك الأصلي محفوظاً حتى يتم تأكيد توفر الموعد الجديد» | open | FR-BO06 |
| CL-29 | Cancel sheet CS:3168-3192 | Client, Business | Confirm cancel against policy | Policy snapshot box; «الاحتفاظ بالموعد» / «تأكيد الإلغاء» | open | FR-B08, FR-BO08 |
| CL-30 | Service review sheet CS:3195-3229 | Client | Submit service review | 5 large stars, textarea, «نشر التقييم الموثق» | open | FR-R02, FR-R03 |

### 2.2 Onboarding / Auth / Shared (`OnboardingAuthScreens.tsx`)

| Screen ID | Component (file:line) | Role(s) | Purpose | Key UI elements & CTAs | States covered | Mapped FR IDs |
|---|---|---|---|---|---|---|
| AU-01 | Splash OA:89-138 | All | Brand intro | Arch "vanity mirror" photo with double arch rings + sparkles, foil wordmark, «حيث يلتقي جمالكِ بلمسة المحترفين», ornament, «ابدئي الرحلة» | single | NFR-08 |
| AU-02 | Welcome OA:141-214 | All | Entry: register or browse as guest | Hero with floating arch collage; «اختاري نوع التجربة أو سجّلي الدخول»; «استكشفي الخدمات كضيفة بدون تسجيل»; «حساب واحد لكل أدواركِ…» | single | §4.1, §3.2 |
| AU-03 | Role selection OA:217-310 | All | Pick role path | 4 role cards (Client, MUA, Center, Model «للبالغين ١٨+ فقط»); each has «دخول التجربة الجاهزة» (demo bypass) and «تسجيل جديد (OTP)» | single | §3.1, §3.2, §4.2, §4.3 |
| AU-04 | Phone entry (OTP step 1) OA:312-371 | All, Guest-at-booking | Egyptian phone input | Booking-context card «محفوظ في سياق حجزكِ الحالي…» (OA:331-339); +20 prefix + tel input; «إرسال رمز التحقق (OTP)» | normal; with booking context | §4.1, FR-BO11, NFR-07 |
| AU-05 | OTP code (OTP step 2) OA:372-415 | All | Verify code | 4 single-digit boxes (OA:386-402); «تأكيد الرمز والمتابعة»; «تعديل رقم الهاتف أو إعادة الإرسال خلال ٠٠:٤٥» | normal only | NFR-07 |
| AU-06 | Profile setup — Client OA:430-449 | Client | Minimal name | «الاسم الكامل», «حفظ ومتابعة» | normal | §4.1 step 3, NFR-04 |
| AU-07 | Profile setup — MUA / Beauty Center OA:451-505 | MUA, Center | Brand basics | Copy about publish vs directory access (OA:458-461); logo/cover row «تغيير» (OA:464-477); brand name; district; «إنشاء ملف البراند والمتابعة» | normal | §4.2, FR-B01, FR-CL01, FR-S05 |
| AU-08 | Profile setup — Model OA:507-614 | Model | Minimal model profile | No-ID/no-selfie copy (OA:514-516); reference photo row (static) (OA:519-533); name; DOB «(١٨+)»; hijab preference; optional email; 18+ + terms checkbox; «حفظ ملف الموديل واستعراض الفرص» | normal | §4.3, FR-S01, FR-S02, FR-S03 |
| AU-09 | Notification permission education OA:620-668 | All | Pre-permission education | 3 benefit rows; «تفعيل الإشعارات وبدء الاستخدام»; «ليس الآن، سأعتمد على صندوق الإشعارات الداخلي» | single | FR-N01, FR-RT07 |
| AU-10 | `SharedAccountScreen` (Account tab) OA:671-981 | Guest, Client, MUA, Center, Model | Account hub | Identity card with role pill + trust badges (OA:703-764); Guest «تسجيل الدخول برقم الهاتف» (OA:750-753); «تبديل التجربة (حساب متعدد الأدوار)» (OA:755-763); early selfie card for Model (OA:767-781); rows: notifications, recovery, safety, privacy, help (OA:784-876) | guest vs signed-in; per role | §3.2, §4.1 step 4, FR-N01, FR-S08 |
| AU-11 | Account — prototype-only rows + "security demo" panel OA:878-914, 918-977 | All | Prototype tooling | Design System row, screen index row, «محاكاة فتح رابط ملف موديل خاص…», untrusted-brand toggle, «العودة لشاشة الترحيب الرئيسية» | — | (none; remove) |
| AU-12 | `NotificationsInboxScreen` OA:984-1042 | Client (Guest falls back to client), all roles | In-app inbox | «تحديد الكل كمقروء»; unread dot + border; tap routes to booking, agreement or casting | unread/read only | FR-N01, FR-N02, FR-N03 |
| AU-13 | `SafetyCenterScreen` OA:1045-1119 | All | Trust & safety info + report | Dark card → moderation center (OA:1056-1068); 4 "non-negotiable" V1 rules (OA:1070-1094); badge legend (OA:1096-1106); «الإبلاغ عن مخالفة سلامة أو موقع غير مهني» | single | FR-S01, FR-S03, FR-S06, FR-CL11, FR-S08 |
| AU-14 | `ModerationAndAppealsScreen` — Reports tab OA:1122-1225 | All | My reports + status | Info banner; report cards (reference, status pill قيد المراجعة / تم تقييد الإعلان وقائياً / تم الفصل); «محاكاة قرار الإدارة…» buttons | SUBMITTED, RESTRICTED, RESOLVED | FR-S08, FR-CL22, FR-A01, FR-A02 |
| AU-15 | Moderation — Account standing & appeal tab OA:1226-1307 | All | Standing + appeal | Standing chips (self-selectable in prototype); restricted/suspended explanations; appeal textarea «إرسال طلب المراجعة والالتماس»; success «#APL-512» | GOOD_STANDING, RESTRICTED_COLLAB, SUSPENDED, appeal submitted | FR-S08, FR-A02 |
| AU-16 | `PrivacyAndConsentsScreen` (privacy + preference center) OA:1314-1501 | All | Transactional vs marketing, quiet hours, cap, analytics | «تنبيهات المواعيد والعقود والسلامة (أساسية)» locked ON (OA:1328-1351); opt-in marketing toggles + «إيقاف كل التسويق» (OA:1354-1414); quiet hours + weekly cap 1/2/3 (OA:1417-1450); sensitive data copy (OA:1454-1467); analytics toggle (OA:1469-1489); «تحديث رقم الهاتف أو استرداد ملكية البراند» | single | FR-RT07, FR-N01, NFR-15, NFR-16 |
| AU-17 | `HelpAndSupportScreen` OA:1504-1563 | All | FAQ + support ticket | 3 FAQ cards; textarea + «إرسال طلب الدعم» (toast «#SUP-309») | normal; disabled < 4 chars | FR-BO04, FR-S08 |
| AU-18 | `AccountRecoveryScreen` OA:1565-1638 | All (copy is brand-owner oriented) | Phone change + brand ownership recovery | New phone input + «إرسال رمز OTP وتحديث الرقم» (OA:1578-1607); «بدء طلب استرداد ملكية محمي» → «#REC-204» (OA:1610-1634) | normal; submitted | §4.1 step 4, FR-A06, FR-A19 |
| AU-19 | `RestrictedRouteScreen` — `client_to_model` OA:1651-1665 | Guest, Client | Block model/casting links | «ملفات الموديلز والـ Casting مخصصة للمهنيين المصرح لهم فقط»; «العودة لتصفح خدمات التجميل»; «تبديل الدور (للمستخدمين المصرح لهم)» | single | FR-CL02, FR-N06, §3.3 |
| AU-20 | `RestrictedRouteScreen` — `unauthorized_branch` OA:1667-1683 | Center staff | Branch scope denial | Explanation; «التبديل لصلاحية المالكة (Owner)» | single | FR-B04, §3.3 |
| AU-21 | `RestrictedRouteScreen` — `untrusted_business` OA:1686-1708 | MUA, Center | Directory trust gate | 4-item checklist; «استيفاء المتطلبات وتفعيل الصلاحية الآن (تجريبي)» | single | FR-CL01, FR-S05 |
| AU-22 | Role switcher sheet OA:1756-1789 | All | Switch experience | 5 role rows with demo personas; current-role check | open | §3.2 |
| AU-23 | Trust badge explanation sheet OA:1792-1829 | All | Honest badge meaning | phone / photo (with "not government ID or proof of age" warning) / pro_access explanations | 3 variants | FR-S03, FR-V06, FR-R06 |
| AU-24 | Report sheet OA:1832-1900 | All | Report target | 4 radio reasons, optional details, «إرسال البلاغ ومتابعة حالة المراجعة» → moderation center | open | FR-S08, FR-CL22, FR-A01 |
| AU-25 | Live selfie — instructions & consent OA:1903-1978 | Model | Explain, then consent | Privacy bullets; consent checkbox; «بدء فحص الحيوية وفتح الكاميرا» | consent unchecked disables CTA | FR-V01, FR-V02, FR-V03, §4.3 step 4 |
| AU-26 | Live selfie — camera OA:1980-2019 | Model | Capture | Oval dashed frame; «التقاط وإرسال للمطابقة الآمنة»; failure demo button | single | FR-V01, FR-V05 |
| AU-27 | Live selfie — processing OA:2021-2031 | Model | Server check | Spinner «جاري التحقق الآمن عبر الخادم...» | single | FR-V01 |
| AU-28 | Live selfie — failed OA:2033-2067 | Model | Guidance + retry | Tips; «إعادة المحاولة الآن»; «طلب مراجعة استثنائية…» | failed | §4.3 step 5, FR-V07 |
| AU-29 | Live selfie — manual review requested OA:2069-2090 | Model | Pending tech review | «تم تسجيل طلب الدعم التقني للتحقق» | single | FR-V07 |
| AU-30 | Live selfie — success OA:2092-2115 | Model | Photo Verified | «تم التحقق من الصورة بنجاح» + "not government ID / proof of age" caveat; «متابعة وتأكيد الاتفاق» | single | FR-S03, FR-V06 |
| AU-31 | Design System sheet OA:2124-2234 | Prototype | Tokens + UI state simulator | Palette, typography, buttons, badges, 6 UI-state chips | — | (prototype-only) |
| AU-32 | Screen index & change-log sheet OA:2237-2501 | Prototype | Navigation index | 11 sections + v1.1/v1.3 change log | — | (prototype-only) |

**Totals:** 30 Client rows (CL-01..CL-30) + 32 Onboarding/Auth/Shared rows (AU-01..AU-32) = **62 inventoried screens, states and sheets**. 12 of these are exported React screens/components in the two files plus one global overlay component.

Related shell elements in `App.tsx` (not inventoried as screens):
- Client/Guest bottom nav «اكتشفي / بحث / حجوزاتي / المحفوظات / حسابي» (`APP:153-161`).
- Route guard that sends Guest/Client to AU-19 for model routes (`APP:306-315`).
- Android back handling (`APP:391-400`).

---

## 3. Per-screen Findings

Tags: [CONTRADICTION] violates a canonical rule · [MISSING] required element or state absent · [P1-LEAK] P1 feature shown as live · [COMMERCE-LEAK] · [UX] · [A11Y].
"Treatment" means what the Flutter build must do: what to keep visually, what to change functionally.

### 3.0 Cross-cutting (apply to every screen below)

| # | Tag / Severity | Finding & evidence | Rule | Required Flutter treatment |
|---|---|---|---|---|
| X-1 | [CONTRADICTION] Critical | Role switching is UI-only. `switchRole` sets the role with no membership check (`CTX:680-692`). The switcher always lists all 5 roles with demo personas (`OA:1745-1751`, `OA:1769`). `authorizedRoles` is pre-seeded with every role (`CTX:529-534`). | Rule 16, §3.2, FR-A24 | Keep the sheet's visual design. Populate rows **only** from server-side memberships (`client`, `brand_members` per brand/branch, `model_profile`). Every route and command re-checks scope server-side. Switching must never grant privileges. Add an "Add a professional role" entry that starts the relevant onboarding instead of switching. |
| X-2 | [CONTRADICTION] High | `booking_origin` enum includes the deprecated `RETURNING_CLIENT` and lacks `UNKNOWN` (`TY:15-19`, `DS:573-576`). `deposit_status` lacks `INSTRUCTIONS_SHOWN`, `FAILED_OR_DISPUTED`, `REFUNDED` (`TY:39-44`, `DS:434-444`). | Rule 6, §7.2 | Generate enums from the canonical dictionary. Add Arabic labels and badge styles for the 3 missing deposit states. Drop `RETURNING_CLIENT`. Show `customer_relationship` only to authorized business viewers. |
| X-3 | [MISSING] High | `Brand` has no publish state (`TY:175-197`). Discovery lists every brand (`CS:168-170`, `CS:1186-1218`). | Rule 15, FR-B01 | Public discovery reads a server projection that includes only `PUBLISHED`. Deep links to `PAUSED`/`RESTRICTED`/`DRAFT` brands show a "not available" landing page. |
| X-4 | [A11Y] Medium | Touch targets under 48dp: `FilterChip` 36px (`DS:356`), `SegmentedTabs` 38px (`DS:379`), `Button sm` 40px (`DS:171`), bookmark/heart 32–36px (`CS:488`, `CS:1331`, `CS:638`), quantity steppers 32px (`CS:2157`, `CS:2167`). Text down to 10–10.5px across badges (e.g. `CS:419`, `CS:497`, `CS:1338`). Bronze `#AA8065` used for small text on white/ivory (e.g. `CS:559`, `CS:1002`), roughly 3.3:1, which fails AA for small text. | Rule 22, NFR-08 | Keep the visual size of chips and icons, but wrap them in a ≥48dp hit area. Minimum body text is 12sp and badge text 11sp, honoring system font scale. Use the darker bronze for text (or reserve bronze for large text and icons only). Add Semantics labels to all icon buttons; several are missing (`CS:1325-1336`, `CS:1391-1399`, `CS:2664-2670`). Clickable `div`s (`CS:470`, `CS:536`, `CS:588`, `CS:700`, `CS:2572`) must be real buttons with semantics. |
| X-5 | [UX] Medium | Ken-burns and hover-scale motion on large hero images (`CS:246`, `CS:853`, `OA:106`, `OA:148`). Heavy full-bleed images with no placeholder strategy. | Rule 22, NFR-13 | Keep the motion as a signature, but respect "reduce motion". Use compressed thumbnails, a blurhash/dominant-colour placeholder, progressive loading, and server-sized images (fit plus Cairo low-bandwidth tier). |
| X-6 | [MISSING] Medium | Loading/error/offline states exist only on Home and Explore (`CS:133-145`, `CS:192`, `CS:1239-1245`). None on Portfolio detail, Brand profile, Wizard, Success, Saves, Bookings, Booking detail, or any AU screen. | Rule 22, NFR-08, NFR-13 | Each data screen needs skeleton, error-with-retry and offline banner states. Booking submit offline must block with a clear message and keep the draft locally. Never queue a booking request silently. |
| X-7 | [CONTRADICTION] Critical | Unknown IDs silently fall back to other records: Portfolio detail shows the first brand item (`CS:819-821`), Brand profile shows `brands[0]` (`CS:1554`), Booking detail shows `bookings[0]` (`CS:2898`), Success shows `bookings[0]` (`CS:2433`). A bad deep link or ID could display someone else's booking. | Rule 17, §3.3, FR-N06, NFR-03 | Never fall back. Show "not found / not allowed / sign in" depending on auth and RLS result. |
| X-8 | [UX] Low | Prototype copy that exposes internal terms: «محتوى CMS منشور» (`CS:319`), «(Snapshot)» (`CS:2995`), «إعادة التحقق الذري» (`CS:2323`), «الخدمة القابلة للحجز المرتبطة بهذه الإطلالة» (`CS:1003`). | NFR-08 | Rewrite into consumer Arabic copy. Keep the layout. |

### CL-01 Client Home

| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [P1-LEAK] High | «مُروَّج» badge on artist cards (`CS:645-649`, flag from `MD:108`). Featured placement appears live and the label does not clearly say "sponsored". | Rule 21, Design §579 (Featured behind flags) | Hide behind a `featured_placement` feature flag (default OFF in V1). When enabled, use an explicit «إعلان مموّل» label and never use it to rank beyond the labelled slot. |
| [P1-LEAK] Medium | Editorial Collections rail + sheet (`CS:403-432`, `CS:737-797`). FR-D11 is P1. Note that FR-A13 lists "المجموعات التحريرية المصرح بها" under the Owner CMS. | Rule 21, FR-D11, FR-A13 | Keep the visual card. Render only when the `editorial_collections` flag is ON **and** published CMS content with verified rights exists. Otherwise the section collapses with no empty placeholder. Owner decision recorded as open. |
| [CONTRADICTION] High | Bridal strip always shows «احجزي ←» even when the look has no service (`CS:562`). Bridal/Evening strips resolve services **without** the `active` check (`CS:533`, `CS:584`), so a price can show for an inactive service. | Rule 5, FR-D08, FR-D10, FR-B13 | The "book" affordance appears only when the server projection says `bookable_in_context=true`. Otherwise show «عرض الخدمات / أعمال أخرى». Prices come from the same projection. |
| [CONTRADICTION] Medium | Strip and grid prices use `basePriceEgp` and ignore branch overrides (`CS:560`, `CS:606`; collection sheet `CS:774`). Trending uses branch price (`CS:460-466`), so the cards are inconsistent. | Rule 4, FR-D05 | Show «يبدأ من» = the minimum across branches (labelled as a starting price). Never show a branch-specific final price before a branch is chosen. |
| [CONTRADICTION] Medium | Ratings shown on every brand card regardless of sample size (`CS:670`, `CS:717`). | Rule 10, FR-R06 | Show the average only when the eligible review count ≥ configured threshold. Otherwise show «جديد على المنصة» or the count only. |
| [UX] Low | Hero CTAs hard-code `pf-5` / `pf-1` (`CS:268`, `CS:292`). | FR-A13 | The hero is fully CMS-driven, with a fallback to a non-interactive brand image. |
| [UX] Low | `collaborationTag` chips on public looks («تعاون موثّق الحقوق», `CS:547-551`; `MD:561`). They are acceptable, but must never name or link a model. | Rule 2, FR-B12 | Allow only generic rights labels. No model identity in client surfaces. |
| [UX] Low | Rebook card label «إعادة الحجز السريع (بدون نسخ العربون السابق)» (`CS:340-343`) is policy jargon. | FR-RT01 | Keep the card. Copy: «احجزي نفس الخدمة مرة تانية». Put the price re-check note inside the wizard. |
| [UX] Low | «خبيرات المكياج في منطقتكِ» (`CS:618`) is shown without any location context. | FR-D06 | Tie it to the selected area chip, or retitle. |
| Keep | Guest banner (`CS:204-211`) correctly states that verification happens only at booking (§4.1). The area chip filter is location-only (`CS:72-83`), which is compliant with FR-D06. Brand-only portfolio filter with `rightsApproved` (`CS:163-165`) matches FR-CL02 and FR-B12. | — | Keep. |

### CL-02 Home system states
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Medium | Auth-expired sends the user to `phone_otp` with no return target (`CS:137-141`). | Rule 1, FR-BO11 | Re-auth returns to the same screen. If a booking draft exists, restore it. |
| [MISSING] Low | The empty state copy suggests widening the area, but there is no way to set or persist the user's area (`CS:195-199`). | FR-D06 | Persist the selected area locally. Expose it in Explore. |

### CL-03 Editorial Collection sheet
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [P1-LEAK] Medium | See CL-01 (FR-D11 P1). The sheet lists looks without checking `rightsApproved` or `ownerType` (`CS:746-748`). | Rule 21, FR-B12 | Feature-flagged. Items come from a server projection filtered by rights and publish state. |

### CL-04 Portfolio Detail (linked)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | Share produces `app://beautystudio.eg/look/{id}` with guessable IDs like `pf-1` (`CS:875-885`). | Rule 17, FR-D07, FR-N05 | Use verified HTTPS Android App Links (`assetlinks.json`) with opaque IDs and the Android share sheet. Without the app installed, redirect to the Play listing. No public web profile. |
| [CONTRADICTION] Medium | Branch defaults silently to `item.branchId \|\| branches[0]` and shows a final price/duration before the user picks (`CS:824-826`, `CS:1011-1017`). | Rule 4, FR-D05 | For multi-branch brands whose price differs by branch, show «يبدأ من» until a branch chip is selected. Show the final price only after selection. |
| [MISSING] Medium | No `PAUSED` brand or unpublished/hidden look state. Fallback to the first item (X-7). | X-3, FR-B13 | "This look is no longer available" state + «أعمال أخرى». |
| [UX] Low | Report reason list is collaboration-centric (see AU-24) for a `portfolio_rights` report (`CS:891-895`). | FR-S08 | Use a target-specific reason set. |
| Keep | Linked-service card vs neutral fallback logic (`CS:997-1074`) and sticky bar parity (`CS:1126-1153`) correctly implement FR-D08/FR-D10. Booking intent carries `sourcePortfolioId` (`CS:1039`). | — | Keep the design and logic. The source becomes a server attribution parameter (not origin). |

### CL-05 Portfolio Detail (unlinked fallback)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Low | Fallback copy says «في ملف الخبيرة» even for centers (`CS:1056-1058`). The CTA offers only services, not «أعمال أخرى». | FR-D10 | Copy by brand type. Add a secondary «أعمال أخرى» CTA. |
| Keep | No fake price is shown. The sticky bar shows the brand price range (`CS:1121-1123`). | Rule 5 | Keep. The price range must come from active services. |

### CL-06 / CL-07 / CL-08 Explore + Filters
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| Keep (compliant) | Filters are only service type (category chips `CS:1275-1289`, MUA/center tabs `CS:1263-1273`), area (`CS:1466-1487`), home service (`CS:1489-1504`) and price (`CS:1506-1522`). No date/time filter. The subtitle «التوافر الزمني الدقيق يُفحص لحظياً داخل خطوة الحجز» (`CS:1463`) is correct. | Rule 3, FR-D06 | Keep. |
| [CONTRADICTION] Medium | The price filter compares `basePriceEgp` and ignores branch overrides (`CS:1207-1209`). Brand-card service chips show base price (`CS:1430-1438`). The look grid shows base price (`CS:1350`). | FR-D05, FR-D06 | Filter on the server against branch prices («أي فرع ضمن الميزانية»). Show «يبدأ من». |
| [MISSING] Low | No explicit "in-branch only" option; there is only a home-service toggle (`CS:1489-1504`). | FR-D06 | Use a 3-state segmented control: «الكل / في الفرع / في عنوانكِ». |
| [P1-LEAK] High | «مُروَّج» on brand result cards (`CS:1400-1404`). | Rule 21 | Same as CL-01. Promoted results must never be mixed into organic ranking unlabelled. |
| [UX] Low | The apply button counts brands even in Looks mode (`CS:1524-1526`). The active filter count ignores category (`CS:1220-1221`). | — | The count follows the active surface. |
| [A11Y] Medium | Bookmark (`CS:1325-1336`) and heart (`CS:1391-1399`) have no labels. | Rule 22 | Add Semantics labels. |

### CL-09 Brand Profile (header + Services)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | Header claims «(n تقييم خدمة موثق)» for the full `reviewCount` (`CS:1621`), while the Reviews tab lists every review, including `verifiedInApp=false` ones (`CS:1565`, `CS:1786-1790`). | Rule 10, FR-R02, FR-R06 | Only eligible service reviews exist publicly. Remove the "verified" adjective from aggregates unless the sample threshold is met. Show count + average from the eligible set only. |
| [CONTRADICTION] Medium | Branch defaults to `branches[0]` (`CS:1555`). Service prices render immediately for the default branch. The sticky CTA opens the wizard with the default branch (`CS:1873-1879`). | Rule 4, FR-D05 | Require an explicit branch choice for multi-branch brands, or label clearly «أسعار فرع: …» with a prominent switch. The wizard re-confirms the branch in step 1. |
| [MISSING] Medium | WhatsApp is only inside the Branches tab (`CS:1840-1859`). FR-D03 requires a profile-level WhatsApp button. It currently only shows a toast. | FR-D03, FR-C04, FR-N04 | Add a secondary WhatsApp action in the header or sticky bar that opens `wa.me/<number>?text=<prefilled Arabic>`. Never claim "sent". Keep the "complete booking in the app" hint. |
| [UX] Low | The «بدون إعلانات منافسين» chip (`CS:1636-1638`) is internal policy language. | FR-D04 | Remove the chip. Enforce the rule structurally (no cross-brand modules on this screen, which is already the case). |
| [UX] Low | The deposit chip shows per-unit deposit only (`CS:1710-1712`). | FR-B08 | Keep. Add the cancellation summary link per service. |
| [MISSING] Medium | No Block action and no brand-level Report (report exists only on reviews). | Rule 18, FR-S08 | Overflow menu: «إبلاغ عن البراند», «حظر». |
| [MISSING] Low | No paused/restricted brand state (X-3). | FR-B01 | Landing state. |
| Keep | Share and favorite in the header, branch chips with address/hours (`CS:1643-1668`), and the per-branch price/duration via overrides (`CS:1685-1686`). | — | Keep. |

### CL-10 Brand Portfolio tab
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] Low | No empty state, no service/branch filter (FR-B09 allows filtering by service and branch). | FR-B09 | Add an empty state and optional service chips. |
| [P1-LEAK] Low | `PortfolioItem.mediaType` supports `short_video` (`TY:90`), but it is not rendered here, which is good. | Rule 21, FR-B09 | Keep video hidden behind the `short_video_portfolio` flag. |

### CL-11 Brand Reviews tab
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | Unverified reviews are rendered (badge only when `verifiedInApp`) (`CS:1777-1790`). | FR-R02 | Only eligible reviews (in-app origin `MARKETPLACE_DISCOVERY`/`BRAND_SHARE_LINK`, completed plus confirmation or window) are publishable. Drop the per-review "حجز موثق" badge or keep it uniformly. |
| [MISSING] Medium | No empty state, no "not enough reviews yet" state, no sort. The report has no target id (`CS:1801-1803`). | FR-R06, FR-S08 | Add these states and a target id. |
| Keep | Brand reply block (`CS:1811-1816`), report flag per review, and the policy banner. | FR-R04 | Keep. The brand can reply or report but not delete. |

### CL-12 Brand Branches + WhatsApp
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Medium | Home zones are listed by name only. Travel fee is not shown until the wizard (`CS:1832-1836`). | Rule 9, FR-B06 | Show zone + travel fee («+٦٠٠ ج.م») here. |
| Keep | WhatsApp copy «يفتح تطبيق واتساب على هاتفكِ برسالة جاهزة دون إرسال آلي» (`CS:1842-1845`) matches FR-C04/FR-N04. | — | Implement as a real `wa.me` intent. The toast must say «تم فتح واتساب», never «أُرسلت». |

### CL-13 Brand share sheet
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] Medium | Custom scheme `app://…/brand/{slug}` (`CS:1915`). The sheet title calls it an "Android App Link" (`CS:1906-1907`). | Rule 17, FR-N05 | Use the verified HTTPS `/b/{token}` link from the published brand projection. Use the native share intent. The share path must enable server attribution of `BRAND_SHARE_LINK` (server-decided). |

### CL-14 Portfolio Lightbox
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Low | Dead code: never opened (`CS:1558`, `CS:1892`). It passes a linked service without an `active` check (`CS:1886-1890`). | FR-D08 | Either drop it, or use it as a full-screen zoom from CL-04 with the same `bookable_in_context` rule. |

### CL-15 Wizard Step 1 (services & persons)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] Critical | Total duration is the **sum** of `duration × units` (`CS:2026`), and it is labelled «دقيقة إجمالية» (`CS:2283-2284`). There is no SEQUENTIAL/PARALLEL choice. Quantity only multiplies one service. | Rule 7, FR-B07, FR-BO13 | Keep the quantity-stepper card style. Add `execution_mode` per group (simple templates: «عروسة + وصيفتين», «Hair + Makeup»). Duration and itinerary come from `booking.preview` (earliest start → latest end, per-item times). If parallel capacity is unavailable, the server offers a sequential alternative **explicitly** and the user must accept. Never switch silently. |
| [MISSING] Medium | Units are not labelled as persons («العروسة», «وصيفة ١»). There are no per-person item notes. | FR-B07 | Optional person labels per unit. |
| [CONTRADICTION] Medium | Branch defaults to `branches[0]` (`CS:1965-1968`). | FR-D05 | Branch step is mandatory for multi-branch brands (pre-filled from the incoming context, but visibly confirmed). |
| [A11Y] Medium | ± buttons are 32px (`CS:2154-2170`). | Rule 22 | Use a ≥48dp hit area. |

### CL-16 Wizard Step 2 (location & time)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | Zone fee falls back to a hard-coded `600` (`CS:2016-2019`; also `CTX:1041`). | Rule 5 (no fake prices), FR-B06 | The fee comes only from the configured zone. If the address is outside coverage, the home option is unavailable with a reason. |
| [CONTRADICTION] Medium | Dates and slots are static constants (`CS:85-99`), independent of duration, items or branch. The busy reason «محجوز في التقويم» leaks business calendar detail (`CS:95`). | FR-BO01, FR-BO02, §7.1 step 3 | Slots come from `booking.preview` (read-only projection). Show unavailable slots without reasons. Final confirmation re-checks atomically. |
| [MISSING] Medium | No home-visit safety content (entrance instructions, building/floor, contact preference, "share visit with trusted contact"). The address is free text. | Rule 9, FR-S11 | Keep the zone selector + address form. Add structured fields, a safety note, and a statement that the address is shared only with authorized brand staff after confirmation. |
| Keep | The address is collected at booking only (`CS:2242-2253`). Home is disabled when any item disallows it (`CS:2008-2013`, `CS:2206-2220`). | Rule 9 | Keep. |

### CL-17 Wizard Step 3 (review & policy)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] Critical | The app builds the origin itself: `originSource: RETURNING_CLIENT \| MARKETPLACE_DISCOVERY` (`CS:2045-2048`, persisted at `CTX:1073`). | Rule 6, FR-BO10, FR-BO11 | Remove origin from the client payload. Send only attribution hints (entry surface, share token, portfolio id). The server decides `booking_origin` and `customer_relationship`. |
| [MISSING] Medium | Deposit is shown as a single total (`CS:2376-2377`), not per item. There is no explicit policy acknowledgement. The cancellation policy is the brand-level string, not per item (`CS:2383-2384`). | FR-B08, §7.1 step 5 | Per-item deposit and policy lines plus an aggregate. Add a checkbox «قرأت سياسة الإلغاء والعربون». The snapshot is stored server-side. |
| [MISSING] Medium | The new client's name is never collected in this path (OTP return skips profile setup; `CTX:1023-1031`). The booking uses a default display name (`CTX:1070`). | §4.1 step 3 | Show a "your name" field inline in step 3 when the profile has no name. |
| [UX] Low | Notes are labelled «ملاحظات لخبيرة التجميل» even for centers (`CS:2389-2391`). | — | Copy by brand type. Warn: no medical or sensitive data (FR-C01). |
| Keep | The external deposit notice «لا يعالج التطبيق مدفوعات إلكترونية…» (`CS:2379-2382`). | Rule 8, FR-BO04 | Keep. |

### CL-18 Guest gate + post-OTP return
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | After OTP, a green banner and toast claim «إعادة التحقق الذري من إتاحة الموعد والسعر بنجاح» (`CS:2319-2327`, `CTX:1025`), but no re-check occurs and the draft is replayed as-is. There is no price-changed or slot-taken state. | Rule 1, §4.1 step 2, FR-BO11 | On return, call `booking.preview` with the saved draft (TTL + idempotency key). Show either "unchanged → submit", or a diff sheet («تغيّر السعر من X إلى Y» / «الموعد لم يعد متاحاً — اختاري بديلاً») before submit. Never claim success before the server answers. |
| [UX] Medium | The draft is held only in memory (`pendingBookingDraft`). Back from OTP returns to the app (`OA:322-325`), but the draft has no expiry messaging. | FR-BO11 | Persist the draft with a TTL. Show «انتهت صلاحية المسودة» when expired. |
| Keep | The draft → OTP → back-to-step-3 flow and the booking-context card on the OTP screen (`OA:331-339`). | Rule 1 | Keep the visual design and flow. |

### CL-19 Rebook mode
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] Critical | Rebook forces origin `RETURNING_CLIENT` (`CS:2046-2047`) and shows «عميلة عائدة • ٠٪ عمولة» to the client (`CS:2071-2073`). | Rule 6, FR-BO10, FR-BO11; commission is P1 (FR-BO12) | Remove the origin and the commission pill. The client sees only «إعادة حجز». The server sets `customer_relationship=RETURNING`. |
| [P1-LEAK] High | Commission language is client-facing (`CS:2072`). Each client booking also writes a fee-ledger "hypothesis" row (`CTX:1102-1122`). | Rule 21, FR-BO12 | No commission UI or ledger in V1 client paths. Keep the ledger behind `MARKETPLACE_COMMISSION` = OFF. |
| [UX] Low | Only the first item of the previous booking is preselected (`CTX:784-791`). | FR-RT01 | Pre-fill all items that are still active. Mark discontinued items «لم تعد متاحة». |
| Keep | Banner copy about re-fetching current price/duration/policy and not copying the deposit (`CS:2075-2079`). | Rule 11, FR-RT01 | Keep, simplified. |

### CL-20 Booking Success
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | «تم حجز السعة الزمنية مبدئياً» (`CS:2448-2451`). `REQUESTED` does not hold capacity by default. | FR-BO03, FR-BO14 | Copy depends on status: REQUESTED → «طلبكِ وصل للبراند — الموعد غير محجوز حتى الموافقة»; AWAITING_DEPOSIT → show the hold deadline if a hold exists; CONFIRMED → «تم تأكيد موعدكِ». |
| [MISSING] Medium | No next-step guidance per status (deposit deadline, expiry time, what happens if rejected). No calendar add, no share-with-trusted-contact for home visits. | FR-N02, FR-S11 | Add a status timeline component. |

### CL-21 / CL-22 / CL-23 Saves («المحفوظات»)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] Medium | Guest tap on heart/save jumps to OTP and loses the context (`CTX:711-743`). The Saves guest CTA calls `setOnboardingStage("phone_otp")` without setting the target role (`CS:2511`), so the OTP header can show a stale role (`OA:321`). | Rule 1 (return to context), FR-D07 | Show a sign-in bottom sheet. After OTP, perform the pending save and return to the same screen. Target role is always `client`. |
| [MISSING] Medium | Saved items are not re-validated (unpublished brand, hidden look, inactive service). Prices use base price (`CS:2600`). | Rule 11, FR-RT03, FR-D05 | `user_saves` (targets `BRAND`, `LOOK`) read through a projection that re-checks view rights. Show an "unavailable" tile with a remove action. |
| [CONTRADICTION] Medium | «احجزي موعداً» from a saved brand opens the wizard with no branch (`CS:2681`). The saved look passes a possibly undefined `branchId` (`CS:2611`). | Rule 4, FR-D05 | Route to brand profile or branch selection first when it is multi-branch. |
| [UX] Low | The «شاهدتِ مؤخراً» tab is fed by `recordRecentlyViewed`, which is never called from client screens (`CTX:759`). | — | Optional. If kept, store it locally only (not analytics with PII). |
| [A11Y] Low | Brand heart button has no label (`CS:2664-2670`). | Rule 22 | Add a label. |
| Keep | Split chips Looks / Artists / Centers. UI label «المحفوظات», persistence = `user_saves` (Design §393). | Rule 11 | Keep. |

### CL-24 / CL-25 My Bookings
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | `EXPIRED` and `NO_SHOW` appear in neither tab (`CS:2790-2796`), so such bookings vanish. | Rule 6, §7.2 | Upcoming = REQUESTED / AWAITING_DEPOSIT / CONFIRMED. Past = everything else, including EXPIRED and NO_SHOW, with clear labels. |
| [MISSING] Medium | No "action needed" highlighting (deposit due, expiring hold, review available, dispute window). | FR-N02, FR-RT04 | Add an action chip per card. |
| [UX] Low | The guest CTA has the same stale-role issue as CL-21 (`CS:2783`). | Rule 1 | Same treatment. |
| Keep | Filters to `source === "in_app"` (`CS:2789`). Manual bookings never appear to clients (FR-C02). | — | Keep (server-enforced). |

### CL-26 Booking Detail — Client
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] High | No dispute action (`booking.reportDispute` P0, Design §13). No client completion confirmation. The review CTA appears as soon as the business marks COMPLETED (`CS:3076-3083`). | FR-BO08, FR-R03, Rule 10 | After COMPLETED: «هل تمت الخدمة كما اتفقنا؟» Yes → review opens. «لدي مشكلة» → dispute. With no response, review eligibility opens after the dispute window. |
| [MISSING] High | Deposit card covers only REQUIRED → «تم إرسال العربون خارجياً» (`CS:2972-2982`). There is no INSTRUCTIONS_SHOWN, no proof reference (Design §815 "إرسال إثبات تحويل يدوي"), no FAILED_OR_DISPUTED, no REFUND_PENDING/REFUNDED views, no deadline, and no undo. | Rule 8, FR-BO04, §7.2 | Keep the bronze deposit card. Add a state machine view: instructions (records INSTRUCTIONS_SHOWN), mark sent (optional text reference of up to 60 characters, visible only to the booking parties; no image attachment), «بانتظار تأكيد البراند», disputed/refund states. Copy never implies bank verification. |
| [CONTRADICTION] Medium | Mock deposit instructions say «ليقوم فريقنا بمراجعته» (`MD:102-103`), which implies the platform verifies. | Rule 8, PD-09 | Brand-authored instructions are wrapped by fixed app copy: «البراند وحده يؤكد الاستلام». |
| [CONTRADICTION] Medium | Reschedule is offered for REQUESTED, AWAITING_DEPOSIT and CONFIRMED with no policy window check (`CS:3065-3074`). | FR-B08, FR-BO06 | Availability of reschedule/cancel and its consequence come from the policy snapshot evaluated server-side. Disabled actions show the reason. |
| [MISSING] Medium | No status-specific explanation for REJECTED / EXPIRED (alternatives), CANCELLED_BY_BUSINESS (refund expectation), or NO_SHOW (challenge window). | FR-BO14, FR-BO08 | Add a status explainer card per state with the next action. |
| [MISSING] Medium | No Report/Block for this brand from the booking. No home-visit safety (trusted contact share, «لا أستطيع الدخول/الانسحاب»). | FR-S08, FR-S11 | Overflow menu, plus a safety card for `client_home` bookings. |
| [UX] Low | The review sheet defaults to 5 stars and prefilled positive text (`CS:2907-2910`). | FR-R06 (no manipulated reviews) | Start empty, require a rating, and make the comment optional. |
| Keep | Snapshot of items and policy (`CS:2994-3018`). The rebook card for past bookings (`CS:3091-3114`). | FR-BO05, FR-RT01 | Keep. |

### CL-27 Booking Detail — Business view (shared component)
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | The full client address is shown to the business in any status (`CS:2946-2951`), including REQUESTED. | Rule 9, FR-S11, FR-C05 | Before CONFIRMED show zone only. After CONFIRMED show the full address to members with booking scope for that branch only. |
| [P1-LEAK] Medium | The origin badge «عميلة عائدة • ٠٪ عمولة اكتساب» (`DS:573-576`) and «معفى تماماً من أي عمولة منصة» (`CS:2930-2932`). | Rule 21, FR-BO12 | Show origin as a neutral source label. No commission wording while the commission flag is OFF. |
| [MISSING] Medium | No NO_SHOW, dispute, or refund actions. The deposit confirm button appears even before MARKED_SENT (`CS:2984-2990`). | FR-BO08, FR-BO04 | Out of client scope. Track in the business review. |
| Keep | WhatsApp reminder «(لا تُسجل كمرسلة آلياً)» (`CS:3053-3058`). | Rule 13 | Keep. |

### CL-28 Reschedule sheet
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | The subtitle promises the original is kept until the new slot is confirmed (`CS:3124`), but the action overwrites date/time instantly (`CTX:1214-1230`). Times are hard-coded (`CS:3144`). | FR-BO06 | Build an atomic `booking.reschedule`. The UI shows a pending state, then success; on failure «الموعد الجديد غير متاح — موعدكِ الأصلي محفوظ». Slots come from preview. If the brand requires approval, show «بانتظار موافقة البراند». |

### CL-29 Cancel sheet
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] Medium | It shows the policy text but not the computed consequence (deposit forfeited or refundable, refund status). There is no reason picker. | FR-B08, FR-BO08 | Server-computed consequence line + optional reason. On success, show the deposit refund state if applicable. |

### CL-30 Service review sheet
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | Eligibility is checked only as `source==="in_app" && status==="COMPLETED"` (`CTX:1373`). It ignores origin and the confirmation/dispute window. The title «نشر التقييم الموثق» means it publishes instantly. | Rule 10, FR-R02, FR-R03 | Submit via `review.submitService` (SQL eligibility). Copy: «إرسال التقييم». Publication follows policy. Show review guidelines plus a report/edit window. |

### AU-01 Splash
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Low | Tagline «…وتعاونات فنية موثّقة» (`OA:128`). "Verified collaborations" overclaims and promotes collaborations to every audience. | FR-R06, Rule 2 (tone) | Neutral tagline for all users. Keep the arch motif and foil wordmark. |
| [UX] Low | The splash requires a tap «ابدئي الرحلة» (`OA:133-135`). | NFR-04 | Real splash = native launch screen. Show this editorial screen once (first launch). |

### AU-02 Welcome
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] Medium | No distinct "I already have an account → sign in" path. The single CTA mixes role choice and sign-in (`OA:195-197`). | §3.2, §4.1 | Use three clear actions: «تصفحي كضيفة» (primary for consumers), «تسجيل الدخول» (OTP, which then routes by server memberships), «انضمي كمحترفة/موديل» (role onboarding). |
| [UX] Low | The prototype button «شاشة البداية» (`OA:153-159`). | — | Remove. |
| Keep | Guest browse CTA + toast «التسجيل يُطلب عند الحجز فقط» (`OA:197-206`). | Rule 1 | Keep. |

### AU-03 Role selection
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] Critical | «دخول التجربة الجاهزة» enters any role (including MUA/Center/Model) with no OTP or membership (`OA:290-292`). | Rule 16, §3.2 | Remove the demo bypass. The role card leads to OTP, then role onboarding. |
| [UX] Low | The Model card subtitle mentions «فرص Casting مدفوعة أو TFP» (`OA:249`). This screen is reachable by guests. | Rule 2 | Acceptable as role description (no listings). Keep the wording generic: «فرص تعاون مهنية». |
| [MISSING] Low | No terms/privacy links on role or OTP entry. | §4.3 step 1, NFR-15 | A terms/privacy line under the OTP button (all roles). Model also needs explicit acceptance (AU-08). |

### AU-04 / AU-05 Phone + OTP
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] High | No error, abuse or edge states: invalid Egyptian number, SMS send failure, wrong code, expired code, too many attempts / cooldown, network error. The resend timer is static «٠٠:٤٥» (`OA:412`). | NFR-07, NFR-14 | Add states for: validation (010/011/012/015 + 8 digits), live countdown, resend limit, lockout copy, and generic failure with support link. |
| [UX] Medium | The code is 4 digits (`OA:376`, `OA:387`). A Supabase phone OTP is typically 6 digits. There is no autofill. | NFR-07 | Use a 6-box field (config-driven), Android SMS Retriever / autofill, paste support, and LTR digit entry inside the RTL layout (already done at `OA:354`, `OA:386`). |
| [UX] Medium | The header shows «المسار المختار: …» even for booking or saves sign-in (`OA:321`), which can be stale (CL-21). | Rule 1 | Context-aware header: «سجّلي لتأكيد حجزكِ» / «سجّلي لحفظ الإطلالة». |
| Keep | Booking-context card (`OA:331-339`), the +20 prefix chip, 48px inputs, 56px OTP boxes. | Rule 1, Rule 22 | Keep. |

### AU-06 Client profile setup
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Low | The name field is pre-filled with a demo name via `clientDisplayName`. «أهلاً بكِ في BEAUTY STUDIO» uses a placeholder brand name (`OA:432`). | §4.1 step 3 | Start empty. Use the final product name. Mark it skippable only if booking collects it inline (CL-17). |
| Keep | Name-only minimal setup (`OA:430-449`). | §4.1, NFR-04 | Keep. |

### AU-07 Brand (MUA / Center) onboarding
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] High | Only logo/cover (static), brand name and district are collected (`OA:464-499`). Missing: activity type confirmation, unique **slug** with availability check, separate logo and cover, description, WhatsApp number, primary branch with address/hours (centers: add branches), **≥1 active service with price/duration/availability**, booking mode, deposit and cancellation policy, an early «أضيفي حجزاً خارجياً» prompt, preview and auto-publish after minimum completeness, and `DRAFT/PUBLISHED` state. No brand onboarding exists elsewhere in the prototype either (checked). | Rule 15, §4.2, FR-B01..B06, FR-B08, FR-C06 | Build a multi-step onboarding with a completeness checklist. Keep the card styling. The publish gate is server-side. After publish, show «براندك منشور» plus «صلاحية التعاونات تُراجع بشكل مستقل». |
| [UX] Medium | After «إنشاء ملف البراند والمتابعة» the user lands in a fully populated demo dashboard (`OA:501-503` → AU-09 → `switchRole`). | §4.2 | Land on the onboarding checklist or dashboard empty states. |
| Keep | Copy that separates publishing from Model Directory access (`OA:458-461`). | Rule 15, FR-CL01, FR-S05 | Keep. |

### AU-08 Model onboarding
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | The 18+ declaration checkbox defaults to **checked** (`OA:84`, `OA:585-596`) and combines the age declaration with collaboration terms in one checkbox. | Rule 14, §4.3 step 1, NFR-15 | Use two unchecked checkboxes: «أُقرّ أن عمري ١٨ عاماً أو أكثر» and «أوافق على الشروط وسياسة الخصوصية» (with links). |
| [MISSING] High | The profile photo is a static image with no upload/crop/replace (`OA:519-533`). There is no DOB validation (under-18 is not blocked; no message) (`OA:545-556`). | Rule 14, §4.3, FR-S01 | Add photo picker + crop + compression and server-side processing. DOB < 18 → polite block screen. Do not hardcode 18–20 behaviour: show eligibility state `PENDING_REVIEW` where the legal decision is pending (config-driven). |
| [MISSING] Medium | After signup there is no status confirmation showing «رقم الهاتف موثّق» + «التحقق من الصورة معلّق». Badges appear only in the account tab (`OA:731-739`). | §4.3 step 3 | Add a post-signup summary card with both badges and the eligibility state. |
| [UX] Medium | The hijab preference field is part of the minimum form (`OA:557-568`). It is sensitive-ish personal data and extends the form beyond the canonical minimum. | §4.3 step 1, NFR-04, NFR-15 | Move it to optional profile completion with an explanation. |
| [UX] Low | City/district are hard-coded on save (`OA:602-607`). | — | Collect area later, in Open to Collaborate. |
| Keep | No ID and no selfie at signup (`OA:514-516`). Email optional (`OA:571-583`). | Rule 14, FR-S02 | Keep. |

### AU-09 Notification education
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Medium | Benefits list is shared across roles and includes «عروض اتفاقات الـ Casting» for clients (`OA:643`). The success toast fires without any OS permission request (`OA:656-658`). | Rule 2, Rule 12, FR-N01 | Role-specific bullets. Trigger the Android 13+ `POST_NOTIFICATIONS` prompt. Handle the denied state with «يمكنكِ تفعيلها لاحقاً من الإعدادات». Inbox works regardless. |
| Keep | Pre-permission education + «ليس الآن…صندوق الإشعارات الداخلي». | FR-N01 | Keep. |

### AU-10 Account hub
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] High | No **Sign out**. «العودة لشاشة الترحيب الرئيسية» is not a logout (`OA:968-976`). There is no account deletion, data export or download request. | NFR-07, NFR-15 (PDPL) | Add «تسجيل الخروج», «حذف الحساب» (with retention explanation for bookings/agreements), and «طلب نسخة من بياناتي». |
| [CONTRADICTION] Critical | «تبديل التجربة» is offered to every signed-in user, with all roles (`OA:755-763`); see X-1. | Rule 16 | Show only when the user has ≥2 server memberships. |
| [MISSING] Medium | No edit-name/profile entry for clients. No "my reviews". No direct «تفضيلات الإشعارات» row (it is buried in privacy). No blocked-accounts list. | §3.1 (Client reviews), FR-RT07, FR-S08 | Add these rows. |
| [UX] Medium | Identity names are hard-coded per role (`OA:711-719`). | — | Bind to the profile. |
| Keep | Identity card + role pill + honest trust badges (`OA:731-748`). Guest variant with sign-in (`OA:750-753`). Row list pattern (`OA:784-876`). | — | Keep. |

### AU-11 Prototype-only rows and security demo
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | Design System, screen index, and the untrusted-brand toggle (self-grant trust) are in the production account screen (`OA:878-914`, `OA:945-964`). | Rule 16, FR-CL01 | Remove from the app. Trust state is read-only, from the server. |

### AU-12 Notifications inbox
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [MISSING] Medium | No empty, loading or error state. No categories (bookings / safety / marketing separated). No permission-denied hint. | Rule 12, FR-N01, FR-RT07 | Add tabs or chips «الحجوزات / الأمان / عروض» (marketing only if opted in). Add an empty state. |
| [CONTRADICTION] Medium | A Guest sees client notifications (`OA:988-989`). Taps route to agreement or casting without a role check (`OA:1015-1018`). | Rule 2, Rule 17, FR-N06 | Guest → sign-in prompt. Every notification deep link re-checks permission and falls back to the restricted screen. |
| Keep | Unread dot + bronze border, «تحديد الكل كمقروء». | FR-N01 | Keep. |

### AU-13 Safety center
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Medium | Content is collaboration/model-centric (18–20 contracting, shoot locations, selfie privacy) and shown to clients (`OA:1076-1093`). There is no client home-visit safety section. | Rule 2, FR-S11 | Role-specific content. The client version covers booking safety, home-visit guidance, deposit fraud warnings, and report/block. |
| [UX] Low | The badge legend shows Photo Verified and pro_access to clients (`OA:1102-1104`). | — | Role-specific legend. |
| Keep | Honest framing of age vs eligibility (`OA:1077-1079`). The report CTA. | FR-S01, FR-V06 | Keep for model/business roles. |

### AU-14 Moderation — reports
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] Critical | «محاكاة قرار الإدارة: تقييد…» and «محاكاة الفصل النهائي…» let the reporter change report status (`OA:1203-1222`). | FR-A01, FR-A02, FR-A19 | Remove. The user sees a read-only status from `content_reports` / `moderation_cases`. |
| [UX] Low | Status vocabulary SUBMITTED / RESTRICTED / RESOLVED (`OA:1183-1187`) is not aligned with Design `moderation_cases`. | Design §393 | Map to canonical statuses with user-safe labels. |

### AU-15 Moderation — standing & appeal
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | The user can pick their own standing (`OA:1233-1247`). The appeal textarea is prefilled (`OA:1135-1137`). | FR-A02 | Read-only standing from the server, with the reason code. Empty appeal with optional attachments. Track the appeal id and status. |
| Keep | Restricted vs suspended explanations that keep records accessible (`OA:1256-1278`). | FR-S08, FR-A02 | Keep the copy pattern. Make the appeal window configurable. |

### AU-16 Privacy & preference center
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [P1-LEAK] Medium | «ملخص أسبوعي مختصر للنشاط والفرص» (weekly digest, `OA:1393-1396`) and «إطلالات جديدة من الخبيرات المحفوظات» (follow-style alerts, `OA:1378-1381`) are FR-RT09 (P1). «عروض وحملات المنصة» is a marketing-campaign surface (P1, FR-A22). | Rule 21, FR-RT09, FR-RT07 | V1 preference center: transactional (locked), security (locked), and a single marketing opt-in (default OFF), plus quiet hours and frequency cap. Show the P1 toggles only when their flags are on. |
| [CONTRADICTION] Medium | Analytics consent defaults to ON (`OA:1317`). Quiet hours window is not editable (`OA:1423`). There is no per-channel push vs in-app control. | NFR-15, NFR-16, FR-RT07 | Analytics default per legal review (prefer OFF/opt-in). Add an editable quiet-hours window and channel toggles. |
| [UX] Low | The title mixes privacy and notifications, and the subtitle cites FR-RT07 (`OA:1322-1324`). | — | Split into «تفضيلات الإشعارات» and «الخصوصية والبيانات». Remove FR codes from UI. |
| Keep | Locked transactional block «محمية دائماً» (`OA:1328-1351`), «إيقاف كل التسويق», the weekly cap control, and selfie/phone privacy statements (`OA:1454-1467`). | Rule 12, Rule 19 | Keep. |

### AU-17 Help & support
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [P1-LEAK] Low | The FAQ discusses commission on external bookings (`OA:1514-1516`) and is shown to clients. | Rule 21 | Role-specific FAQ. No commission topics while the flag is OFF. |
| [MISSING] Low | No ticket list or status, no booking/agreement picker. | FR-S08 | Optional for V1. At minimum, give a reference id with the booking linked. |

### AU-18 Account recovery
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | Phone change updates the number immediately with no OTP on the new number and no re-auth (`OA:1600-1603`), although the copy claims both (`OA:1586-1587`). | NFR-07, §4.1 step 4 | Flow: re-auth current session → OTP to new number → confirm. Notify the old number. Add a cooldown. |
| [MISSING] High | Brand ownership recovery is a single tap that creates a ticket (`OA:1623-1631`). There is no evidence collection and no statement of the documented two-person review process. | Rule 18, FR-A06, FR-A19 | Multi-step request: brand, evidence (activity history, business docs if available), contact. Status screen stating «مراجعة مستقلة من شخصين». The admin side handles the decision. |
| [UX] Low | Brand-owner wording is shown to clients and models. | — | Role-aware sections. |

### AU-19 / AU-20 / AU-21 Restricted routes
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| Keep (compliant) | AU-19 reveals nothing from the link and returns to beauty browsing (`OA:1655-1661`). The router guards model routes for Guest/Client (`APP:306-315`). | Rule 2, FR-CL02, FR-N06 | Keep the visual design. |
| [UX] Medium | AU-19 secondary action opens the (unrestricted) role switcher (`OA:1660-1661`). There is no sign-in option for a signed-out person who might be an authorized professional. | Rule 16, FR-N06 | Secondary action: Guest → «تسجيل الدخول». Signed-in user with a professional membership → switch to that membership (server-checked). |
| [CONTRADICTION] High | AU-21 «استيفاء المتطلبات وتفعيل الصلاحية الآن (تجريبي)» self-grants directory access (`OA:1698-1703`). AU-20 «التبديل لصلاحية المالكة (Owner)» self-escalates (`OA:1676-1680`). | Rule 15, FR-CL01, FR-B04 | Remove the self-grant. Show a read-only checklist with per-item status and a link to complete missing items. |

### AU-22 Role switcher
See X-1 (Critical). Keep the visual pattern: rows with role label and description, current check, dark selected state (`OA:1770-1784`).

### AU-23 Trust badge explanation
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| Keep (compliant) | Phone badge does not grant directory access (`OA:1801-1803`). Photo badge "not government ID / not proof of age" (`OA:1815-1818`). | FR-S03, FR-V06 | Keep the copy verbatim as a basis. |
| [MISSING] Low | No explanation entry for «التحقق من الصورة معلّق». Tapping the pending badge opens the selfie flow directly (`OA:738`). | §4.3 step 3 | Add a `photo_pending` explanation with an optional "verify now" CTA. |

### AU-24 Report sheet
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Medium | One fixed reason list (shoot location, paid ads, off-agreement payment, impersonation) for all targets (`OA:1841-1846`), including reviews, looks and accounts reported by clients. | FR-S08, FR-CL22 | Reason sets per target type (review, look, brand, booking, account, casting). |
| [MISSING] Medium | No Block option alongside Report. | Rule 18, FR-S08 | Add «حظر هذا الحساب» toggle/CTA. |
| [UX] Low | On submit, the user is always pushed to the moderation center (`OA:1894`). | — | Confirmation toast with «متابعة البلاغ» link instead. |

### AU-25 … AU-30 Live selfie
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [CONTRADICTION] High | The consent checkbox defaults to **checked** (`OA:1740`). | NFR-15, FR-V03 | Default unchecked, with a link to the provider data-flow notice. |
| [CONTRADICTION] High | The result is a client-side `setTimeout` → success (`OA:2002-2005`). | FR-V01 | Provider SDK, then server-verified signed result (`verification.complete`). The UI waits on the server state with timeout and retry. |
| [MISSING] Medium | No rate-limit or cooldown state after repeated failures. No `CONFIRMATION_BLOCKED` state. | §4.3 step 5, FR-V07 | Add both states. Browsing and applying remain available. |
| [UX] Low | Demo button «تجربة حالة فشل المطابقة» (`OA:2009-2016`). | — | Remove. |
| Keep | Privacy bullets (`OA:1940-1953`), failure guidance (`OA:2044-2048`), honest success caveat (`OA:2099-2101`), "temporary close" escape. | FR-V02, FR-V06 | Keep (Model scope). |

### AU-31 / AU-32 Prototype tooling sheets
| Tag / Sev | Finding & evidence | Rule | Required treatment |
|---|---|---|---|
| [UX] Low | Design System and Screen Index sheets (`OA:2124-2501`) with UI-state simulator chips (`OA:2205-2232`). | — | Not shipped. Use them as design reference only. |

---

## 4. Missing Screens (required by the docs, absent from the prototype)

Each item was checked against both files plus `App.tsx` routing (`APP:261-351`). "Partial" means a fragment exists but not the required screen or state.

| # | Missing screen / state | Status in prototype (evidence) | Required by |
|---|---|---|---|
| M-01 | Post-OTP **booking re-check result**: price changed, slot taken (alternatives), draft expired | Absent. Only a static success banner (`CS:2319-2327`) | §4.1 step 2, FR-BO11, FR-BO14 |
| M-02 | **Composite booking itinerary** (per-item times, SEQUENTIAL/PARALLEL choice, explicit sequential-fallback consent) | Absent. Summed duration only (`CS:2026`) | FR-B07, FR-BO13 |
| M-03 | **Deposit lifecycle views**: instructions shown, marked sent with reference, awaiting brand, disputed/failed, refund pending, refunded, hold expiry | Partial: single card (`CS:2956-2982`) | FR-BO04, §7.2, Design §815 |
| M-04 | **Booking dispute** (open, status, outcome) | Absent | FR-BO08, Design `booking.reportDispute` |
| M-05 | **Client completion confirmation** prompt («هل تمت الخدمة؟») + review eligibility window state | Absent. Review opens on COMPLETED (`CS:3076`) | FR-R03 |
| M-06 | **Status explainer** screens for REJECTED / EXPIRED (alternatives), CANCELLED_BY_BUSINESS (refund), NO_SHOW (challenge) | Absent. Badge only | FR-BO08, FR-BO14, FR-N02 |
| M-07 | **Reschedule pending/failed** states (atomic) | Partial: sheet only (`CS:3120-3165`) | FR-BO06 |
| M-08 | **Cancel consequence + refund** outcome | Partial: policy text only (`CS:3168-3192`) | FR-B08 |
| M-09 | **Home-visit safety** (trusted contact share, entry/withdrawal guidance, in-visit report) | Absent | FR-S11 |
| M-10 | **Deep-link landing** for look/brand (HTTPS App Link), plus **not found / unpublished / paused brand** state | Absent. Silent fallbacks (`CS:819-821`, `CS:1554`) | FR-D07, FR-N05, FR-B01 |
| M-11 | **Restricted link for signed-out users** (sign-in variant) | Partial: AU-19 has no sign-in path | FR-N06 |
| M-12 | **Existing-user sign-in** entry (separate from role onboarding) with membership-based routing | Absent | §3.2, §4.1 |
| M-13 | **OTP error states** (invalid number, send failure, wrong/expired code, lockout, live resend timer) | Absent | NFR-07, NFR-14 |
| M-14 | **Terms & Privacy acceptance / viewer** at signup | Absent (only an inline Model checkbox, `OA:585-596`) | §4.3 step 1, NFR-15 |
| M-15 | **Brand onboarding wizard**: type, slug, logo + cover, description, WhatsApp, branch(es), first service, policies, quick external booking, preview/publish checklist, DRAFT/PUBLISHED | Absent (single card AU-07; none elsewhere in the prototype) | §4.2, FR-B01..B08, FR-C06 |
| M-16 | **Model photo upload** + under-18 block + post-signup badge/eligibility summary | Absent (static photo, `OA:519-533`) | §4.3, FR-S01, FR-S04 |
| M-17 | **Membership-based role switcher** + "add a professional role" from an existing client account | Partial: unrestricted switcher (`OA:1756-1789`) | §3.2 |
| M-18 | **Sign out**, **delete account**, **data export request** | Absent | NFR-07, NFR-15 |
| M-19 | **Client profile edit** (name) and **My reviews** | Absent | §3.1, §4.1 step 3 |
| M-20 | **Block** action + **blocked list** | Absent (Report only) | FR-S08, FR-CL22 |
| M-21 | **Notification permission denied** state + **inbox empty/category** views | Absent | FR-N01, FR-RT07 |
| M-22 | **Preference center (V1-scoped)** with editable quiet hours and channel toggles | Partial (`OA:1354-1452`, includes P1 toggles) | FR-RT07 |
| M-23 | **Offline / error / loading** states on Portfolio detail, Brand profile, Wizard, Success, Saves, Bookings, Booking detail, AU screens | Absent (Home/Explore only) | NFR-08, NFR-13 |
| M-24 | **Saved item unavailable** state (unpublished brand, hidden look, inactive service) | Absent | FR-RT03 |
| M-25 | **Brand reviews empty / insufficient-sample** state | Absent | FR-R06 |
| M-26 | **Brand ownership recovery request** (evidence + 2-person review status) | Partial: one-tap ticket (`OA:1623-1631`) | FR-A06, FR-A19 |
| M-27 | **Phone change** with re-auth + OTP-to-new-number confirmation | Partial: instant update (`OA:1600-1603`) | §4.1 step 4, NFR-07 |

Verified as present (not missing): rebook flow entry points (`CS:336-367`, `CS:2852-2869`, `CS:3091-3114`) and rebook wizard mode (CL-19); review submission (CL-30); reschedule sheet (CL-28); cancel sheet (CL-29); notifications inbox (AU-12); preference center (AU-16, partial); role switcher (AU-22, non-compliant); restricted route (AU-19..21); report sheet (AU-24); appeals (AU-15); auth-expired view (CL-02); offline banner (CL-02/CL-06).

---

## 5. Visual Identity Notes Worth Preserving

| Pattern | Where (file:line) | Keep / adapt for Flutter |
|---|---|---|
| **Arch "vanity mirror" motif**: arch-clipped photos with concentric bronze rings and sparkles | Splash OA:100-117; Home hero mini-arch CS:266-276; category rail CS:385-393; bridal cards CS:541; CMS banner thumb CS:315; welcome collage OA:163-174 | Signature shape. Build a reusable `ArchClipper` (full + small). Keep the 2-ring outline on splash only. |
| **Magazine-cover hero**: 400px rounded-32 card, grain overlay, Latin italic masthead «The Look of the Season», editorial Arabic headline with foil gradient line, dual CTA (solid ivory + glass) | CS:241-306 | Keep. CMS-driven image, title and subtitle. The foil text is a `ShaderMask` gradient. Respect reduced motion for ken-burns. |
| **Editorial typography pairing**: Amiri-style editorial display for titles, IBM Plex Sans Arabic UI, Latin italic wordmark eyebrows | DS showcase OA:2163-2174; eyebrows via `SectionHeading` (e.g. CS:371-376, CS:404) | Keep the pairing. Eyebrow (Latin, tracking) + Arabic title is the section-header pattern. |
| **Palette tokens**: Deep Plum #2B2028, Warm Ivory #F7F3EF, Dusty Rose #B88489, Muted Bronze #AA8065, Soft Nude #DFD2CB, Charcoal #262124, Sage Verified #2C6650 | OA:2137-2146 | Keep as semantic tokens. Fix bronze text contrast (X-4). Sage for "verified/OK", amber #94601E for warnings, red #9B3737 for destructive. |
| **Asymmetric editorial grid** (7/5 columns, mixed heights) with save bookmark and price pill | CS:446-516 | Keep for Trending. Use a staggered grid in Flutter. The price pill follows the `bookable_in_context` rule. |
| **Immersive detail hero**: 440px image, rounded-bottom 36, gradient, glass pill back button, round glass icon buttons (save/share/report), category pill + gold hairline + editorial title | CS:849-918; Brand cover CS:1571-1626 | Keep. Icon buttons need ≥48dp hit areas. |
| **Linked-service "conversion" card**: bronze border, soft bronze shadow, sparkle eyebrow, price/duration block on the leading side, branch and home chips, full-width primary | CS:998-1045 | Keep as the key conversion component. Use a neutral variant for the unlinked state (CS:1047-1073). |
| **Branch selector panel**: nude-tinted panel, chips, address/hours line | CS:979-995, CS:1643-1668, CS:2108-2122 | Keep as one shared component across Portfolio, Brand and Wizard. |
| **Sticky bottom action bar** (white 95% + blur, price on one side, CTA on the other) | CS:1117-1155, CS:1865-1883 | Keep. Respect Android gesture insets. |
| **Booking wizard stepper**: 3 thick progress bars with labels underneath, step title in the AppBar subtitle | CS:2084-2103, CS:2054-2061 | Keep. Will likely grow to 4 steps (branch/items, schedule/itinerary, review/policy, sign-in when Guest). |
| **Selectable tiles** (dark-plum selected vs ivory) for location type and date pills; bronze for the selected time slot; strikethrough unavailable slot | CS:2189-2222, CS:2262-2280, CS:2286-2303 | Keep the visual language. Unavailable slots: no reason text. |
| **Deposit card** (nude bronze panel, info icon, white inner notice) | CS:2956-2991, CS:2370-2386 | Keep as the base for the deposit state machine (M-03). |
| **Status & deposit badges** with tonal fills | DS:400-444 | Keep. Extend to the full canonical enums. |
| **Trust badges** + explanation bottom sheet | DS:515-546, OA:1792-1829 | Keep the honest-copy pattern. |
| **Bottom sheets** (title + subtitle header, rounded top) used for filters, share, reschedule, cancel, review, report, role switch | e.g. CS:1459-1528, CS:3120-3229, OA:1756-1900 | Keep as the primary secondary-flow container. |
| **Dark full-screen overlay** for sensitive flows (live selfie) with oval dashed camera frame | OA:1903-2121, OA:1985 | Keep for Model verification. |
| **Bottom nav**: 5 items, active pill with plum gradient + tiny gold dot, gold hairline on top edge, 54px items | APP:150-226 | Keep. Client labels «اكتشفي / بحث / حجوزاتي / المحفوظات / حسابي». |
| **Motion**: `animate-rise` staggered section entrances, `animate-ken-burns` hero, `card-lift`, `animate-screen` route transition, toast slide | e.g. CS:241, CS:370, CS:403, CS:435; APP:484; APP:446 | Keep subtle. Cap duration around 300ms for UI, gate behind reduced-motion, avoid ken-burns on low-end devices. |
| **Guest gentle banner** (nude panel, inline bronze tag) | CS:204-211 | Keep for Guest only. |
| **Toasts** with tonal variants (success sage, warning amber, danger red, plum default) | APP:432-452 | Keep. Copy must never claim "sent" for WhatsApp or "verified" for deposits. |
