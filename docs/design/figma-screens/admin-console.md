# Admin Console — Screen Inventory & Gap Analysis (Figma Make prototype vs. canonical specs)

| Item | Value |
|---|---|
| Source reviewed | `docs/design/figma-make-source/src/components/admin/*` (6 files), `src/data/adminAndRetentionData.ts`, `src/types/prototype.ts`, plus behaviour in `src/store/PrototypeContext.tsx` and the shell in `src/App.tsx` / `src/components/overview/UnifiedProjectOverview.tsx` |
| Canonical references | PRD v1.4 §14 (FR-A01..A10), §14.1 (FR-A11..A25), §14.3 (non-overridable limits), §33; Design v1.6 §13 command table (lines 468-482), §39.1-§39.5 (lines 1048-1112) |
| Review date | 2026-11-20 |
| Scope | Desktop web admin for the Platform Owner and authorized internal staff only. Not for brand owners, branch managers, models, or clients. Supabase-only backend. |

> **Drift note.** The prototype was generated against **PRD v1.3 / Design v1.5** (`App.tsx:619`, `App.tsx:798`, `App.tsx:626`). Since then, v1.4/v1.6 have **narrowed the admin P0 scope**. Six staff roles became two (FR-A19, Design §39.1). Campaign Builder, segmentation, scheduled messages, cohorts, bulk grants, targeted rollout, and CMS scheduling/review were moved to P1. The prototype still presents all of these as live. **Treat the prototype as a visual reference only.** Its role model, the set of P0 surfaces, and several actions must change before implementation. File references use `File.tsx:line` under `src/`. Unless noted, `.tsx` files are in `src/components/admin/`.
>
> **Shipping note.** In the prototype, the admin console lives in the **same React bundle** as the Android prototype and the P2 Commerce roadmap (`App.tsx:26-28`, `App.tsx:833-861`). A user can reach the admin console without logging in: `UnifiedProjectOverview.tsx:57-60` and `:116-118` call `setAdminAuthStage("authenticated")` directly. The real admin must be a **separately deployed web app** (Design §39 line 1049, PRD §14 line 407).

---

## 2. Screen inventory

Legend for "States covered": L = loading, E = empty, Er = error, PD = permission-denied, C = confirmation, R = reason captured, AT = audit timeline. "—" means the prototype has none of these states.

