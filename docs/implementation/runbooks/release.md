# Release & Rollback Runbook (M10-10)

Requirements: **PD-14**, **Design §11.3** · Gated items: **OD-06** (Play upload / final `applicationId`), **OD-19** (Admin hosting & network allowlist).

## 1. Tag-Based Release Workflow
1. Create annotated release tag `vX.Y.Z-rcN` (staging) or `vX.Y.Z` (prod) on a verified `main` commit.
2. Confirm full CI green (`tool/ci/verify`, `tool/ci/backend`, `at_coverage.ts --enforce G4|G5`).
3. **Database migration promotion (staging → prod):**
   - Take & verify encrypted backup snapshot first.
   - Obtain manual owner approval.
   - Replay pending migrations in strict timestamp order (`forward-fix only` — never edit or revert applied migrations).
4. **Android build:**
   - Staging split APK: `pwsh -File tool/ci/release_android.ps1 -Flavor staging -VersionCode <CI_NUM> -VersionName X.Y.Z`
   - Production AAB (requires `OD-06`): `pwsh -File tool/ci/release_android.ps1 -Flavor prod -VersionCode <CI_NUM> -VersionName X.Y.Z -UploadPlay`
   - Signing material (`android/key.properties`, `*.jks`) is injected solely via CI secrets (never committed).
5. **Admin static deploy (requires `OD-19`):**
   - `pwsh -File tool/ci/deploy_admin.ps1 -Environment staging|prod -AllowlistConfig <path>`
   - Must run behind IP/VPN/Zero-Trust allowlist; `secret_scan.ts` runs before upload.

## 2. Rollback Policy
- **Database migrations:** Forward-fix only. Ship a new corrective migration (`supabase migration new ...`) rather than editing applied history. If emergency mitigation is needed, pause affected feature flag via Admin `/system/emergency` or `/system/flags`.
- **Android app:** Halt staged Play rollout and promote previous healthy AAB version code.
- **Admin console:** Re-deploy previous immutable static bundle artifact while keeping allowlist active.
