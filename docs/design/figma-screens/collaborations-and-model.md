# Figma Make Prototype Review — Collaborations (Business side) & Model App

## 1. Header

**Scope.** Screen inventory and gap analysis for the Beauty Collaborations module: the business (Makeup Artist / Beauty Center) collaboration hub, the Model Directory, casting creation and management, multi-model sessions, agreements (rights, deliverables, payment, reviews), the repeat-collaboration invite, and the five Model tabs. The live-selfie overlay and report sheet are covered only where they affect collaboration confirmation.

**Canonical sources.** PRD v1.4 (§9 FR-CL01..22, §10 FR-S01..13, §11 FR-V01..07, §12 FR-R05, §18 AT-26/27/52, FR-RT02, FR-M05 [P1], FR-A10) and Design v1.6 (§21.1–21.13, §22, §26).

**Files reviewed (path abbreviations used in every citation):**

| Abbrev | File (under `docs/design/figma-make-source/src/`) |
|---|---|
| `CBS` | `components/screens/CollaborationsBusinessScreens.tsx` (read fully) |
| `MS` | `components/screens/ModelScreens.tsx` (read fully) |
| `OAS` | `components/screens/OnboardingAuthScreens.tsx` (only `GlobalModalsAndSheets`: report sheet 1831–1900, live-selfie overlay 1902–2121) |
| `CTX` | `store/PrototypeContext.tsx` (collaboration actions 800–1003, 1707–2338) |
| `TYP` | `types/prototype.ts` (236–410, 753–773) |
| `DS` | `components/ui/DesignSystem.tsx` (status badges 455–625) |
| `APP` | `App.tsx` (Model tabs 178–184, routes 306–335, 383–388) |
| `MOCK` | `data/mockData.ts` |

Line numbers are those reported by the Read tool on the current files.

**Drift note.** The prototype was built against PRD v1.3 / Design v1.5. Its type dictionaries do not match v1.4/v1.6. Casting status includes `OPEN`/`FILLED` (`TYP:279`). Application status lacks `WITHDRAWN`/`EXPIRED` (`TYP:312-318`). Agreement status lacks `READY_TO_CONFIRM` (`TYP:343-349`). Deliverable status lacks `DISPUTED`/`WAIVED` (`TYP:353-357`). Payment uses `TFP_EXCHANGE | PENDING | MARKED_SENT | CONFIRMED_RECEIVED` (`TYP:359`). Fulfillment lacks `CLOSED_BY_RESOLUTION` (`TYP:361`). Eligibility uses `ELIGIBLE_FOR_AGREEMENT | MANUAL_REVIEW | NOT_ELIGIBLE` (`TYP:236-241`). There is no Dispute entity at all. Most business logic lives client-side in `CTX` and bypasses the atomic confirmation gate. **Treat the prototype as a visual/IA reference only; every state machine must be rebuilt from v1.4/v1.6.**

Severity scale: **S1** = blocks launch / legal-safety violation; **S2** = wrong behaviour or a missing P0 flow; **S3** = UX/copy/consistency.

---

## 2. Screen inventory

### 2a. CollaborationsBusinessScreens (`CBS`)