| Screen ID | Component (file:line) | Admin role(s) (as prototyped) | Purpose | Key UI elements & actions | States covered | Mapped FR IDs |
|---|---|---|---|---|---|---|
| AD-01 | Login — `AdminAuthScreens.tsx:160-285` | Any staff (role picked **before** login, `:210-229`) | Internal staff sign-in | Plum editorial column + trust bullets, role `<select>` "اختر دور الموظف للمحاكاة قبل الدخول", corporate email, password, CTA "متابعة إلى التحقق الثنائي (MFA)", preview links to 403 / session-expired states | — (no Er for bad credentials, no lockout) | FR-A10, FR-A19, FR-A25 |
| AD-02 | MFA challenge — `AdminAuthScreens.tsx:96-158` | Any staff | TOTP challenge (AAL2) | 6-digit TOTP field (pre-filled `"492810"`, `:21`), AAL2 pill, note saying no `service_role` key is stored in the browser, CTA "تأكيد الرمز والدخول للوحة الإدارة", back | Button disabled until 6 characters entered (`:146`); no Er/lockout | FR-A10, FR-A19, FR-A25 |
| AD-03 | Unauthorized (403) — `AdminAuthScreens.tsx:25-60` | Non-member | Blocks users with no admin membership | "HTTP 403 • UNAUTHORIZED_ADMIN_ACCESS", headline "وصول غير مصرح به للوحة الإدارة الداخلية", note that the attempt was audited, return to login | PD | FR-A10, FR-A04 |
| AD-04 | Session expired — `AdminAuthScreens.tsx:62-94` | Any staff | Re-authentication after idle timeout or role change | Headline "انتهت صلاحية الجلسة الإدارية المحمية", buttons "تبديل حساب الموظف" / "إعادة تأكيد رمز MFA" | Er-like state | FR-A19 |
| AD-05 | Console shell — `AdminConsoleApp.tsx:209-424` | All 6 roles | RTL sidebar navigation for 14 sections, top header, permission banner | Collapsible plum sidebar (`:212-299`) with grouped items (`:47-146`). Footer: "إعادة فحص رمز MFA" / "شاشة دخول الإدارة". Header pill "ADMIN & GROWTH CONSOLE". **Live role switcher** `<select>` (`:320-335`). Static "MFA نشط (aal2)" pill (`:336-338`). Global RBAC deny banner (`:400-418`) | PD (global banner only) | FR-A19, Design §39.5 |
| AD-06 | Executive overview — `AdminDashboardAndUsers.tsx:39-334` | All | Platform health and KPIs | "DEMO DATA" pill (`:74-76`), range toggle 7d/30d/pilot that **scales fake numbers** (`:54-66`), 4 KPI drill-down cards (`:115-181`), Paid-MRR card (`:184-199`), grants card, campaigns + "٧٨٪ احتفاظ مهني" (`:223-241`), critical alerts (`:245-287`), Supabase health card (`:289-330`), "معاينة حساب «نور الشافعي» في أندرويد" (`:307-317`) | — | FR-A11, FR-A05, FR-A09, FR-A20 |
| AD-07 | Users & accounts list — `AdminDashboardAndUsers.tsx:337-567` | All (restrict gated to OWNER/T&S/OPS, `:450-451`) | Unified account search | Search by name/ID/area with Arabic normalization (`:441-446`), role chips (`:482-497`), table with columns account/ID, role, area, verification summary, grant, status, "فتح الملف (٨ تبويبات)" | E: none (an empty table just renders blank) | FR-A12, FR-A02 |
| AD-08 | Account 360 detail (8 tabs) — `AdminDashboardAndUsers.tsx:570-891` | All | Privacy-scoped account view | Header actions "منح ٩٠ يوماً Pro مجاناً" (brand only, `:581-595`) and "تقييد / تعليق" / "استعادة الحساب" (`:597-617`). Tabs (`:630-640`): overview + internal notes (`:658-720`), profile, activity, benefits + revoke (`:764-812`), campaigns, verification summary (`:837-851`), moderation history, admin log (`:871-888`) | E (per tab), PD via banner | FR-A12, FR-A02, FR-A16, FR-A18, §14.3 |
| AD-09 | Sensitive-action confirm modal — `AdminAuthScreens.tsx:288-358` (used at `AdminDashboardAndUsers.tsx:893-932`) | Caller | Reason capture + optional two-person approval note | Title, description, amber "Two-Person Approval" note (`:321-326`), mandatory reason textarea **pre-filled** (`:305`), cancel/confirm; confirm disabled when reason has fewer than 5 characters (`:345`) | C, R | FR-A04, FR-A06, FR-A19 |
| AD-10 | Professionals & brands — `AdminDashboardAndUsers.tsx:938-1025` | All | Brand/branch readiness overview | Brand cards: avatar, type, branch count, active services, model-gate status, grant badge, team count, "إدارة البراند والمزايا" (opens AD-08) | — | FR-A11, FR-A12 |
| AD-11 | Models (privacy-protected) — `AdminDashboardAndUsers.tsx:1028-1113` | All view; OWNER/T&S toggle (`:1032`) | Model eligibility oversight | Model cards with avatar, public district, `ContractEligibilityBadge`, photo-verified status, completed collaborations, **"تحديث حالة الأهلية (للمخولين فقط)" toggle** (`:1085-1105`) | PD via banner | FR-A02, FR-A03, §14.3 |
| AD-12 | Bookings & collaborations oversight — `AdminDashboardAndUsers.tsx:1116-1271` | All | Read-only booking and agreement ledgers | Sub-tabs: bookings (`:1155-1207`) showing code, brand/branch, origin badge, slot, total, booking + deposit status, link "اختبار منع تعديل العربون". Agreements (`:1208-1267`) showing version, status, compensation, paid-ads permission, link "اختبار منع تعديل الحقوق" | PD demo links only | FR-A11, §14.3 |
| AD-13 | CMS editor + live Android preview — `AdminCmsAndModeration.tsx:33-432` | Prototype: OWNER/CONTENT_MANAGER/OPS (`adminAndRetentionData.ts:70,93`) | Banners, collections, tips | Item list with status pills (`:164-204`). Editor: placement, **audience**, title, subtitle, badge, area, licensed-image picker, rights checkbox, **scheduled date** (`:206-363`). Actions "حفظ كمسودة" / "جدولة النشر" / "اعتماد ونشر الآن" (`:347-362`). 393px RTL phone preview (`:366-428`) | PD (store); no C, no AT | FR-A13, FR-A14, FR-A21 |
| AD-14 | Moderation queue — `AdminCmsAndModeration.tsx:435-547` | Prototype: OWNER/T&S/OPS (store gate) | Safety case triage | Category chips (`:490-505`): all / first casting / unsafe / rights / appeals+recovery. Queue cards with code and raw-English severity+status pill (`:528-538`) | — | FR-A01, FR-A10, FR-A03 |
| AD-15 | Case detail & decision panel — `AdminCmsAndModeration.tsx:549-639` | as AD-14 | Review evidence and decide | Masked reporter (`:559-562`), summary, first-casting guard note (`:574-580`), evidence list, decision note (**pre-filled**, `:441-443`), decision buttons approve / request changes / restrict / reject (`:609-622`), case timeline (`:625-638`) | AT (case-level), R (free text) | FR-A01, FR-A10, FR-A14, FR-A06 |
| AD-16 | Campaigns list — `AdminGrowthAndPlans.tsx:438-487` | Prototype: OWNER/GROWTH | Campaign table | Columns: name+area, benefit, invites → claimed → activated, **week-4 return**, **budget/spend**, status (raw enum) | — | FR-A15, FR-A20 (P1), FR-A22 (P1) |
| AD-17 | 7-step Campaign Builder wizard — `AdminGrowthAndPlans.tsx:129-436` | OWNER/GROWTH | Multi-step campaign creation | Steps: info, audience, eligibility, benefit, duration, budget, approval (`:146-154`). "اعتماد ونشر الحملة الآن" (`:403-431`) | — | FR-A15 (builder is P1) |
| AD-18 | Founder invites generator & table — `AdminGrowthAndPlans.tsx:489-658` | OWNER/GROWTH | Issue/revoke codes, simulate claim | Form fields: campaign, target role (**includes model**, `:531`), area, internal hint, "توليد رابط دعوة" (`:552-567`). Table: code + full URL, campaign, claimant/attribution, status. Actions "تأكيد الأهلية ومنح Pro" (`:621-633`), "إلغاء الكود" (`:634-640`), copy | — | FR-A15, FR-A16, FR-A25 |
| AD-19 | Entitlement governance & effective-entitlement preview — `AdminGrowthAndPlans.tsx:664-822` | All | Explain Trial vs Grant vs Paid; preview a brand's effective tier | Three entitlement cards (`:727-757`), precedence rule (`:720-722`), brand picker + effective-entitlement card (`:762-807`), "افتح شاشة مزايا هذا البراند في بروتوتايب أندرويد" (`:809-821`) | — | FR-A08, FR-A18, FR-A24 |
| AD-20 | Manual grant issuer — `AdminGrowthAndPlans.tsx:824-905` | Prototype: OWNER/GROWTH/OPS (`canIssueSingleGrant`) | Single-target grant | Target select (brands + models optgroups, `:832-851`), duration 30/60/90 (`:854-863`), reason (`:866-873`), "معاينة وتأكيد إصدار المنحة المجانية (٠ ج.م)" (**no preview, issues immediately**, `:875-903`) | PD (store) | FR-A16, FR-A24 |
| AD-21 | Grants ledger + grant detail — `AdminGrowthAndPlans.tsx:908-1063` | as AD-20 (extend restricted to roles with `canApproveBulkOrExtend`) | Grant lifecycle | Status filter chips, grant cards (`:929-951`). Detail panel shows benefit type, source, start/end, issuer, approver, reason (`:968-991`). Actions "تمديد +٣٠ يوماً" (`:994-1007`), "محاكاة انتهاء المدة الآن" (`:1011-1017`), "سحب المنحة بسبب" (`:1018-1030`), "إعادة تفعيل العرض التوضيحي" (`:1034-1042`). Immutable history (`:1045-1060`) | AT (per grant), PD (store) | FR-A16, FR-A17, FR-A18 |
| AD-22 | Analytics & retention — `AdminAnalyticsSettingsAudit.tsx:27-231` | All | BI funnel + cohorts | "DEMO ANALYTICS" pill, role/campaign filters, 6-step funnel including "اشتراك مدفوع" (`:142-161`), cohort retention table (`:164-198`), monetization integrity cards (`:201-228`) | — | FR-A20 (P1), FR-A09, FR-A11 |
| AD-23 | Notifications & re-engagement — `AdminAnalyticsSettingsAudit.tsx:233-383` | Prototype: OWNER/GROWTH/OPS | Marketing push composer + templates | Composer fields: title, **free-text segment**, body. Guardrails box (quiet hours / cap / opt-out), "تشغيل فحص مسبق (Dry-Run)", "اعتماد وجدولة الإرسال" (`:304-337`). Templates/jobs list (`:340-379`) | — | FR-A22 (P1), Design §39.5 P0 transactional prefs |
| AD-24 | Staff & permissions (RBAC) — `AdminAnalyticsSettingsAudit.tsx:385-595` | OWNER (store gate) | Staff invites, role change, matrix | Invite form with **all 6 roles** (`:466-517`), staff cards with static "MFA مفعل" and inline role `<select>` (`:520-551`), 6-column RBAC matrix (`:555-592`) | PD (store) | FR-A19, FR-A10 |
| AD-25 | Audit log — `AdminAnalyticsSettingsAudit.tsx:598-688` | All | Append-only event viewer | Search (`:629-638`), event cards: action code, Arabic label, time + request ID, actor+role, target, approval ref, reason, BEFORE/AFTER (`:640-683`) | E: none | FR-A04, FR-A19 |
| AD-26 | Settings & feature flags — `AdminAnalyticsSettingsAudit.tsx:690-800` | OWNER (store gate) | Flags + architecture card | Flag rows: key, stage•environment, title, description, "مفعل (N٪)", toggle; locked safety flag (`:708-755`). Supabase architecture explainer (`:758-797`) | PD (store) | FR-A21, FR-A05 |
| AD-27 | Guided "12 required admin flows" drawer + strip — `AdminConsoleApp.tsx:342-398`; data `adminAndRetentionData.ts:987-1078` | Prototype tooling | Demo navigation (Section 25 of v1.3) | Flow cards, active-flow strip with `prdRef` | n/a | Prototype-only; **must not ship** |

