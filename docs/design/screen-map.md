# Screen Map — Figma Prototype → App Routes → Tasks

Screen IDs come from the inventories in `figma-screens/*.md` (each row there has file:line evidence). Treatment: **Keep** (visual + behaviour), **Adapt** (keep visual, change behaviour per gap analysis), **Exclude** (prototype tooling or P1/out of scope). `NS-xx` = missing screen added by the plan (`ui-ux-gap-analysis.md` §5).

## Android — Guest / Client

| Figma | Screen | Route (go_router) | Treatment | Task |
|---|---|---|---|---|
| AU-01 | Splash | `/splash` | Keep | M1-10 |
| AU-02 | Welcome | `/welcome` | Adapt (no demo bypass) | M1-10 |
| AU-03 | Role selection | — | Exclude (demo); roles added later via switcher | M1-11 |
| AU-04/05 | Phone + OTP | `/auth/phone`, `/auth/otp` | Adapt (+ error states NS-01) | M1-10 |
| AU-06 | Client profile | `/onboarding/client` | Keep | M1-10 |
| — | Terms/Privacy acceptance | `/onboarding/consents` | NS-01 | M1-10 |
| CL-01/02 | Home + states | `/` (tab اكتشفي) | Adapt (no promoted, no collections rail) | M4-01 |
| CL-03 | Collection sheet | — | Exclude in V1 (P1) | P1-01 |
| CL-06/07/08 | Explore + filters | `/explore` (tab بحث) | Adapt (PRD filters only) | M4-02 |
| CL-04/05/14 | Look detail + lightbox | `/look/:id` | Adapt (no fallback) | M4-03 |
| CL-09…CL-13 | Brand profile tabs + share | `/brand/:slug` | Adapt (+NS-16) | M4-04 |
| CL-15…CL-18 | Booking wizard + guest gate | `/book/:brandId` | Adapt (4 steps, NS-10/11) | M4-05 |
| CL-19 | Rebook mode | `/book/:brandId?rebook=` | Adapt (no commission copy) | M4-09 |
| CL-20 | Booking success | `/booking/:id/success` | Keep | M4-05 |
| CL-21…CL-23 | Saves | `/saves` (tab المحفوظات) | Adapt (`user_saves`, NS-16) | M4-08 |
| CL-24/25 | My bookings | `/bookings` (tab حجوزاتي) | Keep | M4-06 |
| CL-26 | Booking detail (client) | `/booking/:id` | Adapt (NS-12, NS-13) | M4-06 |
| CL-28/29 | Reschedule / cancel sheets | sheets | Adapt (atomic failure state) | M4-06 |
| CL-30 | Service review sheet | sheet | Adapt (eligibility gate) | M4-10 |
| — | Home-visit safety panel | in `/booking/:id` | NS-14 | M8-06 |
| — | Deep-link landing / not found / restricted | `/link/:token` | NS-15 | M4-11 |

## Android — Shared

| Figma | Screen | Route | Treatment | Task |
|---|---|---|---|---|
| AU-10 | Account hub | `/account` (tab حسابي / ملفي) | Adapt (remove AU-11 tooling rows) | M1-11, M8-08 |
| AU-11 | Prototype security demo rows | — | Exclude | — |
| AU-22 | Role switcher | sheet | Adapt (server capabilities, NS-02) | M1-11 |
| AU-23 | Trust badge explanation | sheet | Keep | M1-09 |
| AU-09 | Notification education | `/notifications/intro` | Keep | M8-02 |
| AU-12 | Notifications inbox | `/notifications` | Adapt (+NS-32) | M8-02 |
| AU-16 | Privacy & preference center | `/account/preferences` | Adapt (P1 toggles hidden) | M8-03 |
| AU-13 | Safety center | `/safety` | Keep | M8-05 |
| AU-14/15 | My reports, standing & appeal | `/safety/reports`, `/safety/standing` | Adapt (no simulate buttons) | M8-05 |
| AU-24 | Report sheet | sheet | Adapt (context reasons) | M8-05 |
| — | Block / blocked list | `/safety/blocked` | NS-31 | M8-05 |
| AU-17 | Help & support | `/account/help` | Keep | M8-08 |
| AU-18 | Account recovery / phone change | `/account/phone`, `/account/recovery` | Adapt (NS-27, NS-34) | M8-08, M8-09 |
| — | Profile edit, delete, export, legal docs | `/account/*` | NS-33 | M8-08 |
| AU-19/20/21 | Restricted routes | `RestrictedView` | Keep (sign-in variant added) | M1-09, M1-11 |
| AU-31/32 | Design system / screen index sheets | — | Exclude (dev catalog only in dev flavor) | M1-09 |