| Screen ID | Component (file:line) | Role(s) | Purpose | Key UI elements & CTAs | States covered | Mapped FR IDs |
|---|---|---|---|---|---|---|
| CB-01 | `BusinessCollaborationsTabScreen` CBS:48-345 | MUA, Center (Owner) | Collaborations hub tab "التعاونات" | Title "استوديو التعاونات الإبداعية"; branch chip bar (center) 143-159; CTAs "نشر فرصة تعاون", "استكشفي الموديلز", "دعوة موديل مرة تانية…" 163-189; repeat-history dark card 191-230; disputes link "سجل النزاعات وبلاغات حقوق المحتوى" 233-247; "جلسات التصوير والاتفاقات المستقلة" list 250-291; "إعلانات الـ Casting المنشورة" list with "مراجعة الطلبات" 293-341 | Normal; no empty/loading/error/offline | FR-CL01, CL03, CL06, RT02, FR-S05 |
| CB-01a | Staff permission gate CBS:79-95 | Center non-owner staff | Block collabs for staff without delegation | `RestrictedAccessView` "صلاحية التعاونات ودليل الموديلز غير مفوّضة لهذا الحساب"; CTA switch to Owner | Denied only (no "delegated" state) | §21.2 Branch Manager, FR-S09 |
| CB-01b | Brand trust gate CBS:104-130 | MUA, Center | Explains that OTP alone is not enough | "صلاحية التعاونات ودليل الموديلز قيد التفعيل"; 4-item checklist 116-121; CTA "استيفاء المعايير وتفعيل الصلاحية الآن (محاكاة)" | Not-met only | FR-CL01, FR-S05 |
| CB-02 | `ModelDirectoryScreen` CBS:347-481 | MUA, Center | Professional Model Directory | Gate 364-385; `SearchField` 405-409; chips: hijab-style ×4 + "متاحة للتعاون الآن" 411-425; model cards (avatar, ★ collabRating, city/district/hijab, trust badge, Open-to-Collab headline, compensation pref) 427-477 | Trust gate; normal; **no empty/loading/error** | FR-CL01, CL02, FR-S05 |
| CB-03 | `ProfessionalModelProfileScreen` CBS:483-669 | MUA, Center (also Model "preview", APP:334) | Model's professional profile | AppBar subtitle "ملف موديل مهني معتمد (١٨+)" 511; Report 515-522 / Block 523-533; trust badges 557-563; bio, specialties; portfolio grid 580-599; collab reviews 601-620; sticky CTA "إرسال دعوة تعاون مهنية" 623-627 | Normal; photo verified / pending | FR-CL02, CL05, CL21, CL22, FR-S03 |
| CB-03a | Invite sheet CBS:629-666 | MUA, Center | Direct invite to a casting | Select "اختاري فرصة الـ Casting" (lists **all** castings) 636-649; prefilled note 650-655; "إرسال الدعوة الآن" | Single state | FR-CL05, CL09, CL11 |
| CB-04 | `RepeatCollaborationInviteScreen` CBS:671-1036 | MUA, Center | Rebook a past model (3-step wizard) | FR-RT02 banner 740-748; stepper 750-768. Step 1: model picker + new session fields + venue select 770-873. Step 2: compensation chips, amount, deliverables 875-927. Step 3: 4 rights checkboxes (paid/commercial OFF) + summary + "إرسال الدعوة ومسودة الاتفاق الجديد للموديل" 929-1031 | Steps 1–3; no validation/error | FR-RT02, AT-52, FR-CL06, CL15, CL16, FR-S06 |
| CB-05 | `CreateCastingCallScreen` CBS:1038-1322 | MUA, Center | Create & publish a casting | V1 venue safety banner 1085-1091; title, purpose, concept 1093-1124; slots 1/2/3 1126-1146; venue type select 1148-1159; venue name 1161-1169; compensation Paid/TFP/Negotiable 1171-1195; fee 1197-1207; "المخرجات والتاريخ" (date + deliverables) 1209-1223; default rights (4 checkboxes) 1225-1268; visibility "منشور للموديلز المسجلات" / "خاص بالدعوة المباشرة فقط" 1270-1285; CTA "نشر الفرصة للموديلز المسجلات" 1287-1317 | Single form; no draft, no validation, no pending review | FR-CL03, CL12, CL15, CL16, FR-S06, FR-S10 |
| CB-06 | `ManageCastingApplicationsScreen` CBS:1324-1568 | MUA, Center | Review applicants, shortlist, decline, offer | AppBar trailing "دعوة موديل" 1359-1367; linked-session banner "إدارة الجلسة" 1370-1388; `SegmentedTabs` الكل / المختصرة / العروض 1390-1406; empty state with demo seed 1408-1414; applicant cards with status pill 1443-1453 + CTAs "إرسال عرض واتفاق مستقل" / "قائمة مختصرة" / "اعتذار" / "فتح الاتفاق المستقل لهذه الموديل" 1460-1501 | Empty; list; filters | FR-CL05, CL06, CL09 |
| CB-06a | Decline dialog CBS:1509-1518 | MUA, Center | Decline an applicant | "الاعتذار عن طلب الموديل" + "تأكيد الاعتذار" | Confirm | FR-CL05 |
| CB-06b | Offer / proposal sheet CBS:1520-1565 | MUA, Center | Per-model offer → creates agreement v1 | "وقت التحضير والتصوير الفردي للموديل" 1528-1535; "المقابل الفردي المتفق عليه (ج.م)" 1536-1545; CTA "إنشاء وإرسال الاتفاق للموافقة" | Single | FR-CL05, CL06, CL07, CL12 |
| CB-07 | `MultiModelSessionDetailScreen` CBS:1570-1750 | MUA, Center | Shared session with N independent agreements | Dark header with status pill SCHEDULED/SESSION_COMPLETED 1595-1612; isolation notice 1614-1619; participant cards (version, status badge, fee, verification, rights summary, review state, deliverable + payment badges) 1622-1729; "إلغاء مستقل" 1716-1724; "تسجيل اكتمال يوم التصوير…" 1731-1735 | Scheduled / completed; per-agreement statuses | FR-CL06, CL10, CL20, AT-26 |
| CB-07a | Cancel-one-model dialog CBS:1738-1747 | MUA, Center | Cancel a single participant | "إلغاء مشاركة هذه الموديل بشكل مستقل" | Confirm | FR-CL10, AT-26 |
| CB-08 | `CollaborationAgreementDetailScreen` CBS:1752-2295 | Brand **and** Model (role switch via `isModelViewer` 1782) | Agreement version, rights, approvals, contact consent, deliverables, payment, review | AppBar "تفاصيل اتفاق التعاون والمخرجات" + version subtitle + Report 1816-1837; model isolation banner 1840-1848; status summary + fulfillment label 1850-1887; counter-offer note 1882-1886 | Agreement statuses via badge; eligibility block; tracks only when CONFIRMED | FR-CL07, CL08, CL11..21 |
| CB-08a | Rights matrix (in CB-08) CBS:1889-1951 | Brand, Model | 4 separate consents | 4 tappable rows "مسموح/غير مسموح" 1901-1945; multi-person warning 1947-1950 | On/off only | FR-CL15..18 |
| CB-08b | Approval & eligibility gate (in CB-08) CBS:1953-2014 | Brand, Model | Same-version approvals; triggers selfie | Approval grid 1963-1972; eligibility block 1974-1992; Model: "تأكيد الاتفاق" / "تحقق الصورة وتأكيد الاتفاق" + "اقتراح تعديل" 1994-2005; Brand: "إعادة اعتماد النسخة المعدّلة v…" 2006-2012 | Not confirmed / blocked | FR-CL07, CL08, FR-S04, FR-V01 |
| CB-08c | Phone/WhatsApp consent (in CB-08) CBS:2016-2053 | Brand, Model | Separate consent before WhatsApp | Two consent states; toggle button; "فتح واتساب" disabled until both 2042-2051 | Granted / not granted | FR-CL11, AT-27 |
| CB-08d | Deliverable track (in CB-08) CBS:2058-2113 | Brand delivers, Model receives | External-link delivery | URL field + "إرسال / تحديث رابط المخرجات الخارجي" 2082-2100; Model: "تأكيد الاستلام" / "طلب تعديل" 2102-2111 | 4 deliverable states | FR-CL19 |
| CB-08e | Payment track (in CB-08) CBS:2115-2143 | Brand payer, Model payee | Off-app payment marking | Copy 2123-2125; "تسجيل «تم إرسال المستحقات خارجياً»" 2127-2136; "تأكيد استلام المقابل المالي" 2138-2142 | PENDING / MARKED_SENT / CONFIRMED_RECEIVED | FR-CL13, CL14 |
| CB-08f | Blind review track (in CB-08) CBS:2145-2185 | Brand, Model | Mutual blind review | Submission status 2150-2153; "إرسال تقييم التعاون المهني" 2155-2166; hidden-review placeholder 2177-2181 | Not submitted / hidden / visible | FR-CL21, FR-R05 |
| CB-08g | Counter-offer sheet CBS:2190-2225 | Model only | Propose change (new version) | Amount 2198-2207; free-text note 2209-2214; "إرسال المقترح للبراند" | Single | FR-CL05, CL08 |
| CB-08h | Revision request sheet CBS:2228-2250 | Model | Request deliverable revision | Note + "إرسال طلب التعديل" | Single | FR-CL19 |
| CB-08i | Review sheet CBS:2253-2292 | Brand, Model | Star rating + note | 5 stars 2260-2270; note; "حفظ التقييم المهني" | Single | FR-CL21 |

### 2b. ModelScreens (`MS`) and related overlays

