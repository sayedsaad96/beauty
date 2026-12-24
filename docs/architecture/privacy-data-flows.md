# Privacy Data-Flow Inventory (PDPL — Law 151/2020 Input)

> **Status:** Draft input for Legal & DPO review (**OD-04**, **OD-07**, **OD-02**, **OD-16**). No real personal data may enter any cloud project until OD-04 approval is recorded.

## 1. Processor & Sub-Processor Inventory

| Processor | Purpose | Categories of personal data | Storage / transfer location | Gate / OD |
|---|---|---|---|---|
| **Supabase** (PostgreSQL, Auth, Storage, Edge Functions) | Primary database, phone OTP auth, private/public media storage, command execution | Phone (`+20`), display name, booking history, home-visit address (transient), private media, audit events | Selected Supabase region (**TBD**) | **OD-04** |
| **FCM** (Firebase Cloud Messaging) | Optional push notifications | Encrypted device push token (`token_ciphertext` AES-GCM in `private.push_devices`), template notification ID (no sensitive payload) | Google Cloud global infrastructure | Firebase credentials pending (`M8-02`) |
| **SMS / OTP Provider** | Egyptian `+20` OTP delivery | Destination phone (`+20`) + one-time code only | Provider region (**TBD**) | **OD-03** |
| **Verification Provider** (Liveness + Face Match) | Model photo verification (selfie never enters platform buckets, FR-V02) | Live selfie / face comparison processed provider-side; platform stores only `evidence_ref` + status | Provider region (**TBD**) | **OD-02** |
| **Crash Reporting Vendor** | Optional anonymized crash diagnostics | Stack trace, app version, device tier — phones/emails/JWTs scrubbed by `ScrubbedCrashReporter` | Disabled (`crash_reporting_enabled = false`) | **OD-16** |

## 2. First-Party Retention & Anonymization Controls (`M10-07`)

- **Home-visit addresses (`booking_private_details`):** revealed only to `BOOKINGS_MANAGE` when `CONFIRMED`/`COMPLETED` (`FR-S11`); blanked by `command.blank_expired_home_addresses()` after `home_address_retention_days` (default `30`, server-only config) when no dispute is open.
- **Account deletion (`DELETION_PENDING`):** anonymized by `command.process_pending_deletions()` after `account_deletion_grace_days` (default `14`, server-only config): `display_name = 'حساب محذوف'`, `phone_e164 = null`, `avatar_media_id = null`, push devices revoked; immutable bookings/agreements/audits retained per legal obligation.
- **Data export requests:** recorded via `account.requestDataExport`, manually fulfilled in V1 via owner/AAL2 `command.assemble_export_package(request_id)` returning owner-scoped records only.
- **Analytics (`retention_event_facts`):** keyed salted actor hash (`retention_actor_salt`, server-only), role, event name, synthetic flag — **zero** phone, name, address, image, terms, or payment amounts.
- **Verification media (`FR-V02`):** zero verification/selfie storage buckets exist in Supabase Storage.