## Android — Makeup Artist & Beauty Center

| Figma | Screen | Route | Treatment | Task |
|---|---|---|---|---|
| AU-07 | Brand profile setup | `/onboarding/brand/*` | Adapt → full wizard NS-03 | M2-12 |
| BZ-00 | Active branch banner/switcher | shell widget | Keep | M5-01 |
| BZ-01 | Dashboard | `/biz` (tab نظرة عامة) | Adapt (origin counters, no GMV) | M5-01, M7-01 |
| BZ-02/05 | Add external booking / quick add | `/biz/booking/new` | Adapt (NS-18) | M5-03 |
| BZ-03 | Calendar | `/biz/calendar` (tab التقويم) | Keep | M5-02 |
| BZ-04 | Block time sheet | sheet | Keep | M2-16 |
| BZ-17 / CL-27 | Booking detail (business) | `/biz/booking/:id` | Adapt (NS-17) | M5-04 |
| — | Business bookings list | `/biz/bookings` | NS-17 | M5-04 |
| BZ-06/07 | Services catalog & editor | `/biz/services` | Adapt (per-branch matrix, resource rules) | M2-15 |
| — | Resources | `/biz/resources` | NS-06 | M2-16 |
| BZ-12 | Branches | `/biz/branches` (Center tab الفروع) | Adapt (NS-05) | M2-14 |
| BZ-15/16 | Portfolio manage & upload | `/biz/portfolio` (MUA tab المعرض) | Adapt (rights, quota, NS-08) | M2-18 |
| BZ-08/09 | More hub & bio edit | `/biz/more` (tab المزيد) | Adapt (NS-04) | M2-13 |
| BZ-10/11 | CRM list & detail | `/biz/customers` | Adapt (masking, erase, NS-19) | M5-05 |
| BZ-13/14 | Team & invite | `/biz/team` | Adapt (sub-permissions, NS-07) | M2-17 |
| — | Reviews management | `/biz/reviews` | NS-20 | M5-06 |
| — | Insights | `/biz/insights` | NS-21 | M5-07 |
| — | Activity log | `/biz/activity` | NS-22 | M5-08 |
| SB-01/02/03 | Subscription overview & plans | `/biz/plan` | Adapt (limits + grant only; no purchase) | M2-19 |
| SB-04 | Fee ledger tab | — | Exclude (P1) | P1-04 |
| SB-05 | Promotions tab | — | Exclude (P1 featured/promoted) | P1-06, P1-07 |
| SB-06…SB-09 | Purchase/receipt sheets | — | Exclude while billing OFF | P1-05 |

## Android — Collaborations (business)

| Figma | Screen | Route | Treatment | Task |
|---|---|---|---|---|
| CB-01/01b | Collaborations hub + trust gate | `/biz/collabs` (tab التعاونات) | Adapt (server trust only) | M7-01 |
| CB-02 | Model Directory | `/biz/collabs/directory` | Adapt (quota, NS-30) | M7-02 |
| CB-03/03a | Model profile + invite | `/biz/collabs/model/:id` | Adapt | M7-02 |
| CB-04 | Repeat collaboration invite | `/biz/collabs/rebook/:agreementId` | Keep | M7-06 |
| CB-05 | Create casting | `/biz/collabs/casting/new` | Adapt (review states NS-23) | M7-03 |
| CB-06/06a/06b | Applications & offers | `/biz/collabs/casting/:id/applications` | Adapt | M7-04 |
| CB-07/07a | Multi-model session | `/biz/collabs/session/:id` | Adapt (NS-26…NS-29) | M7-05 |
| CB-08 | Agreement detail (brand side) | `/biz/collabs/agreement/:id` | Adapt (diff view, phone consent) | M7-05 |