| Screen ID | Component (file:line) | Role(s) | Purpose | Key UI elements & CTAs | States covered | Mapped FR IDs |
|---|---|---|---|---|---|---|
| MD-01 | `ModelCastingsDiscoverScreen` MS:56-576 (tab "الفرص", APP:179) | Model | Home + casting discovery | Loading/error/auth-expired 86-100; offline banner 139; prototype persona switcher 141-158; Open-to-Collab + completion card 170-217; repeat-invite cards 220-268; summary strip "دعوات وطلبات / في انتظار التأكيد / استلام الصور" 271-303; portfolio strip 306-332; search 334-338; chips كل الفرص/المحفوظات/مدفوع/TFP/قابل للتفاوض 340-366; casting cards (comp pill, "فرصة مُروَّجة", "مقيّدة لمراجعة السلامة", bookmark, slots, "قدّمي على الفرصة") 368-450 | Loading, error, auth-expired, offline, empty (160-166), normal | FR-CL03, CL04, CL05, RT02, FR-M05 |
| MD-01a | Repeat-invite detail sheet MS:454-573 | Model | Accept/decline a rebook invite | FR-RT02 banner 467-471; session facts 473-497; rights grid 499-533; "اعتذار عن الدعوة" / "قبول وتوقيع العقد الجديد" 535-555; "فتح سجل الاتفاق المستقل" 557-569 | Pending / accepted / declined | FR-RT02, AT-52, CL15 |
| MD-02 | `ModelCastingDetailScreen` MS:578-786 | Model | Casting details | Report 637-652; hero 655-664; safety/moderation banner 667-694; facts (comp, date, slots, "موقع مهني موثق") 696-723; brief + deliverables 725-731; requirements 733-740; sticky CTA: restricted / already applied / "قدّمي على الفرصة (مجاناً)" 743-757 | Restricted, duplicate, normal | FR-CL03, CL05, CL09, CL22, FR-S06 |
| MD-02a | Apply sheet MS:759-783 | Model | One-tap apply + optional note | Subtitle "لا يُطلب فحص الصورة الحية عند التقديم…" 763; prefilled textarea 766-771; "إرسال التقديم الآن" | Single | FR-CL05, FR-V01, §21.4 #4 |
| MD-02b | Apply success MS:604-628 | Model | Confirmation | "تم إرسال طلبكِ بنجاح"; non-reservation copy 614-617; "متابعة حالة الطلب في «طلباتي»" / "العودة للفرص" | Success | FR-CL09 |
| MD-03 | `ModelOpenToCollabEditScreen` MS:788-876 | Model | Open to Collaborate editor | Toggle "تفعيل حالة «متاحة للتعاون» الآن" 811-821; "نبذة التوافر ونوع المشاريع المفضلة" 823-831; "الأوقات التقريبية المتاحة" 833-841; "تفضيل المقابل" 843-855; "حفظ ونشر الحالة" | Active / inactive | FR-CL04 |
| MD-04 | `ModelApplicationsScreen` MS:878-992 (tab "طلباتي") | Model | My applications & brand invitations | Tabs "تقديماتي وعروضها" / "دعوات البراندات" 895-910; empty 912-916; cards with status pill 932-948 + "مراجعة بنود الاتفاق والموافقة" / "فتح تفاصيل الاتفاق المؤكد" / "عرض تفاصيل الفرصة" 955-982 | Empty; 4 status labels | FR-CL05, CL09 |
| MD-05 | `ModelScheduleScreen` MS:994-1087 (tab "تعاوناتي") | Model | My agreements & review history | Tabs "الجلسات والمخرجات" / "التقييمات والسجل" 1012-1019; agreement cards (brand, call time, date, status, deliverable + payment badges, venue) 1028-1056; reviews list + blind-review explainer 1060-1083 | Empty (active); list | FR-CL06, CL19, CL21 |
| MD-06 | `ModelPortfolioTabScreen` MS:1090-1229 (tab "أعمالي") | Model | Portfolio management | Identity card + badges 1124-1144; "معاينة ملفي كما يراه خبراء التجميل" 1147-1157; editorial grid 1161-1182; lightbox 1185; add sheet (title, category, "رفع وإضافة إلى أعمالي") 1187-1226 | Normal; no empty state | FR-CL04, CL17, FR-V02 |
| MD-07 | `ModelProfileTabScreen` MS:1231-1498 (tab "ملفي") | Model | Profile, eligibility, privacy, settings | Identity + "لا يُعرض عنوان خاص" 1271-1290; trust + eligibility chips 1294-1303; preferences grid incl. "تفضيل الإطلالة" 1305-1320; role switch 1322-1330; model-perks card 1333-1359; eligibility section with **self-service state switcher** 1361-1400; "التحقق من الصورة مسبقاً (اختياري الآن)" + "تحققي الآن" 1402-1417; settings links (notifications, moderation, safety, privacy, help, design system) 1420-1494 | Eligibility variants; photo pending | FR-S01, S03, S04, FR-V06, V07 |
| MD-08 | Live-selfie overlay OAS:1902-2121 (triggered from CB-08b, MD-01a, MD-06, MD-07) | Model | Liveness + face match at first confirmation | Instructions + privacy bullets + explicit consent checkbox 1924-1977; camera 1980-2018; processing "جاري التحقق الآمن عبر الخادم..." 2021-2031; failed guidance + "إعادة المحاولة الآن" + "طلب مراجعة استثنائية" 2033-2066; manual review 2069-2089; success "متابعة وتأكيد الاتفاق" 2092-2114 | Instructions, camera, processing, failed, manual review, success | FR-V01, V02, V05, V07, FR-S03 |
| MD-09 | Report sheet OAS:1831-1900 (from CB-03, CB-08, MD-02) | All | Report account/casting/agreement | 4 collab reasons 1841-1845; optional details; "إرسال البلاغ ومتابعة حالة المراجعة" | Single | FR-CL22, FR-S08 |

**Count:** 9 business screens (CB-01..CB-08 plus CB-01a/b gates) with 13 significant sheets/sections, and 7 Model screens (MD-01..MD-07) with 3 sheets/sub-states plus 2 shared overlays (MD-08, MD-09). That is 16 top-level screens and 34 rows in total.

---

## 3. Per-screen findings

Format: **[TAG] Sx — finding.** Rule/FR · Evidence · **Required Flutter treatment.**

### CB-01 Collaborations hub

1. **[CONTRADICTION] S2 — Casting cards have no lifecycle status and no pending-review state.** The hub lists every casting under "إعلانات الـ Casting المنشورة" with no `DRAFT/PUBLISHED/CLOSED/CANCELLED` badge, no "قيد المراجعة" badge, and no close/cancel action. Rule 2, FR-CL03, FR-S10 · CBS:293-341. **Flutter:** keep the image card. Add a status chip driven by `casting_status`, a derived "اكتمل العدد" chip when `PUBLISHED && confirmed_slots >= model_slots`, a "قيد مراجعة الفريق" chip for first-casting review, and an overflow menu with Close/Cancel (both need confirm dialogs).
2. **[MISSING] S2 — Branch Manager delegation is binary.** Every non-owner is blocked. There is no "delegated Collaborations permission" state and no `SIGN_COLLABORATION` capability distinction. Rule 14, §21.2, FR-S09 · CBS:79-95. **Flutter:** keep `RestrictedAccessView`. Gate on server capabilities (`COLLAB_VIEW_DIRECTORY`, `COLLAB_MANAGE_CASTING`, `SIGN_COLLABORATION`) scoped to `branch_id`, not on persona. Replace the "switch to Owner" CTA with "اطلبي التفويض من المالكة".
3. **[CONTRADICTION] S2 — Trust gate can be self-cleared.** CTA "استيفاء المعايير وتفعيل الصلاحية الآن (محاكاة)" flips trust client-side. FR-CL01, FR-S05 · CBS:122-126. **Flutter:** the checklist becomes read-only progress from the server's `brand_trust_status`, and each item deep-links to fixing it. Trust is never set by the client.
4. **[PRIVACY] S3 — Disputes link counts all platform reports.** `safetyReports.length` is not filtered by brand. CBS:240. **Flutter:** show only reports where the brand is reporter or subject (server RLS).
5. **[MISSING] S3 — No empty, loading, error or offline states.** NFR · CBS:132-344. **Flutter:** add empty states for "no castings yet" (CTA "نشر فرصة تعاون") and "no sessions", skeletons, and an offline banner.
6. **[UX] S3 — Session card status is two-valued.** SCHEDULED and COMPLETED only; `CANCELLED` is missing. CBS:266-274. **Flutter:** use the canonical 3-value session status chip.

### CB-01b / CB-02 Model Directory