**Count:** 27 screen IDs. That is 4 auth gates, 1 shell, 17 section screens/panels, 4 major modals/panels inside sections (AD-08, AD-09, AD-15, AD-17), and 1 prototype-only tool. There is **no publish-confirmation dialog, no grant-preview dialog, and no case-assignment drawer**. These are covered in §4.

---

## 3. Findings per screen

Severity: **Critical** (violates a non-overridable rule or a security boundary) / **High** (P0 requirement broken or P1 shipped as live) / **Medium** / **Low**.
"Required treatment" describes what the real admin must do. The visual language (plum sidebar, ivory cards, pills, editorial headings) can be kept.

### 3.0 Cross-cutting (every screen)

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| X-1 | [CONTRADICTION] | Critical | FR-A19, Design §39.1 (line 1063) | `AdminStaffRole` has 6 values (`prototype.ts:544-550`); `ADMIN_ROLE_META` defines GROWTH_MARKETER, CONTENT_MANAGER, OPS_MANAGER, FINANCE_ANALYST (`adminAndRetentionData.ts:50-108`); seeded staff use them (`:670-719`) | P0 enum = `OWNER_SUPERADMIN`, `TRUST_SAFETY` only. Remove the other 4 roles from role selectors, the matrix, seed data, and audit-actor labels. Keep their designs in a "P1 roles" spec, not in the build. |
| X-2 | [SECURITY] | Critical | FR-A19, FR-A25, Design §39.2 security design (line 1079) | Header role switcher (`AdminConsoleApp.tsx:320-335`); pre-login role picker (`AdminAuthScreens.tsx:210-229`); the audit actor is derived from the currently selected role (`PrototypeContext.tsx:2357-2360`, `:2378`) | The role is **server-derived** from `admin_staff_memberships` + `admin_permission_grants` on every command, never chosen client-side. Remove both selectors. Audit `actor_id` comes from the verified JWT inside the Edge/RPC. |
| X-3 | [SECURITY] | Critical | FR-A04 | `requestId` and timestamp are generated in the browser (`PrototypeContext.tsx:2374-2376`) | `request_id`, `occurred_at`, actor, and before/after values are produced server-side inside the same transaction as the mutation (append-only `audit_events`). The UI only reads them. |
| X-4 | [CONTRADICTION] | High | Design §39.5 (line 1112) | No admin file imports `EmptyStateView`/`LoadingSkeletonView`/`ErrorStateView`/`RestrictedAccessView`/`ConfirmationDialog` (grep: 0 hits in `components/admin`). Sections render fully for every role and are only blocked by the post-action banner (`AdminConsoleApp.tsx:400-418`) | Every page needs: safe search, loading skeleton, empty state, error + retry, a **page-level permission-denied state** (render nothing sensitive when the role lacks read scope), confirmation, mandatory reason on destructive actions, and an audit timeline. Visually separate read-only audit facts from actions. |
| X-5 | [UX] | Medium | Design §39.5 | Reason fields are **pre-filled** with generic text: `AdminAuthScreens.tsx:305`, `AdminCmsAndModeration.tsx:441-443`, `AdminGrowthAndPlans.tsx:688-690`; extend/revoke reasons are hard-coded (`AdminGrowthAndPlans.tsx:1001`, `:1024`, `AdminDashboardAndUsers.tsx:797`) | Reasons start empty. Use a reason-code picklist plus free text (minimum length), with no defaults. |
| X-6 | [SECURITY] | High | PRD §14 (line 407), Design §39 (line 1049) | Admin, Android prototype, and Commerce roadmap share one bundle (`App.tsx:26-28`, `:858-866`); admin reachable with auth bypassed (`UnifiedProjectOverview.tsx:57-60`, `:116-118`); "open in Android" jumps (`AdminDashboardAndUsers.tsx:307-328`, `AdminCmsAndModeration.tsx:138-148`, `:477-486`, `AdminGrowthAndPlans.tsx:809-821`) | Separate repo/deployable (desktop web, Arabic RTL). No route into the Android APK. Replace "open in Android" with an **embedded static RTL preview** built from public data only. |
| X-7 | [A11Y] | Medium | — | `aria-label` appears 0 times in `components/admin`; `htmlFor` 0; `role="dialog"`/`aria-modal` 0 in all of `src`; icon-only buttons (`AdminConsoleApp.tsx:226-237`, `:390-396`; `AdminGrowthAndPlans.tsx:643-650`) | Label every icon button, associate labels with inputs, make modals proper dialogs with focus trap and Esc, set `aria-sort` on tables, and announce banners via `aria-live`. |
| X-8 | [UX] | Medium | FR-A11 | Raw English enums shown to Arabic staff: severity/status (`AdminCmsAndModeration.tsx:537`, `:565`), CMS status (`:193`), campaign status (`AdminGrowthAndPlans.tsx:479`), invite status (`:614`), case category (`AdminCmsAndModeration.tsx:554`) | Arabic labels with the enum as secondary mono text. Prototype error codes (`FORBIDDEN_ADMIN_SCOPE`, `RIGHTS_NOT_VERIFIED`, `IMMUTABLE_PAYMENT_FACT`) differ from the canonical `FORBIDDEN_SCOPE`, `CONTENT_RIGHTS_DENIED`, `MFA_REQUIRED`, `GRANT_OVERLAP`, `BUDGET_EXCEEDED` (Design line 500). Use the canonical codes. |
| X-9 | [P1-LEAK] | High | FR-A19, FR-A20..A23 | Sidebar exposes 14 sections incl. campaigns builder, analytics, notifications (`AdminConsoleApp.tsx:97-125`) | P0 nav = Overview, Users & Account 360, Safety (reports + first casting + rights + appeals + recovery), CMS Basic, Founder Invites, Pro Grants, Plans & Entitlements, System & Audit (health, flags, staff). Remove or label P1 items as "P1 / غير متاح في V1" (disabled). |

