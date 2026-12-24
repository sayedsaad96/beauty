# Incident Response Runbook (M10-09)

Requirement: **NFR-06**, **NFR-14**, **FR-A05**, **ADR-31** · **AT-44**.

## 1. Severity Levels
| Severity | Trigger examples | Response target | Escalation |
|---|---|---|---|
| **SEV-1 (Critical)** | Double booking, cross-tenant data leak, dead-letter queue ≥ 1 on safety/booking, cron outage > 3 min | Immediate (< 15 min) | Owner (`OWNER_SUPERADMIN`) + Tech Lead |
| **SEV-2 (High)** | Outbox lag ≥ 180s, OTP failure spike ≥ 10/24h, storage budget breach | < 1 hour | Tech Lead + Ops |
| **SEV-3 (Normal)** | Single retryable provider timeout, non-critical UI defect | Next business day | Engineering backlog |

## 2. Alert Rules (`supabase/functions/jobs-dispatch/handlers/alerts.ts`)
- `OUTBOX_DEAD_LETTERS` (CRITICAL, threshold `>= 1`)
- `CRON_STALE` (CRITICAL, threshold `>= 180s`)
- `OUTBOX_LAG_HIGH` (WARNING, threshold `>= 180s`)
- `OTP_FAILURE_SPIKE` (WARNING, threshold `>= 10 / 24h`)
- `BOOKING_CONFLICT_SPIKE` (WARNING, threshold `>= 10 / 24h`)
- `STORAGE_BUDGET_HIGH` (WARNING, threshold `>= 5 GiB`)
- All alerts are deduplicated per rule per UTC hour and contain **zero PII**.

## 3. Immediate Playbooks
- **Dead-letter event:** Open Admin `/system/health` (Owner + fresh MFA) → inspect `event_type` & attempts → fix root cause → retry single event via `admin.retryOutbox` with reason.
- **Suspected leak / abuse:** Use Admin `/system/emergency` (Owner + MFA) to pause affected surface (CMS / new castings / founder claims) while preserving signed agreements and active rights withdrawals.
- **Cron outage:** Unexpired confirmed bookings remain valid; restore `pg_cron` jobs (`beauty-outbox-dispatch`, `beauty-expiration-sweep`) and run manual sweep.

## 4. Communications & Post-Mortem Template
- **Status update (no PII):** Time detected (UTC + Cairo), impacted feature, current mitigation, next update time.
- **Post-mortem sections:** Timeline, Root cause, Customer/data impact (count only), Corrective actions with owners/dates, Regression test added.