1. **[CONTRADICTION] S1 — The directory gate checks only the simulation flag, not brand trust.** The hub checks `simulateUntrustedBusiness || !brand.professionalAccessEnabled` (CBS:97), but the directory checks only `simulateUntrustedBusiness` (CBS:364). The route is gated only for client/guest (APP:306-310), so a Model role or an untrusted brand can open it by deep link, and staff permissions are not checked here. FR-CL01, CL02, FR-S05 · CBS:364, APP:306-315. **Flutter:** the directory and model-profile queries must be enforced server-side (RLS or RPC requires active brand trust plus the `COLLAB_VIEW_DIRECTORY` capability, and returns 403 for model/client/guest). The UI gate only mirrors the server result.
2. **[CONTRADICTION] S2 — The filter set is wrong.** Only hijab-style and "open now" filters exist. Canonical filters are city/area, work type, approximate availability, portfolio and Paid/TFP. Rule 1, FR-CL02, §21.4 · CBS:411-425. **Flutter:** keep the chip row and replace it with the canonical filters in a bottom-sheet filter panel. Do not claim AI matching.
3. **[PRIVACY]/[SAFETY] S1 — Hijab/religious-style is used as a filter and displayed on cards.** It is a sensitive personal attribute. Rule 16, PDPL · CBS:361, 390, 412, 451; TYP:253; also CBS:799, MS:1134, MS:1308, CTX:1913. **Flutter:** remove it from filters and cards pending a PDPL legal review. If legal approves, it can only be an optional, model-controlled "styling capability" field, opt-in and never filterable by default.
4. **[MISSING] S2 — No rate limiting or anti-scraping UX.** There is no pagination cap or "you reached today's search/invite limit" state. FR-CL01, FR-S08 · CBS:427-477. **Flutter:** use a paginated list and handle server 429 with a dedicated rate-limit message.
5. **[MISSING] S3 — No empty state when filters return nothing, and no loading/error state.** CBS:427-477.
6. **[UX] S3 — The rating has no sample size.** `collabRating` is shown without a count; §21.11 requires the sample size. CBS:445-448. **Flutter:** show "★ 4.8 (12 تعاون)" and hide the rating below a minimum count.

### CB-03 / CB-03a Professional model profile & invite

1. **[CONTRADICTION]/[SAFETY] S2 — "ملف موديل مهني معتمد (١٨+)" implies age verification.** The 18+ value is only a declaration. FR-S03, FR-V06 · CBS:511. **Flutter:** use copy like "ملف موديل مهني • إقرار ١٨+". Never put "معتمد" next to age.
2. **[CONTRADICTION] S2 — The invite sheet lists all castings, including other brands'.** `castings.map` is unfiltered. FR-CL05 · CBS:643-647. **Flutter:** list only this brand's PUBLISHED castings that still have free slots.
3. **[CONTRADICTION] S2 — An invite is stored as `OFFERED` with no agreement or terms.** There is no rate limit and no duplicate check. FR-CL05, rule 4 · CTX:1796-1815 (status "OFFERED" at 1809). **Flutter:** a direct invite is its own Offer record (or `OFFERED` with an attached terms summary). Enforce one active invite per model and casting server-side and apply invite rate limits.
4. **[UX] S3 — The Model "preview my profile" route shows the brand CTAs to the model herself.** She sees "إرسال دعوة تعاون مهنية" and Report/Block on her own profile. APP:334, CBS:515-534, 623-627. **Flutter:** use a read-only preview variant with no CTAs.
5. **[UX] S3 — Block is a single tap with no confirmation.** CBS:526-529. **Flutter:** add a confirm dialog explaining what blocking does, plus undo/unblock in settings.

### CB-04 Repeat collaboration invite

1. **[CONTRADICTION] S1 — Accepting a rebook invite skips the confirmation gate.** It confirms immediately when `photoVerified` is true, with no eligibility, brand-trust, conflict or slot check, and it **auto-sets `modelContactConsent: true`**. FR-RT02, AT-52, FR-CL11, FR-S04 · CTX:960-968, 990-998. **Flutter:** "accept" means "approve version v1" (`AWAITING_APPROVALS` → server gate → `READY_TO_CONFIRM`/`CONFIRMED`). Contact consent always starts false for both parties.
2. **[CONTRADICTION] S2 — It falls back to all models when the brand has no history.** The rebook flow then becomes a cold invite that bypasses the directory gate. CBS:697-698. **Flutter:** show only models with a prior **completed** agreement, and an empty state otherwise.
3. **[CONTRADICTION] S2 — Invite statuses are invented.** `PENDING_MODEL_CONSENT / ACCEPTED_NEW_AGREEMENT / DECLINED` (TYP:771) are not canonical; MS:244-257 renders them. **Flutter:** map to Offer statuses (`OFFERED`, `ACCEPTED`, `DECLINED`, `EXPIRED`, `WITHDRAWN`).
4. **[MISSING] S2 — No payer/payee, currency, due timing, or per-right duration/limits.** FR-CL12, CL15 · CBS:875-982. **Flutter:** add these fields to step 2 and a duration/limits field per right in step 3.
5. **[CONTRADICTION] S3 — Venue list includes "فندق / قاعة فعاليات رسمية".** The canonical venue list is studio/salon/professional premises; hotels need a policy decision. FR-S06 · CBS:858, 1157. **Flutter:** confirm with the policy owner. Default to studio/salon only and keep "no private homes" copy.
6. **[UX] S3 — Free-text date/time inputs.** CBS:829-845. **Flutter:** use date and time pickers that check against business hours and conflicts.
7. **[MISSING] S3 — Step 1 has no "re-check trust/eligibility" status.** **Flutter:** show the model's current eligibility status for this contract (without revealing her age) before sending.

### CB-05 Create casting

1. **[CONTRADICTION] S1 — Publishing is immediate, with no human review of a first or high-risk casting.** Status is set to `OPEN` at once. Rule 2, FR-S10, FR-A10 · CBS:1287-1317, CTX:1866. **Flutter:** "نشر" calls a server RPC that returns `PUBLISHED` or `PENDING_REVIEW` (review flag on a DRAFT). Show a "قيد مراجعة فريق السلامة قبل الظهور للموديلز" success state with the expected SLA.
2. **[CONTRADICTION] S2 — Model slots are capped at 1–3.** FR-CL06 says 1..N. CBS:1130-1144. **Flutter:** use a stepper (1..configurable max).
3. **[MISSING] S2 — Day/duration and time window are not inputs.** `timeWindow` is hardcoded "١١:٠٠ ص – ٠٥:٠٠ م" and `durationHours: 5`. Rule 2, FR-CL03 · CBS:1299, CTX:1855. **Flutter:** add date picker, start time and duration fields.
4. **[UX] S3 — Date and deliverables share one label, "المخرجات والتاريخ".** CBS:1209-1223. **Flutter:** split into two labelled fields.
5. **[MISSING] S2 — No draft save, no validation errors, no loading or failure states.** **Flutter:** add "حفظ كمسودة", inline validation and error snackbars.
6. **[SAFETY] S2 — Venue is only free text.** There is no structured address, no professional-premises attestation and no link to verified branches. FR-S06 · CBS:1161-1169. **Flutter:** pick from the brand's verified branches or enter a studio with an address plus a mandatory attestation checkbox. Admin can flag.
7. **[MISSING] S3 — Category is hardcoded; there is no work-type field (needed by the directory filters).** CBS:1295.
8. **[MISSING] S2 — No trust gate on this route.** APP:316-317 · **Flutter:** guard it with the same server trust/capability check as CB-02.