### 3.1 AD-01..AD-04 Auth gates

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| A-1 | [SECURITY] | Critical | FR-A10, FR-A19 | Any 6 characters pass MFA (`AdminAuthScreens.tsx:144-148`); code pre-filled (`:21`); password pre-filled (`:20`) | Real Supabase MFA (TOTP) verification to reach `aal2`. Add rate limiting and lockout state, plus an error state for "رمز غير صحيح" with remaining attempts. Never pre-fill credentials. |
| A-2 | [MISSING] | High | FR-A10, FR-A19 | No MFA enrollment, recovery codes, lost-device flow, or allowlist rejection reason; no SSO option | Add AD-NEW screens (§4): first-login MFA enrollment (QR + verify), recovery codes, owner-assisted reset with two-person review, an "account not on allowlist" state distinct from 403. |
| A-3 | [SECURITY] | Low | FR-A25 | 403 page exposes internal table names `admin_staff_memberships`, `admin_audit_events` (`AdminAuthScreens.tsx:44-45`, `:50`) | Show a generic message plus a support reference/request ID only. |
| A-4 | [UX] | Low | — | Copy says "يلزم إعادة التحقق" referencing §39.1 (`:80`); there is no timer or idle warning before expiry | Add an idle-warning toast ("ستنتهي الجلسة خلال ٢ دقيقة") and step-up MFA for sensitive commands. |

### 3.2 AD-05 Shell

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| S-1 | [SECURITY] | High | FR-A19 | Static "MFA نشط (aal2)" pill (`AdminConsoleApp.tsx:336-338`) | Bind to the real session AAL. Show remaining session time and an environment badge (PRODUCTION / STAGING). |
| S-2 | [MISSING] | High | FR-A11 | No production vs. test data toggle/indicator in shell | Persistent environment and data-scope indicator; test cohorts excluded from production KPIs (see §4). |
| S-3 | [P1-LEAK] | Medium | — | "مسارات الإدارة التفاعلية (١–١٢)" drawer (`:309-316`, `:342-398`) | Prototype-only. Remove. |
| S-4 | [A11Y] | Medium | — | Active nav item: white 12.5px on bronze `#AA8065` = 3.51:1 (`:262`); group labels `#E8CDB8/75` at 10px with `tracking-wider` on Arabic (`:244`) | Active item uses ivory on plum-soft, or bronze ≥ `#8C6650` (see design-system file). Minimum 12px. No letter-spacing on Arabic. |

### 3.3 AD-06 Overview

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| O-1 | [CONTRADICTION] | High | FR-A11 | KPIs are hard-coded numbers multiplied by a time-range factor (`AdminDashboardAndUsers.tsx:64-66`, `:125`) | Server projections only. Label the source and refresh time. Keep production and test data strictly separated (toggle + badge). |
| O-2 | [MISSING] | High | FR-A11, FR-A05 | No reports-by-severity counts, castings count, OTP send/fail health, queue/cron/job errors, Supabase cost; "health" card is static text claiming "صفر تسرب مفاتيح" (`:289-305`) | Tiles: accounts by role (registered/activated), brands/branches, models, booking requests, castings (open / first-review pending), reports by severity, OTP success/fail + cost, jobs/queues failed, active/expiring grants, invites issued/claimed/activated/granted/expired. |
| O-3 | [P1-LEAK] | High | FR-A20, Design §39.5 (line 1111) | "Paid MRR" financial card (`:184-199`); "٧٨٪ احتفاظ مهني" week-4 retention + rebooking % (`:161-164`, `:236`) | Financial dashboards and cohort retention are P1. P0 may show *action-based weekly retention* (Design line 1109) without a revenue card. If billing state is shown, use one read-only line ("الفوترة غير مفعلة"). |
| O-4 | [SECURITY] | High | FR-A12 (no impersonation) | "معاينة حساب «نور الشافعي» في أندرويد" switches into the user's app role (`:307-328`) | Remove "view as user". Allow only a public-profile preview rendered from public fields. |
| O-5 | [MISSING] | Medium | FR-A09 | No weekly/monthly safety and performance dashboard | See §4 (AD-NEW-12). |

