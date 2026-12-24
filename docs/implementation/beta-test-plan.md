# Closed Beta Test Plan & Feedback Forms (M10-12)

> **Entry prerequisite:** Gate **G3** complete + **OD-01**, **OD-02**, **OD-04**, **OD-07**, **OD-08** closed before inviting any real participant. No real personal data enters staging until **OD-04** approval is recorded.

## 1. Per-Role Beta Scenarios
| Role | Core scenarios | Acceptance Tags |
|---|---|---|
| **Client / Guest** | Browse Home/Explore → look detail → guest draft → OTP login → booking request → deposit marked sent → cancel/reschedule → completion ack → review → rebook → save → home-visit safety report | AT-01, AT-04, AT-09, AT-12, AT-13, AT-14, AT-16, AT-33, AT-38, AT-51 |
| **Makeup Artist (MUA)** | Onboarding → founder code claim (optional) → portfolio upload → manual WhatsApp booking → confirm/complete booking → CRM note/erase → trust gate → casting/session | AT-03, AT-05, AT-07, AT-15, AT-20, AT-21, AT-32, AT-34, AT-53, AT-59 |
| **Beauty Center** | 2-branch setup → resources & time blocks → manager branch isolation → multi-model casting & session → amend/cancel/dispute → insights (30d/90d) | AT-06, AT-10, AT-11, AT-22, AT-23, AT-26, AT-27, AT-29 |
| **Model** | 18+ onboarding → opportunities browse → free apply → offer/counter/stale-version diff → photo verification (approved provider) → agreement isolation → blind review → phone consent | AT-24, AT-25, AT-26, AT-27, AT-28, AT-31, AT-36, AT-37, AT-39, AT-52 |
| **Admin Staff** | TOTP AAL2 login → first-casting & brand trust review → report triage & appeal → dispute resolution → founder invite & grant → legal policy update → recovery two-person review | AT-30, AT-35, AT-42, AT-43, AT-46, AT-57, AT-58, AT-60, AT-61, AT-62 |

## 2. Feedback Form Templates (`UX-RC-01`–`UX-RC-04`)
- **`UX-RC-01` (Client Discovery & Booking):** Time to find look, clarity of `"الدفع يتم خارج التطبيق"`, confusion around deposit instructions, branch price notice clarity, 1–5 ease rating, free-text blockers.
- **`UX-RC-02` (Business OS — MUA & Center):** Manual booking speed (≤ 4 inputs), calendar readability & source badges, CRM masking clarity, team permission setup friction, 1–5 rating.
- **`UX-RC-03` (Collaborations — Brand & Model):** Trust gate clarity, rights switches default-OFF comprehension, verification caveat clarity (`"تم توثيق الصورة فقط"`), agreement isolation confidence, 1–5 rating.
- **`UX-RC-04` (Safety, Notifications & Support):** Report flow clarity, home-visit trusted-contact share usefulness, notification relevance & quiet hours, appeal transparency, 1–5 rating.

## 3. Staging Execution Log Template
| Build SHA | Environment | Date | Provider mode (`real`/`mock`) | AT IDs | Result | Link |
|---|---|---|---|---|---|---|
| `_pending_` | `staging` | `_YYYY-MM-DD_` | `real` (SMS/Verify/App Links) | AT-01…AT-63 | `_pending_` | `_pending_` |