### CB-06 / CB-06a / CB-06b Manage applications & offers

1. **[CONTRADICTION] S2 — The status pill falls back to "مؤكدة بالجلسة" for any unknown status.** COUNTER_PROPOSED and anything new displays as confirmed. Rule 4 · CBS:1443-1453. **Flutter:** use an exhaustive switch over the 8 canonical statuses.
2. **[CONTRADICTION] S1 — No over-slot guard.** The brand can send unlimited offers, and confirmations never check `model_slots`. There is also no derived "اكتمل العدد" state. Rule 7, AT-26 · CBS:1476-1483, CTX:1931-1990, 2082-2122. **Flutter:** offers may exceed slots, but confirmation is an atomic server RPC that rejects over-slot. Show a "x/N مؤكدة" counter and the filled state.
3. **[CONTRADICTION] S1 — Creating an offer sets `brandContactConsent: true` and `brandApproved: true` automatically.** It does not check `SIGN_COLLABORATION` or a verified signer phone. FR-CL11, FR-S09 · CTX:1965-1972. **Flutter:** contact consent defaults to false. Brand approval happens only through an explicit "اعتماد النسخة" by a signer with the capability.
4. **[MISSING] S2 — The offer sheet omits rights, deliverables, payer/payee and the sub-time window inside the session window.** Rule 5, FR-CL06, CL12 · CBS:1527-1564. **Flutter:** use a full-height offer sheet, prefilled from casting defaults and editable per model, with validation that the call time sits inside the session window.
5. **[MISSING] S2 — No withdraw-offer, no expiry, no casting close/cancel.** **Flutter:** add "سحب العرض" (→ `WITHDRAWN`) and an expiry countdown (→ `EXPIRED`).
6. **[P1-LEAK]/[UX] S3 — "محاكاة وصول ٣ طلبات من موديلز" is a demo affordance.** CBS:1411-1413. **Flutter:** remove it. The empty state CTA should be "دعوة موديل من الدليل".
7. **[UX] S3 — `w-13 h-13` is not a valid Tailwind size, so the avatars collapse.** CBS:1432, 1639. **Flutter:** use a fixed 52dp avatar.

### CB-07 / CB-07a Multi-model session

1. **[CONTRADICTION] S2 — "إلغاء مستقل" only appears when there are more than one participant.** A single model, or the last one, can never be cancelled, and the dialog has no resource-release semantics. Rule 7, FR-CL10, AT-26 · CBS:1716-1724, 1738-1747. **Flutter:** always allow per-agreement cancel with a reason. For the last active agreement, show "سيتم تحرير موارد الجلسة المشتركة". Block release when the agreement is DISPUTED.
2. **[CONTRADICTION] S2 — One party marks the session completed with a single tap, and the session has no CANCELLED action.** §21.11 says one-sided completion is not final, and session status needs CANCELLED. CBS:1731-1735, CTX:2155-2176. **Flutter:** require confirmation. Allow it only after the session end time. The model can contest it (opening a dispute). Add "إلغاء الجلسة" with all-affected notice.
3. **[MISSING] S1 — No session amendment flow.** Changing the shared time or venue needs approvals from every affected model, an atomic swap, and keeping the old version if it fails. Rule 7, FR-CL10, AT-26. **Flutter:** add a new "تعديل الجلسة المشتركة" screen showing affected models, per-model approval status, and pending vs. active version.
4. **[UX] S3 — The DISPUTED badge reads "قيد المراجعة".** That is ambiguous with review/moderation. DS:465. **Flutter:** use "نزاع مفتوح".
5. **[MISSING] S3 — No `confirmed_slots/model_slots` counter or FILLED display in the header.** CBS:1595-1612.

### CB-08 Agreement detail (shared by Brand and Model)

1. **[CONTRADICTION] S1 — The confirmation gate can be bypassed through a counter-offer.** `proposeAgreementCounterOffer` sets `modelApproved: true` (CTX:2030), and `approveAgreementByBrand` then sets `CONFIRMED` whenever `modelApproved` is true (CTX:2132), with no verification, eligibility, conflict or slot check. An unverified, ineligible model can end up CONFIRMED. Rule 10, FR-V01, FR-S04, §4.4 · CTX:2019-2039, 2124-2140. **Flutter:** confirmation happens only through a single server RPC `confirm_agreement(version_id)` that atomically checks party eligibility, brand trust, signer capability and phone, server-verified liveness/face-match, both approvals on the same version, no calendar/resource conflict, and slot availability. It returns `READY_TO_CONFIRM`/`CONFIRMED` or a typed blocker (`ELIGIBILITY_PENDING`, `CONFIRMATION_BLOCKED`, `CONFLICT`, `SLOTS_FULL`).
2. **[CONTRADICTION] S1 — Rights rows toggle on a single tap for either party at any status, including CONFIRMED.** Each tap increments the version and auto-approves the toggling party. No diff, no confirm, no material-change dialog. Rule 5/9, FR-CL07, CL08, CL18 · CBS:1925-1944, CTX:1994-2017. **Flutter:** rights are read-only in the agreement view. "اقتراح تعديل" opens an amendment editor (rights, fee, time, deliverables). Submitting creates one new version and re-requests approval only from affected parties. Show a diff (old → new) before approving.
3. **[MISSING] S2 — No `READY_TO_CONFIRM` state, no decline-offer CTA for the model, and the brand cannot counter.** Rule 4/5 · CBS:1994-2012. **Flutter:** the model gets "موافقة" / "اقتراح تعديل" / "اعتذار"; the brand gets "اعتماد" / "اقتراح تعديل" / "سحب العرض"; once both have approved, "تأكيد" triggers the gate.
4. **[PRIVACY] S1 — The eligibility block and badge expose the "18–20" age band to the brand.** The block at 1974-1992 renders for both viewers, and `ContractEligibilityBadge` (1960, DS:600-602) prints "(١٨–٢٠)". The copy also hardcodes the legal band. Rule 10, FR-S04, FR-S07 · CBS:1960, 1977; DS:600-602. **Flutter:** the brand sees only "تأكيد الاتفاق متوقف بانتظار استيفاء متطلبات الطرف الآخر". The model sees `ELIGIBILITY_PENDING`/`ADDITIONAL_EVIDENCE_REQUIRED`/`CONFIRMATION_BLOCKED` guidance with no hardcoded age.
5. **[CONTRADICTION] S2 — Eligibility states are non-canonical.** The prototype has `ELIGIBLE_FOR_AGREEMENT, MANUAL_REVIEW, NOT_ELIGIBLE`. TYP:236-241, DS:592-616. **Flutter:** use `PENDING_REVIEW, ADDITIONAL_EVIDENCE_REQUIRED, ELIGIBLE, INELIGIBLE`, plus the `CONFIRMATION_BLOCKED` blocker.
6. **[PRIVACY] S2 — The phone-consent card shows before the agreement is confirmed, and brand consent starts as granted.** FR-CL11 says consent is offered after the agreement. Rule 8, AT-27 · CBS:2016-2053, CTX:1971, 849. **Flutter:** show the card only when `CONFIRMED`, with both consents false by default. Each party's number is revealed only to the other and only after the owner's consent. One party sharing does not imply the other; the prototype's "both required to open WhatsApp" can stay as a UX choice, but each side must be able to share independently.
7. **[CONTRADICTION] S1 — Reviews can be submitted as soon as the agreement is CONFIRMED.** That is before `SESSION_COMPLETED` and `FULFILLED`/`CLOSED_BY_RESOLUTION`. There is no 14-day fallback, no 7-day blind window, no dispute freeze, and a cancelled agreement is not excluded. Rule 11, FR-R05, FR-CL21 · CBS:2145-2166, CTX:2282-2330. **Flutter:** the review CTA appears only when the server says `review_window_open`. Show "نافذة التقييم تفتح بعد…" before that, "بانتظار تقييم الطرف الآخر حتى {date}" while blind, and "التقييم مجمّد بسبب نزاع" during a dispute.
8. **[CONTRADICTION] S2 — Payment states are non-canonical, there is no payee dispute, and the brand is assumed to be the payer.** Rule 6, FR-CL12, CL13 · CBS:2115-2143, TYP:359, DS:494-503. **Flutter:** use `NOT_APPLICABLE, AWAITING_PAYMENT, MARKED_SENT, RECEIVED_CONFIRMED, DISPUTED, REFUND_PENDING, REFUNDED`. Payer/payee come from the agreement. The payee gets "استلمت" / "لم أستلم — اعتراض". Keep the copy at 2123-2125 (manual acknowledgement, not bank-verified).
9. **[MISSING] S2 — The deliverable track has no DISPUTED/WAIVED, no URL validation, no deadline countdown, and the brand can still edit the link after RECEIVED.** Rule 6, FR-CL19 · CBS:2058-2113, TYP:353-357. **Flutter:** validate `https` URLs and make the link read-only after RECEIVED. Add "اعتراض على المخرجات" and a "التنازل عن المخرجات" (WAIVED) action that both parties must approve. Never allow a raw file upload.
10. **[MISSING] S2 — Fulfillment lacks `CLOSED_BY_RESOLUTION`, and there is no dispute entity or UI.** Rule 6 · CBS:1855-1862, TYP:361. **Flutter:** add a "فتح نزاع" CTA on the agreement and a dispute tracker (see §4).
11. **[UX] S3 — The report target type is "casting" for an agreement, and Block is missing in agreement context.** FR-CL22 · CBS:1829. **Flutter:** use `type: agreement` and add "حظر الطرف الآخر" in the overflow menu (blocking warns that it cancels unconfirmed offers only).
12. **[MISSING] S3 — Rights have no duration, limits or platforms, and there is no rights-violation report shortcut.** FR-CL15, CL18 · CBS:1889-1951. **Flutter:** show the scope/duration under each right and add "الإبلاغ عن استخدام مخالف لحقوق الصور".
13. **[MISSING] S3 — The counter-offer is free text with only an amount field.** A time change is written as prose. CBS:2190-2214. **Flutter:** use structured fields (time, fee, rights, deliverables) plus a note.
14. **[CONTRADICTION] S2 — Deliverable and payment tracks are available before `SESSION_COMPLETED`.** Gating is on `CONFIRMED` only. CBS:2056. **Flutter:** show the tracks as pending until the session ends; allow the payment track per the agreement's due timing.