### 3.4 AD-07 / AD-08 Users & Account 360

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| U-1 | [CONTRADICTION] | High | FR-A19, Design §13 line 471 | `canRestrictAccounts` includes `OPS_MANAGER` (`AdminDashboardAndUsers.tsx:450-451`) | Allowed: OWNER and TRUST_SAFETY (scoped) only. |
| U-2 | [CONTRADICTION] | High | FR-A04, FR-A02 | Suspend/restore only changes local state and shows a toast, with **no audit event or notice** (`:924-930`); internal notes saved without audit (`:700-714`) | `admin.restrictAccount` → `restrict_account_tx` + audit + user notice + appeal record. Notes are append-only, attributed, and audited. |
| U-3 | [MISSING] | High | FR-A02, FR-A12 | One "تقييد / تعليق" toggle (`:597-617`); no restriction scope (collaborations / model directory / publishing / booking), no duration, no reason code, no "unrestrict after verification" step, no appeal tab | Action sheet: type (restrict vs. suspend), scopes (checkboxes), reason code, user-facing message preview, optional expiry. Add tabs for appeals and enforcement history. |
| U-4 | [CONTRADICTION] | High | FR-A16, Design §13 line 476 | "منح ٩٠ يوماً Pro مجاناً" shown to all roles (`:581-595`); attributes manual grant to `campaignId: "cmp-founding-pros-90"` (`:920-921`); fixed 90-day duration | Owner-only. Route to the grant composer (AD-20) with bundle version, start/expiry, and source = MANUAL_ADMIN. 30/60 days first; 90 days only for a selected partner (PRD §14.2, §33.4). |
| U-5 | [UX] | Medium | FR-A04 | "Admin log" tab shows the **global** first 4 events, not ones for this target (`:873`) | Filter audit by `target_id`. Paginate. |
| U-6 | [PRIVACY] | Medium | §14.3 | Table "ملخص التحقق والأهلية" lists model eligibility and photo state for all viewers (`:414-416`, `:530`) | Show eligibility details only with narrow permission + reason + audit; default to a "محجوب" chip. |
| U-7 | [MISSING] | Medium | FR-A12 | No filters for status/activity/date, no pagination, no "send profile-creation invite" action (FR-A12) | Add filters, server pagination, and the invite action. |
| U-8 | [CONTRADICTION] | Medium | §14.3 | No conflict-of-interest guard (e.g., the Owner acting on reports about themselves) | Server-side denial plus a UI state "لا يمكنك مراجعة حالة تخصك". |

### 3.5 AD-09 Sensitive-action modal

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| M-1 | [CONTRADICTION] | High | FR-A06, Design §39.1 (line 1063) | `requiresSecondApprover` is only a note (`AdminAuthScreens.tsx:321-326`); recovery approval only checks `adminRole !== "OWNER_SUPERADMIN"` (`PrototypeContext.tsx:2941-2945`), so the Owner can approve alone | Two-person flow: requester submits → an **independent** second reviewer (not requester, not target) approves in their own session → execution. If no second reviewer is available, the case stays pending. |
| M-2 | [UX] | Medium | Design §39.5 | Modal lacks target summary / before→after preview / typed confirmation for irreversible actions | Show target, current → new state, impact, reason code, and typed-confirmation for destructive actions. |

### 3.6 AD-10 Professionals, AD-11 Models, AD-12 Bookings & Collabs

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| P-1 | [CONTRADICTION] | Critical | §14.3, FR-S04 | "تحديث حالة الأهلية" flips model eligibility `ELIGIBLE_FOR_AGREEMENT ↔ PENDING_REVIEW` without evidence, reason, or audit (`AdminDashboardAndUsers.tsx:1085-1105`; `PrototypeContext.tsx:1707-1715` = toast only) | Admin cannot set "eligible / Age Verified / Photo Verified" without evidence. Replace with "طلب مستند إضافي" / "إحالة لمراجعة السياسة" actions that create a case. Any status change comes from the verification provider or policy review and is audited. |
| P-2 | [CONTRADICTION] | Medium | PRD line 350 | Eligibility enum `ELIGIBLE_FOR_AGREEMENT/MANUAL_REVIEW/NOT_ELIGIBLE` (`prototype.ts:236-241`) | Canonical: `PENDING_REVIEW`, `ADDITIONAL_EVIDENCE_REQUIRED`, `ELIGIBLE`, `INELIGIBLE`. |
| P-3 | [PRIVACY] | High | §14.3 | Bookings ledger lists every brand's bookings with totals and deposit state; agreements show model names and fees (`:1170-1203`, `:1222-1262`) to all roles | P0 needs counts only (FR-A11). Row-level booking/agreement access requires a case context + narrow permission + reason, and is audited. No client identities shown. |
| P-4 | [CONTRADICTION] | Medium | PRD line 225 | `BookingOriginBadge` uses deprecated `RETURNING_CLIENT` and lacks `UNKNOWN` (`prototype.ts:15-19`; used at `:1178`) | Canonical `MARKETPLACE_DISCOVERY / BRAND_SHARE_LINK / MANUAL_EXTERNAL / UNKNOWN`. Show `customer_relationship` separately. |
| P-5 | [UX] | Low | §14.3 | "اختبار منع تعديل العربون/الحقوق" demo links (`:1191-1201`, `:1250-1260`) | Remove. Show a static read-only lock icon + tooltip "حقيقة مالية/تعاقدية غير قابلة للتعديل من الإدارة". |
| P-6 | [MISSING] | Medium | FR-A06 | Professionals cards have no "ownership recovery" or "branch manager list" entry points (`:1003-1016`) | Link to the ownership recovery case (AD-NEW-01). |

### 3.7 AD-13 CMS

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| C-1 | [P1-LEAK] | High | FR-A13 | SCHEDULED status + "جدولة النشر" (`AdminCmsAndModeration.tsx:56-58`, `:336-353`); "Draft → Review → Schedule / Publish" (`:213`); `CmsPublishStatus` includes `IN_REVIEW`, `SCHEDULED` (`prototype.ts:651`) | P0 lifecycle `DRAFT → PUBLISHED → ARCHIVED` only. Hide scheduling and review, or show them as disabled with "P1". |
| C-2 | [MISSING] | High | FR-A13 | No archive/hide action; no publish confirmation; publish reason = license note (`PrototypeContext.tsx:2916`) | Add "أرشفة" and "إخفاء" actions plus a publish-confirm dialog with publish reason, rights summary, preview, and audit timeline per item. |
| C-3 | [CONTRADICTION] | High | Design §13 line 472 ("Owner only"), §39.2 line 1070 | Publish allowed for CONTENT_MANAGER and OPS (`adminAndRetentionData.ts:70`, `:93`; store gate `PrototypeContext.tsx:2861-2866`) | Publish is `OWNER_SUPERADMIN` only. |
| C-4 | [CONTRADICTION] | High | FR-A13, FR-A14 | New draft defaults `rightsVerified = true` (`AdminCmsAndModeration.tsx:85`); rights are a self-attested checkbox (`:320-333`); licensed gallery is a fixed list labelled "(مرخصة)" (`:24-30`); publishing auto-creates a collection with **hard-coded user portfolio IDs** (`PrototypeContext.tsx:2902`) | Rights state comes from the asset's license record (owned / licensed with expiry / brand promo consent version). Publishing is blocked with `CONTENT_RIGHTS_DENIED` otherwise. No user portfolio item is attached without a valid display/promo consent. |
| C-5 | [P1-LEAK] | Medium | FR-A21 (targeted rollout P1) | Audience targeting (client / professionals / models) + free-text area scope (`:235-246`, `:284-292`) | P0: placement + city scope from a controlled list. Role-targeted placements are P1 unless needed per surface. |
| C-6 | [UX] | Low | FR-A13 | Preview shows only the hero and banner variants (`:387-418`) | Preview per placement, including categories/tips/announcement strip, plus long-title and RTL overflow checks. |

