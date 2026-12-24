# Support & Operations Runbook (M10-12)

Companion to [moderation-playbooks.md](moderation-playbooks.md) (approved moderation SLAs remain gated on **OD-08**).

## 1. Support Channels (V1)
- No in-app live chat in V1. Users reach Support via WhatsApp/email link from `HelpSupportScreen` (`/account/help`).
- Account data exports (`account.requestDataExport`) and account deletion follow-ups are fulfilled manually in V1 by authorized staff with `AAL2` + MFA.

## 2. Triage & Escalation Matrix
| Issue type | First check | Action / owner |
|---|---|---|
| Cannot receive OTP | Check Admin `/system/health` (`otp_24h`) | Confirm `+20` format & rate-limit window; escalate to Tech Lead if spike (`OD-03`). |
| Deposit disputed | Admin `/safety/disputes` (kind `BOOKING`) | Two-stage decision with MFA; refund recommendation feeds manual refund flow (`M3-07`). |
| Brand ownership recovery | Admin `/safety/recovery` | Two distinct authorized MFA reviewers required (`OD-09`). Never transfer on old phone knowledge alone. |
| Model stuck at `ELIGIBILITY_PENDING` | Check policy version in `/system/legal` | Never disclose age/DOB details to brands; keep `UNRESOLVED_18_20_BLOCKED` until `OD-01` recorded. |
| Home-visit safety report | Admin `/safety/reports` (`HOME_VISIT_SAFETY`) | Prioritize per [moderation-playbooks.md](moderation-playbooks.md) (SEV-1 if active danger). |
| Data export request | `command.assemble_export_package(id)` | Requires `OWNER_SUPERADMIN`/AAL2 + `SENSITIVE_REVEAL` + fresh MFA; deliver owner-scoped bundle securely. |

## 3. Hard Rules for Support Staff
- Never ask users for OTP codes, passwords, or ID selfies over WhatsApp/email.
- Never promise earnings, bank-verified deposits, or guaranteed bookings/collaborations.
- Every sensitive reveal or account restriction requires a blank-entered reason code and audit log entry.