### MD-01 / MD-01a Model home & discover

1. **[CONTRADICTION] S2 — Discover filters on `status === "OPEN"`.** That is non-canonical, there is no derived FILLED display, and invite-only castings are not filtered (`visibility`). Rule 2 · MS:119-127, TYP:279, 307. **Flutter:** query `PUBLISHED` with `visibility = public_pro` and exclude blocked brands. Show the "اكتمل العدد" chip when filled.
2. **[P1-LEAK] S2 — The "فرصة مُروَّجة" badge ships in P0, and the mock casting is promoted.** Rule 15, FR-M05 · MS:394-398, MOCK:1202. **Flutter:** hide it behind the `promoted_casting` flag. When on, label it "إعلان ممول" and add an info tooltip saying it carries no guarantee.
3. **[SAFETY] S3 — Moderation-restricted castings stay in the list.** They show a red badge. MS:373-377, 399-403. **Flutter:** hide restricted castings from discovery. Only show the banner to models who already applied.
4. **[UX] S3 — The prototype persona switcher "حساب المعاينة" is a debug tool.** MS:141-158. **Flutter:** remove it.
5. **[UX] S3 — The card CTA "قدّمي على الفرصة" shows even when the model has already applied.** MS:443-445. **Flutter:** show "تم التقديم" instead.
6. **[CONTRADICTION] S2 — Repeat-invite sheet: "قبول وتوقيع العقد الجديد" signs in one tap from a summary.** See CB-04 #1. MS:546-554. **Flutter:** use "مراجعة الاتفاق والموافقة", which opens CB-08 for v1.
7. **[MISSING] S3 — The repeat-invite sheet shows no expiry.** **Flutter:** add an expiry countdown.

### MD-02 / MD-02a / MD-02b Casting detail & apply

1. **[SAFETY]/[CONTRADICTION] S2 — Every model sees "بلاغ سلامة مسجل (ref)" when any report targets the casting.** The copy also says "يمكنكِ … تقييد الإعلان". Exposing an unproven report is close to auto-conviction and leaks reporter confidentiality; models cannot restrict ads. Rule 12, FR-CL22 · MS:596, 667-694. **Flutter:** show only the reporter's own report status, through the moderation center. Other models see the restriction banner only if moderation actually restricted the casting.
2. **[UX] S3 — "موقع مهني موثق" claims the venue is verified.** Only a declaration exists. FR-S06, honest badges · MS:720. **Flutter:** use "موقع مهني مُعلن (استوديو/صالون) — لا مساكن خاصة" unless the venue is actually verified.
3. **[MISSING] S2 — No withdraw-application action.** Rule 4 · MS:743-757, 878-992. **Flutter:** add "سحب الطلب" (→ `WITHDRAWN`) on the applied state and in MD-04.
4. **[MISSING] S3 — No closed/filled/cancelled casting state on detail.** Only the restricted state exists. MS:743-757. **Flutter:** disable apply with the reason.
5. **[MISSING] S3 — No apply rate-limit or anti-spam message.** Only a duplicate check exists, at CTX:1771-1777. **Flutter:** handle server 429 with "وصلتِ للحد اليومي للتقديم".
6. **[UX] S3 — The note is prefilled with sample text and has no label or character limit.** MS:599-601, 766-771. **Flutter:** use an empty optional field labelled "رسالة قصيرة (اختياري)" with a 280-character limit.
7. OK: no selfie at apply (MS:763), and the non-reservation copy (MS:614-617) is correct. Keep both.

### MD-03 Open to Collaborate editor