### 3.8 AD-14 / AD-15 Safety

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| Y-1 | [MISSING] | High | FR-A01 | Category filters cover first-casting / unsafe casting / rights / appeals only (`AdminCmsAndModeration.tsx:491-497`); no User/Content/Booking/Review/Session queues; no severity sort or SLA | Queues by object type (User, Content, Booking, Casting, Review, Session) × severity. Show SLA/age, assignee, and escalation (FR-A07 playbooks). |
| Y-2 | [CONTRADICTION] | High | FR-A19, Design line 1063 | OPS_MANAGER can moderate (`adminAndRetentionData.ts:94`); recovery case assigned to `OPS_MANAGER` (`:646`) | Moderation is OWNER/TRUST_SAFETY only. Recovery is a separate two-person workflow (AD-NEW-01). |
| Y-3 | [MISSING] | High | FR-A14 | Decision = free-text note + 4 buttons (`:597-622`); no reason codes, no "hide content" distinct from restrict, no user-notice preview, no appeal link | Actions hide / restrict / request change / reject, each requiring a reason code, a user-facing notice preview, and an appeal channel. No silent edit of user content. |
| Y-4 | [UX] | Medium | FR-A10 | Queue view and evidence render for every role (no read gate; the store only gates decisions, `PrototypeContext.tsx:2931-2937`) | Gate reads by scope. Show evidence only to assigned reviewers. Show a permission-denied page otherwise. |
| Y-5 | [MISSING] | Medium | FR-A03 | No dedicated rights/impersonation/exploitation review layout (side-by-side agreement rights matrix vs. reported usage) | Add a rights-review panel inside the case detail (signed version, permissions, reported URL, takedown request). |
| Y-6 | [UX] | Medium | FR-A10 | Approving the first casting immediately publishes and enables model-directory access for the brand (`PrototypeContext.tsx:2969-2974`) | Show the side-effects explicitly in the confirm dialog ("سيظهر الإعلان للموديلز ويُفعّل دليل الموديلز للبراند"). Model-directory trust remains a separate gate. |

### 3.9 AD-16..AD-18 Campaigns & Founder Invites

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| G-1 | [P1-LEAK] | High | FR-A15, Design §13 line 479 | 7-step Campaign Builder (`AdminGrowthAndPlans.tsx:129-436`) with audience segmentation (`:214-246`), budget caps (`:326-355`), publish now (`:403-431`) | Remove from V1. P0 = "Founder Invite batch": name, `campaign_id` *or* `invitation_batch_id`, target role (MUA/BC), seat limit, expiry, benefit bundle reference (informational), issued by Owner. |
| G-2 | [P1-LEAK] | High | FR-A20 | Week-4 return + budget/spend columns (`:450-451`, `:470-476`) | P0 counts only: issued / claimed / activated / granted / expired. |
| G-3 | [CONTRADICTION] | Critical | FR-A15, FR-A16, Design §13 line 473 ("A claim is separate from a grant") | "تأكيد الأهلية ومنح Pro" marks the invite claimed and **auto-issues Professional Pro** to `brands[2]` regardless of who claimed it or the invite role (`PrototypeContext.tsx:2789-2833`); this also allows invites targeting models (`AdminGrowthAndPlans.tsx:531`) | Admin cannot claim on behalf of a user (no impersonated registration). The claim happens in the app via `founder.claimInvite`. The grant is a separate Owner action (`admin.grantPromo`) after eligibility checks. Founder invites target MUA/BC only. |
| G-4 | [SECURITY] | High | Design §39.2 line 1071 (token hash) | Full invite URL with token shown in table and copied freely (`AdminGrowthAndPlans.tsx:587-590`, `:643-650`) | Store only the token hash. Show the full link once at issuance, then a masked form (`…K2-90D`). |
| G-5 | [MISSING] | High | FR-A15 | Generator lacks seat limit per code, expiry picker, batch ID; expiry is hard-coded (`PrototypeContext.tsx:2769`) | Add those fields with validation. Show remaining seats. |
| G-6 | [UX] | Medium | FR-A25 | "إلغاء الكود" has no confirm/reason (`AdminGrowthAndPlans.tsx:634-640`); store writes the fixed reason "إيقاف الرابط من لوحة الحملات" (`PrototypeContext.tsx:2849`) | Confirm + reason. State clearly that existing claims and grants are unaffected unless revoked separately. |
| G-7 | [CONTRADICTION] | High | Design §13 lines 474-475 ("Owner only") | Invite issue/revoke allowed for GROWTH_MARKETER (`adminAndRetentionData.ts:55`) | Owner only. |

