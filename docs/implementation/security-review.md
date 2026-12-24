# Security Review, Dependency Audit & Key Rotation Runbook (M10-08)

Requirement: **NFR-07**, **FR-A25**, **PRD §21 gate 3** · Acceptance Tag: **AT-57**.

## 1. Automated Scan Summary (2026-12-24)
| Check | Result | Notes |
|---|---|---|
| `tool/ci/secret_scan.ts` | **PASS** (`Guard passed.`) | Source files scanned with full `sourcePatterns`; compiled Vite JS assets (`admin/dist/assets/*.js`) scanned with `credentialPatterns` (eliminates false positive on `@supabase/supabase-js` key-prefix parser `startsWith('sb_secret_')`). |
| `tool/ci/check_raw_styles.ts` | **PASS** (`Guard passed.`) | Fixed non-motion 300ms debounce timer in `explore_screen.dart:73`. |
| `tool/ci/commerce_guard.ts` | **PASS** (`Guard passed.`) | Zero commerce routes/tables/ARB keys (`M10-11`). |
| `tool/codegen/rls_matrix_from_md.ts --check` | **PASS** | 100 `public` tables verified with RLS + matrix coverage; 0 `SECURITY DEFINER` functions in `public`. |
| `admin/` `npm audit --omit=dev` | **PASS** | `found 0 vulnerabilities`. |
| Android manifest hardening | **PASS** | `allowBackup="false"`, `fullBackupContent="false"`, `usesCleartextTraffic="false"`, `dataExtractionRules` configured. Release signing config & R8/minify wired via CI release pipeline (`M10-10`). |
| Admin HTML hardening | **PASS** | Zero inline `<script>` tags, `<meta name="referrer" content="no-referrer">`, strict `Origin` check in Edge gateway. |
| Supabase security advisors (hosted) | **GATED** | Pending staging / production deployment review. |
| Independent human security sign-off | **GATED** | Sign-off block below must be completed prior to G4/G5. |

## 2. Threat Model Walkthrough (`docs/architecture/security-model.md` §9)
- **Cross-tenant reads:** Protected by composite FKs, RLS helpers (`authz.auth_brand_can`), `security_invoker=true` views, and Edge IDOR tests (`supabase/functions/_shared/tests/idor.test.ts`, 4/4 passed).
- **Client/Guest accessing Model data:** Zero anon/client grants on `model_profiles`; `v_model_directory` requires `ACTIVE` trust + `COLLAB_DIRECTORY_VIEW`.
- **Same-session Model isolation:** Agreement-scoped RLS (`v_model_agreements`); models never see sibling models' fees/contacts.
- **Double booking under concurrency:** Exclusion constraints + locked peak-capacity check + idempotency (`M3-10` 5×200 & `M6-10` 600 trials passed).
- **Forged verification / deposit claims:** Server-verified provider callbacks only (`FakeVerificationSdk` denied in prod); role-separated manual deposit/payment acknowledgments.
- **Privilege escalation via `SECURITY DEFINER`:** 0 `SECURITY DEFINER` functions in `public`; all helpers live in non-exposed schemas (`authz`, `command`, `private`) with pinned `search_path=""`.
- **Admin account takeover:** Mandatory TOTP `aal2`, 5-minute step-up MFA for sensitive mutations, 30-min idle timeout, network allowlist (`OD-19`), audited append-only logs.
- **Secret leakage:** Zero secrets in `lib/`, `admin/src/`, `android/`, or `admin/dist/`; only publishable key ships to clients.

## 3. Key Rotation Runbook
Rotate one secret at a time; never commit values to Git or print them in logs.

| Secret | Rotation steps | Verification |
|---|---|---|
| `EDGE_COMMAND_DB_URL` | Create new password for `edge_command` role on Supabase pooler → update Edge secret → deploy/roll functions → revoke old password after 10 min drain. | `system.ping` returns 200; unauth returns 401. |
| `ATTRIBUTION_HMAC_KEY` | Generate 32-byte CSPRNG key → deploy dual-verify window (accept new + previous during `attribution_ttl_days`) → drop old key after TTL. | `share.resolve` + `attribution.touch` smoke test. |
| `PUSH_TOKEN_KEY` | Rotate AES-GCM key versioned by key ID → re-encrypt active rows in `private.push_devices` in maintenance window → retire old key. | `notifications` fake/real send test. |
| `FCM_SERVICE_ACCOUNT_JSON` | Issue new key in Google Cloud IAM → update Edge secret → send test push → delete old key ID in GCP. | Delivery succeeds; old key disabled. |
| `SMS_PROVIDER_*` | Issue secondary API credential with provider (`OD-03`) → update Edge secret → send controlled test OTP → revoke old credential. | Controlled test line receives OTP. |
| `VERIFICATION_PROVIDER_*` | Rotate API key & callback HMAC secret (`OD-02`) → dual-verify webhook window → revoke old secret. | Signed callback accepted; replay rejected. |
| `WEBHOOK_SECRET_*` | Enable new signing secret in provider dashboard → update Edge secret → verify signature header → expire old secret. | Duplicate/invalid signature returns 401. |

## 4. Independent Reviewer Sign-Off
- Reviewer Name / Role: `_pending_`
- Date: `_pending_`
- High / Critical Open Findings: `0` (automated local scans); live staging advisors pending.
- Signature / Approval Reference: `_pending_`