1. **[MISSING] S2 — Areas are not editable** (`preferredZones` is passed through unchanged). There is no project-type field, and bio is merged into the headline. Rule 3, FR-CL04 · MS:823-831, 860-866. **Flutter:** add project-type chips, an area multi-select, approximate availability (day parts or weekdays), compensation type, and a bio with a character limit. Keep the activate toggle.
2. **[MISSING] S3 — No portfolio picker for the open call (§21.4 #3), and no preview of who can see it.** **Flutter:** add an "يظهر للبراندات المعتمدة فقط" info row (already in the subtitle at MS:806) and a portfolio selection.

### MD-04 Applications

1. **[CONTRADICTION] S1 — DECLINED and COUNTER_PROPOSED both display as "قيد المراجعة".** A model is told a declined application is still under review. Rule 4 · MS:941-947. **Flutter:** use an exhaustive status map with the canonical Arabic labels for all 8 statuses.
2. **[MISSING] S2 — Direct invitations have no Accept/Decline.** An invite without `agreementId` only offers "عرض تفاصيل الفرصة". FR-CL05 · MS:955-982, CTX:1809. **Flutter:** an invite card shows the terms summary with "قبول ومراجعة الاتفاق" / "اعتذار".
3. **[MISSING] S2 — No withdraw action, no expiry display, no WITHDRAWN/EXPIRED filter.** **Flutter:** add a "منتهية/مسحوبة" segment or chips.

### MD-05 My collaborations

1. **[PRIVACY] S1 — The review history shows reviews written by any model.** The filter `r.toId === activeModelId || r.fromRole === "model"` exposes other models' reviews. FR-S07, §3.3 · MS:1001-1003. **Flutter:** show only reviews about her (`to_user_id = me`) and reviews by her (`from_user_id = me`), with RLS.
2. **[UX] S3 — The card title is the call time, not the session or casting title.** MS:1037-1039. **Flutter:** show the title, then date and personal call time.
3. **[MISSING] S3 — Pending, confirmed, completed and cancelled agreements are mixed in one list, with no calendar view.** **Flutter:** split by status ("بانتظار موافقتي", "مؤكدة", "منتهية/ملغاة").
4. **[MISSING] S3 — Blind reviews pending reveal are not shown in history.** **Flutter:** show "تقييمكِ محفوظ وسيُنشر عند…".

### MD-06 Portfolio

1. **[MISSING]/[CONTRADICTION] S2 — Adding to the portfolio has no rights check for collaboration photos.** There is no image picker, no "this photo comes from collab X with PORTFOLIO consent" link, and no multi-person consent. FR-CL15, CL17, §21.8 · MS:1187-1226. **Flutter:** use an image picker. If the image is tagged to a collaboration, require a matching `PORTFOLIO` grant for every person shown.
2. **[PRIVACY] S2 — Hijab style is shown on the identity card.** Rule 16 · MS:1134.
3. **[MISSING] S3 — No empty state when the portfolio has no items.** MS:1161-1182.
4. OK: "إضافة صور الأعمال العادية لا تتطلب إعادة فحص السيلفي" (MS:1191) and selfie storage stays separate (FR-V02). Keep.

### MD-07 Profile

1. **[CONTRADICTION] S1 — The model can set her own contract-eligibility state.** The chip row calls `setModelContractEligibility`. FR-S01, S04 · MS:1377-1391, CTX:1707-1715. **Flutter:** remove it. The state is read-only from the server, with per-state guidance and a CTA ("رفع مستند إضافي" for ADDITIONAL_EVIDENCE_REQUIRED, "تواصل مع الدعم" for CONFIRMATION_BLOCKED).
2. **[CONTRADICTION] S2 — The copy hardcodes the 18–20 band and "PRD §10.1".** MS:1365, 1370-1374. **Flutter:** use user-facing copy with no legal citation and no hardcoded age; the age band comes from config.
3. **[PRIVACY] S2 — "تفضيل الإطلالة: محجبة/…" is shown.** Rule 16 · MS:1305-1309.
4. **[UX] S3 — The design-system link is prototype-only.** MS:1482-1494. **Flutter:** remove it.
5. OK: optional early selfie (MS:1402-1417) matches §4.3; "لا يُعرض عنوان خاص" (MS:1284) is good.

### MD-08 Live-selfie overlay

1. **[CONTRADICTION] S1 — Success confirms the agreement client-side.** `completeLiveSelfieSuccess` sets `photoVerified = true` locally and flips the agreement to CONFIRMED. FR-V01, rule 10 · OAS:2104-2112, CTX:2049-2080. **Flutter:** the provider result is verified server-side (signed webhook or token). The app then calls the confirmation gate RPC and shows its result. The CTA should read "متابعة" (not "تأكيد الاتفاق") until the gate passes.
2. **[MISSING] S2 — Failure allows unlimited retries, with no attempt counter, cooldown or `CONFIRMATION_BLOCKED` end state.** No expiry or re-check path either. Rule 10, FR-V05, V07 · OAS:2033-2066. **Flutter:** show "المحاولات المتبقية اليوم: n" and a cooldown timer. After the limit, show a blocked state with support and report options; browsing and applying stay available. Never use permanent-reject wording.
3. **[SAFETY] S2 — "طلب مراجعة استثنائية" offers manual review unconditionally.** FR-V07 allows it only when assurance is equivalent. OAS:2058-2065. **Flutter:** show this option only when the server says an eligible fallback exists.
4. OK: the explicit consent checkbox (1956-1967), the "not ID / not age" copy (1935-1937), "never shown in portfolio" (1943-1945), and "account not restricted, keep browsing" (2041-2042) are correct. Preserve them.

### MD-09 Report sheet

1. **[MISSING] S3 — No Block option next to Report, no reasons for no-show/harassment/rights violation in posts, and no evidence attachment.** FR-CL22, FR-S08 · OAS:1841-1845. **Flutter:** add the reason set by target type, a "حظر هذا الحساب أيضاً" checkbox, and optional evidence (screenshot or link).
2. OK: "دون إدانة آلية منفردة" (OAS:1836).

### Cross-cutting

- **[A11Y] S2 — Clickable `div`s have no role or keyboard support.** Session cards CBS:258-262, directory cards CBS:428-433, rights rows CBS:1926-1931, casting cards MS:370-378, repeat-invite cards MS:220-224, agreement cards MS:1028-1033. **Flutter:** use `InkWell` with a `Semantics(button: true, label: …)`.
- **[A11Y] S3 — Unlabelled inputs.** Textareas at CBS:650, 2209, 2234, 2271 and MS:766 have no `<label>`; star buttons CBS:2262 have no `aria-label`. **Flutter:** add `labelText` and per-star semantics labels like "٤ من ٥".
- **[A11Y] S3 — Text sizes of 10–11px** (e.g. CBS:203, 1640; MS:277-279). **Flutter:** minimum 12sp and support text scaling up to 200%.
- **[A11Y] S3 — Rights state is shown by colour and text only, using a div toggle** (CBS:1937-1942). **Flutter:** use `Switch` semantics once rights become editable in the amendment editor.
- **[UX] S2 — Only MD-01 handles loading, error, offline and auth-expired** (MS:86-100, 139). Every other collab screen is missing them. NFR · **Flutter:** use a shared `AsyncStateView` on every collab screen.
- **[A11Y] S3 — Mixed LTR terms in RTL** (e.g. "Casting", "TFP", "v{n}"). **Flutter:** wrap them in `Directionality`/bidi isolates. URLs are already `dir="ltr"` at CBS:2070 and 2086.

---

## 4. Missing screens / states required by the docs

Each item below was checked against the files reviewed.

| # | Required screen/state | Status in prototype | Evidence | Source |
|---|---|---|---|---|
| 1 | Casting **pending human review** (first or high-risk brand) | **Absent.** Publishing goes straight to `OPEN` | CTX:1866; CBS:1287-1317 | FR-S10, FR-A10 |
| 2 | Casting lifecycle: Draft, Close, Cancel, derived "اكتمل العدد" | **Absent** | CBS:293-341; TYP:279 | FR-CL03, rule 2 |
| 3 | Withdraw application (model) / withdraw offer (brand) | **Absent** | MS:743-757, 955-982; CBS:1460-1501 | FR-CL05, §21.5 |
| 4 | Offer/application **EXPIRED** display | **Absent** (no status) | TYP:312-318 | §21.5 |
| 5 | Model **decline offer/agreement** | **Absent.** Only approve or counter | CBS:1994-2005 | FR-CL05 |
| 6 | Accept/decline a **direct invitation** | **Absent** | MS:970-982 | FR-CL05 |
| 7 | Eligibility **blocked** (`ELIGIBILITY_PENDING`, `ADDITIONAL_EVIDENCE_REQUIRED` upload, `CONFIRMATION_BLOCKED`) | **Partial.** A generic red block, a self-set state, and no evidence-upload screen | CBS:1974-1992; MS:1377-1399 | FR-S04, FR-V07 |
| 8 | Verification failure with **rate limit / cooldown / blocked** state; expiry re-check | **Partial.** Retry exists; no limits, no expiry | OAS:2033-2089 | §4.3, FR-V05, V07 |
| 9 | `READY_TO_CONFIRM` + atomic confirm result (conflict / slots full) | **Absent** | CTX:2082-2140 | §4.4, FR-CL09, AT-26 |
| 10 | Phone-consent flow **after confirmation**, per party, revocable, one-directional reveal | **Partial.** Shown pre-confirmation, brand pre-consented, both required | CBS:2016-2053; CTX:1971, 968 | FR-CL11, AT-27 |
| 11 | **Dispute** open / track (agreement, deliverable, payment, no-show) with `OPEN/UNDER_REVIEW/RESOLVED/REJECTED` + resolution code | **Absent** (no entity) | TYP:343-395 | rule 6, §21.11 |
| 12 | **Payment dispute** ("لم أستلم") and refund states | **Absent** | CBS:2115-2143 | FR-CL13 |
| 13 | **Deliverable waive** / deliverable dispute | **Absent** | TYP:353-357 | FR-CL19 |
| 14 | **Agreement amendment diff view** (old vs. new version, who must re-approve) | **Absent.** Rights tap-toggle with silent version bump | CBS:1925-1944; CTX:1994-2017 | FR-CL07, CL08, CL18 |
| 15 | **Session amendment approvals** (shared time/venue change, affected models, atomic swap, old version retained) | **Absent** | CBS:1570-1750 | FR-CL10, AT-26 |
| 16 | **Cancel agreement** with reason, last-participant resource release, DISPUTED non-release; **cancel session** | **Partial.** Only when there are more than one participant, no reason, no session cancel | CBS:1716-1747 | FR-CL10, AT-26 |
| 17 | **Review blind-wait** & window states (opens-after, waiting-for-other until date, frozen by dispute, escalation) | **Partial.** Hidden-review text only; window not enforced | CBS:2145-2185 | FR-R05, FR-CL21 |
| 18 | **Report/Block in collaboration context** (agreement & session overflow, rights-violation report) | **Partial.** Report on profile, casting and agreement (wrong type); Block only on the brand-side model profile | CBS:515-534, 1822-1835; MS:637-652 | FR-CL22, FR-CL18, FR-S08 |
| 19 | **Brand trust-gate not met** screen for business | **Present** (CB-01b, CB-02 gate) but self-clearable and missing on create-casting and deep links | CBS:104-130, 364-385; APP:306-317 | FR-CL01, FR-S05 |
| 20 | Branch Manager **delegated** collab permission state and signer (`SIGN_COLLABORATION`) gate | **Absent** (binary owner/non-owner) | CBS:79-95 | §21.2, FR-S09 |
| 21 | Directory **rate-limit reached** state; invite limit | **Absent** | CBS:347-481 | FR-CL01, FR-S08 |
| 22 | Signer phone-not-verified block for brand approval | **Absent** | CBS:2006-2012 | FR-S09 |
| 23 | Portfolio upload **rights-check** for collaboration images (multi-person) | **Absent** | MS:1187-1226 | FR-CL15, CL17 |
| 24 | Offline / error / loading states on all collab screens except MD-01 | **Absent** | — | NFR |
| 25 | Rebook: re-check trust/eligibility status shown before sending | **Absent** (copy only) | CBS:740-748 | FR-RT02 |

---

## 5. Visual identity notes worth preserving

- **Palette tokens used consistently:** plum `#2B2028`, ink `#262124`, bronze/caramel `#AA8065`, linen `#F7F3EF`, sand border `#DFD2CB`, blush `#F4ECE5`, muted text `#6E6268`. Semantic colours: success `#2C6650`/`#E9F3EE`, warning `#94601E`/`#FAF1E4`, danger `#9B3737`/`#FAEDED`, rose `#8D545A`/`#F3E7E8` (DS:455-503; CBS:144, 1085, 1975).
- **Dark "grain" hero cards** with a gradient and an animated `Sparkle` eyebrow: the repeat-collab card (CBS:192-230) and the model status card with `light-bloom` (MS:170-217). Keep these as signature surfaces.
- **Editorial typography:** `font-editorial` for big titles (CBS:199, 550, 1605; MS:424, 611) and a spaced-caps `font-wordmark` English tag (CBS:547-549; MS:1279-1281).
- **Casting cover cards:** a 144–176dp image with a bottom plum gradient, overlaid title and pill chips (CBS:303-319; MS:379-428).
- **Asymmetric portfolio grid:** the first item spans 2 columns at 256dp, the rest are 192dp, with gradient captions (CBS:583-597; MS:1161-1181).
- **Status-chip vocabulary:** rounded-full pills, 11px, pastel background with dark text (DS:455-503). Keep the shape, swap in the canonical dictionaries.
- **Honest trust badges** that open an explanation on tap: phone / photo / photo-pending (DS:515-558). Keep the wording "تم التحقق من الصورة" and never add age or identity wording.
- **Safety/notice banners:** an icon plus a short bold lead-in (CBS:741-748, 1085-1091, 1615-1619, 1840-1848). Good tone; keep it.
- **Isolation banner** "تظهر لكِ هنا بنودكِ وأجركِ ووقتكِ الخاص فقط" (CBS:1844-1846). Keep it in the model's agreement view.
- **Three-step stepper bars** (CBS:750-768) are reusable for the casting-create and amendment flows.
- **Sticky bottom CTA bar** with translucent white and backdrop blur (CBS:623-627; MS:743-757).
- **Selfie overlay** (OAS:1904-2121): full-screen plum, oval dashed camera frame (OAS:1985) and calm guidance bullets. This is a strong, privacy-respectful pattern.
- **Copy worth reusing verbatim:** "التقديم مجاني دائماً • لا يظهر ملفكِ للعميلات" (MS:207); "طلب التقديم لا يحجز وقتكِ في التقويم…" (MS:614-616); "المدفوعات تتم خارج التطبيق. يضع الدافع «أرسلت» ويؤكد المستلم وحده «استلمت»" (CBS:2124); the multi-person rights warning (CBS:1948-1949); the FR-RT02 non-carryover banner (CBS:744-746; MS:468-470).