### 3.10 AD-19..AD-21 Pro Grants & entitlements

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| R-1 | [CONTRADICTION] | High | Design §13 lines 476-477 ("Owner only, manual single target") | Grant issue allowed for GROWTH and OPS (`adminAndRetentionData.ts:56`, `:91`; gate `PrototypeContext.tsx:2417-2423`) | Owner only. Trust Safety explicitly has no grant capability. |
| R-2 | [MISSING] | High | FR-A16, §33.3, Design §39.3 | No `benefit_bundle_id`/version picker, no `starts_at`, no idempotency key; only duration 30/60/90 (`AdminGrowthAndPlans.tsx:854-863`) | Composer: target (search), eligibility check result, bundle + version (read-only limits table), starts_at/expires_at, source (MANUAL_ADMIN / founder batch), reason code + text, effective-entitlement **before → after preview** (FR-A24), confirm. |
| R-3 | [UX] | High | FR-A24 | Button says "معاينة وتأكيد…" but issues immediately (`:875-903`) | Two-step: preview dialog → confirm. |
| R-4 | [SECURITY] | High | FR-A04, FR-A18 | `approvedBy` is hard-coded to the owner's name on every grant (`PrototypeContext.tsx:2474`); campaigns likewise (`:2716`); audit `approvalRef: "APR-PROMO-VERIFIED"` is fabricated (`:2500`) | The approver is the actual authenticated actor. Never pre-fill approval. |
| R-5 | [CONTRADICTION] | Medium | FR-A16 | Manual grants are attributed to `cmp-founding-pros-90` (`AdminGrowthAndPlans.tsx:893-894`) | Source = MANUAL_ADMIN unless linked to an actual claim. |
| R-6 | [UX] | Medium | FR-A18 | Extend and revoke fire with fixed reasons and no dialog (`:994-1007`, `:1018-1030`) | Use a dialog with reason. Extend shows the new expiry and a no-auto-renew notice. Revoke states "records preserved, no charge". |
| R-7 | [P1-LEAK] | Medium | — | Demo controls "محاكاة انتهاء المدة الآن" / "إعادة تفعيل العرض التوضيحي (٧٨ يوماً)" (`:1011-1017`, `:1034-1042`); `restoreDemoActiveGrant` writes no audit (`PrototypeContext.tsx:2644-2660`) | Remove. Expiry is enforced by SQL server clock (Design line 1084). |
| R-8 | [CONTRADICTION] | Medium | FR-A18 | Owner may stack grants; the previous grant is silently force-expired (`PrototypeContext.tsx:2434`, `:2486-2492`) | "Safe override" must be explicit: show `GRANT_OVERLAP`, require reason, and record that the prior grant was superseded. |
| R-9 | [MISSING] | High | FR-A08 | No plans / `plan_entitlements` editor or benefit-bundle version list (section 09 only explains types, `:727-757`) | AD-NEW-05/06 (§4). |
| R-10 | [UX] | Low | FR-A16 | Model target labelled "منفعة إبراز ملف الموديل" (`:887-889`); correct non-Pro wording is already present. Keep this, but the section title "منح Pro" (`AdminConsoleApp.tsx:107`) implies Pro for all | Rename section "المنح الترويجية والمزايا". Model/Client perks use separate bundle types and never the "Professional Pro" label. |

### 3.11 AD-22 Analytics, AD-23 Notifications

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| N-1 | [P1-LEAK] | High | FR-A20 | Cohort retention matrix, 6-step funnel incl. paid subscription, saved-look conversion (`AdminAnalyticsSettingsAudit.tsx:137-228`) | Hide the section in V1 or mark it "P1". Keep only P0 counts on Overview (FR-A11/A15). |
| N-2 | [P1-LEAK] | High | FR-A22, Design §13 line 480 | Marketing push composer with segment, dry-run, schedule (`:259-338`) | Remove from V1. P0 allows only a **read-only** list of transactional templates and global quiet-hours/opt-out policy (Design line 1110). |
| N-3 | [PRIVACY] | Medium | §33.2 | Free-text "شريحة الاستهداف" (`:273-279`) | P1 design must use a structured, consent-filtered segment builder. Free-text targeting is not allowed. |

### 3.12 AD-24 Staff & permissions

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| T-1 | [CONTRADICTION] | Critical | FR-A19 | Invite form / role select list all 6 roles (`AdminAnalyticsSettingsAudit.tsx:391`, `:495-499`, `:543-547`); matrix columns Growth/CMS/Ops/Analyst (`:565-570`) | Two roles only. The matrix has 2 columns plus a "P1 roles" note. |
| T-2 | [SECURITY] | High | FR-A10, FR-A19 | Role changed instantly from a `<select>` with no confirm/reason (`:538-548`); "MFA مفعل" is static (`:531-533`) even for new invites | Role change goes through a confirm + reason + audit dialog (requires step-up MFA). Show real MFA enrollment status (pending/enrolled), last sign-in, and a revoke/deactivate action. |
| T-3 | [MISSING] | High | FR-A10 | No allowlist management (email domain/IP), no deactivate/revoke membership, no MFA reset | See AD-NEW-09/10. |
| T-4 | [CONTRADICTION] | Medium | Design line 1063 | Matrix lacks Trust Safety prohibitions (no grants, payments, rights rewrites) and has no row for "reports about self" | Add explicit deny rows from §14.3 and Design §39.1. |

### 3.13 AD-25 Audit logs

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| L-1 | [MISSING] | Medium | FR-A04 | Only free-text search (`AdminAnalyticsSettingsAudit.tsx:603-608`, lower-case, no Arabic normalization); no filters by actor/action/target/date, no pagination | Add filters + server pagination, and deep links from target pages. |
| L-2 | [MISSING] | Medium | FR-A25 | No restricted export | AD-NEW-04 (§4). |
| L-3 | [UX] | Low | FR-A04 | BEFORE/AFTER shown as free text strings (`:674-681`) | Structured diff (field / old / new) with redaction of personal data. |

### 3.14 AD-26 Settings & flags

| # | Tag | Sev | FR | Evidence | Required treatment |
|---|---|---|---|---|---|
| F-1 | [P1-LEAK] | High | FR-A21 | Percentage rollout displayed and seeded (`rolloutPct: 50`, `adminAndRetentionData.ts:756`; label `:736`); environments "pilot_cairo/staging/all_egypt" | P0: on/off for an approved flag list per environment. No percentage or targeted rollout. |
| F-2 | [P1-LEAK] | High | FR-A21, PRD §14.3 bullet 2 | P1 flags enabled live: `discovery.featured_listings_labeled` and `collaborations.promoted_casting` = `enabled: true` (`adminAndRetentionData.ts:741-744`, `:753-756`) | P1 flags must not exist (or must be locked OFF) in the V1 build. |
| F-3 | [UX] | Medium | FR-A21 | Toggle applies immediately with a hard-coded reason (`AdminAnalyticsSettingsAudit.tsx:738-751`; `PrototypeContext.tsx:3071`) | Confirm + reason + impact note + rollback-safe indicator. |
| F-4 | [MISSING] | High | FR-A05 | Settings page shows an architecture explainer (`:758-797`) instead of health/cost monitoring | Replace with System Health (AD-NEW-07). |