## Android — Model

| Figma | Screen | Route | Treatment | Task |
|---|---|---|---|---|
| AU-08 | Model profile setup | `/onboarding/model` | Adapt (no hijab field; photo upload) | M7-07 |
| MD-01/01a | Opportunities | `/model` (tab الفرص) | Adapt (no promoted) | M7-08 |
| MD-02/02a/02b | Casting detail & apply | `/model/casting/:id` | Keep | M7-08 |
| MD-04 | Applications | `/model/applications` (tab طلباتي) | Adapt (NS-24) | M7-09 |
| MD-05 | My collaborations | `/model/collaborations` (tab تعاوناتي) | Adapt (NS-25, NS-27…29) | M7-10 |
| CB-08 (model side) | Agreement detail | `/model/agreement/:id` | Adapt (isolation banner) | M7-10 |
| MD-06 | Portfolio | `/model/portfolio` (tab أعمالي) | Keep (private) | M7-12 |
| MD-07 | Profile | `/model/profile` (tab ملفي) | Keep | M7-12 |
| MD-03 | Open to Collaborate editor | `/model/open-call` | Keep | M7-12 |
| MD-08 / AU-25…30 | Live selfie overlay | `/verification` | Adapt (server result only) | M7-11 |
| MD-09 | Report sheet | sheet | Adapt | M8-05 |

## Admin web (separate deployable)

| Figma | Screen | Route | Treatment | Task |
|---|---|---|---|---|
| AD-01/02 | Login + MFA | `/login`, `/mfa` | Adapt (real TOTP, no role picker) | M1-13 |
| — | MFA enrollment / recovery | `/mfa/enroll` | NS-35 | M1-13 |
| AD-03/04 | 403 / session expired | `/403`, `/expired` | Adapt (no table names) | M1-13 |
| AD-05 | Shell | layout | Adapt (P0 nav only, no role switcher) | M9-01 |
| AD-06 | Overview | `/` | Adapt (no MRR, server projections) | M9-02 |
| AD-07/08/09 / NS-40 | Accounts, Account 360, sensitive reveal | `/accounts`, `/accounts/:id` | Adapt (no impersonation) | M9-03 |
| AD-10/11/12 | Professionals, models, bookings & collabs | tabs of Account 360 / read-only lists | Adapt (read-only) | M9-03 |
| AD-14/15 | Moderation queue & case | `/safety/cases` | Adapt | M9-04 |
| — | First-casting & trust review | `/safety/castings`, `/safety/trust` | Adapt from AD-14 filters | M9-05 |
| — | Disputes | `/safety/disputes` | new | M9-06 |
| AD-13 / NS-39 | CMS, category and home-section ordering, area reference data | `/cms` and reference-data manager | Adapt | M9-07 |
| AD-16/17 | Campaigns list & builder | — | Exclude (P1) | P1-10 |
| AD-18 / NS-39 | Founder invites and batch detail | `/invites` | Adapt (P0 counts) | M9-08 |
| AD-19/20/21 | Entitlements, grant issuer, ledger | `/grants` | Adapt (preview, owner only) | M9-09 |
| — | Plans & bundles | `/plans` | NS-37 | M9-10 |
| AD-26 | Flags & settings | `/system/flags` | Adapt (no % rollout) | M9-11 |
| AD-25 | Audit log | `/system/audit` | Keep | M9-12 |
| — | Health & cost; weekly/monthly safety | `/system/health`, `/reports` | NS-38 | M9-12 |
| — | Recovery, emergency, export | `/safety/recovery`, `/system/emergency`, `/system/export` | NS-36 | M9-13 |
| — | Legal docs & eligibility policy | `/system/legal` | new | M9-14 |
| AD-24 | Staff & permissions | `/system/staff` | Adapt (2 roles) | M1-14, M9-15 |
| AD-22/23 | Analytics cohorts, notifications composer | — | Exclude (P1) | P1-12, P1-10 |
| AD-27 | Guided flows drawer | — | Exclude | — |

NS-40 applies to each Admin page (M9-01 templates). NS-41 applies to data screens across roles: loading, empty, error, offline where applicable, and permission-denied states, using the M1-09 components on Android.