### 3.15 Positive patterns worth keeping (visual and behavioural)

- Global permission-denied banner pattern (`AdminConsoleApp.tsx:400-418`). Keep it, and also add page-level states.
- Masked reporter identity (`AdminCmsAndModeration.tsx:559-562`); first-casting disclaimer that approval ≠ model age/eligibility (`:574-580`).
- Explicit "لا يُسمح بانتحال جلسة المستخدم" pill (`AdminDashboardAndUsers.tsx:466-468`). This contradicts O-4 and should be made true.
- Entitlement precedence rule and "0 ج.م • ليست إيراداً" grant badge (`AdminGrowthAndPlans.tsx:720-722`; `DesignSystem.tsx:661-664`).
- Locked safety flag treatment (`AdminAnalyticsSettingsAudit.tsx:711-715`, `:740-748`).
- Immutable grant history list (`AdminGrowthAndPlans.tsx:1045-1060`) and audit card layout with BEFORE/AFTER (`AdminAnalyticsSettingsAudit.tsx:640-683`).
- No Commerce admin surfaces in the admin console (FR-SC01 satisfied). The P2 roadmap is a separate workspace (`App.tsx:845-855`) and must not ship.

---

## 4. Missing admin screens required by the docs

| ID | Screen | Required by | Must include |
|---|---|---|---|
| AD-NEW-01 | **Ownership / account recovery case (two-person)** | FR-A06, FR-A19, Design line 1063, line 1104 | Requester submission, evidence checklist (historic deposit account, activity match, video check), first reviewer, **independent** second reviewer (≠ requester, ≠ target), pending-if-unavailable state, outcome notice, full audit. Separate from the moderation "APPEAL_REQUEST" bucket. |
| AD-NEW-02 | **Appeals inbox & decision** | FR-A02, FR-A14 | Linked enforcement action, user statement, original reason code, decision (uphold / modify / reverse), notice preview, SLA, audit. The prototype only shows Android-side appeal submission (`PrototypeContext.tsx:1717-1723`). |
| AD-NEW-03 | **Emergency response console** | FR-A25 | One-click withdraw founder batch/link, revoke grant(s) individually, pause a CMS placement, kill-switch for approved flags. Every action needs reason, confirmation, and audit, plus Outbox/job-retry status. Banner: "إيقاف الحملة لا يلغي اتفاقاً موقّعاً" (§14.3). |
| AD-NEW-04 | **Restricted export** | FR-A25 | Scope picker (audit / counts only), redaction preview (no model phones, verification docs, brand CRM), purpose/reason, owner approval, expiring download link, audit entry. |
| AD-NEW-05 | **Plans & entitlement editor** | FR-A08, FR-A21 | `pricing_plans` / `plan_entitlements` read + guarded edit of predefined limits (§33.3 beta values). "Billing OFF" state. Changes need a version bump + impact preview. Never deletes data on downgrade. |
| AD-NEW-06 | **Benefit bundle versions** | FR-A16, §33.3, Design §39.3 | List of `benefit_bundle_id` + version + limits table (portfolio 12/60, branches 2/5, managers 1/5, castings 2/10, insights). Draft → approved; grants reference an immutable version; role type (BRAND Pro / USER perk). |
| AD-NEW-07 | **System health & cost monitoring** | FR-A05, FR-A11 | Supabase status, OTP sends/failures/cost, Storage/Functions usage + cost, cron/queue backlog and failures, booking-confirmation failures, fraud attempts, alert thresholds. |
| AD-NEW-08 | **Production vs. test data toggle** | FR-A11 | Global environment/data-scope switch + persistent badge. Test accounts are flagged and excluded from production counts. Actions are blocked in the wrong scope. |
| AD-NEW-09 | **Staff MFA enrollment & recovery** | FR-A10, FR-A19 | First-login TOTP enrollment (QR, verify), recovery codes, lost-device reset via second admin, session list + revoke, step-up MFA prompt for sensitive commands. |
| AD-NEW-10 | **Allowlist / access control & membership lifecycle** | FR-A10, Design §39.2 line 1069 | Allowed identities/domains, invite → MFA-pending → active → revoked, `admin_permission_grants` per scope, deactivation with reason. |
| AD-NEW-11 | **Safety playbooks & escalation** | FR-A07 | Playbook per case type, escalation owner, follow-up timers, links from case detail. |
| AD-NEW-12 | **Weekly / monthly safety & performance dashboard** | FR-A09 | Reports opened/closed by severity, time-to-action, first-casting approvals/rejections, activation, action-based return, completed bookings, promotion labelling compliance. No MRR from grants. |
| AD-NEW-13 | **Narrow-permission sensitive reveal** | §14.3 | Request-to-reveal flow (model phone, verification evidence, brand CRM entry): permission check + reason + time-boxed reveal + audit. Default view is masked. |
| AD-NEW-14 | **Founder batch detail** | FR-A15, FR-A20 (P0 part) | Batch header (seats, expiry, `campaign_id`/`invitation_batch_id`), codes list (masked), counts issued/claimed/activated/granted/expired, revoke batch, link to grant composer per eligible claimant. |
| AD-NEW-15 | **CMS categories & home sections manager** | FR-A13 | Category ordering/visibility and home-section ordering with the same DRAFT→PUBLISHED→ARCHIVED lifecycle and RTL preview. The prototype only covers banners/collections/tips (`AdminCmsAndModeration.tsx:227-231`). |
| AD-NEW-16 | **Page-level permission-denied / loading / empty / error templates** | Design §39.5 | Admin-specific versions of the existing `RestrictedAccessView` / `EmptyStateView` / `LoadingSkeletonView` / `ErrorStateView` (`DesignSystem.tsx:967-1084`) adapted to the desktop layout. |

**P1 designs to park (keep the files, exclude from the V1 build, label "P1"):** Campaign Builder (AD-17), campaign budget/week-4 columns (AD-16), Analytics cohorts (AD-22), Notifications composer (AD-23), 4 extra staff roles (AD-24), CMS scheduling/review (AD-13), percentage/targeted flags (AD-26), bulk grants, referral/ambassador (FR-A23; seeded as flag `growth.verified_referral_program`, `adminAndRetentionData.ts:770-780`).
