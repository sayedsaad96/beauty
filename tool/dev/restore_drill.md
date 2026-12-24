# Staging Database & Storage Restore Drill (M10-02)

Reproducible procedure for restoring a staging snapshot and verifying one private Storage object, RLS permissions, and takedown re-application before re-opening reads.

> **Safety rule:** Never run this drill against a production project reference. Both `restore_drill.ps1` and `restore_drill.sh` reject missing project refs or any ref matching `PROD_PROJECT_REF`.

## Prerequisites
- Staging project reference (`STAGING_PROJECT_REF`) distinct from production (`PROD_PROJECT_REF`).
- Latest verified encrypted backup snapshot ID from Supabase Dashboard / CLI.
- One synthetic private Storage object path inside `private-media` or `model-media`.
- Recorded list of active rights withdrawals / content takedowns (`media_assets` / `public_portfolio_projection` retired generations).

## Steps & Timing Log

| Step | Action | Expected outcome | Recorded duration |
|---|---|---|---|
| 1 | Verify target ref ≠ `PROD_PROJECT_REF` | Safety guard passes | `_pending staging_` |
| 2 | Restore PostgreSQL snapshot into isolated staging DB | All migrations & row counts match snapshot manifest | `_pending staging_` |
| 3 | Restore one Storage object into `private-media` | SHA-256 matches original manifest | `_pending staging_` |
| 4 | Re-apply active rights withdrawals & takedowns BEFORE opening reads | Withdrawn public generations stay removed (`404`) | `_pending staging_` |
| 5 | Verify `anon` and cross-tenant reads denied; owner reads allowed | `privileges.test.sql` & `rls_matrix.test.sql` pass | `_pending staging_` |
| 6 | Re-verify `pg_cron` jobs (`beauty-outbox-dispatch`, `beauty-expiration-sweep`) | Jobs healthy; 0 stuck claims | `_pending staging_` |
| 7 | Re-open staging reads & record RTO / RPO | Logged in M10-13 evidence pack | `_pending staging_` |

## Dry Run (Local)
- PowerShell: `pwsh -File tool/dev/restore_drill.ps1 -DryRun -TargetRef staging-dryrun -ProdRef prod-protected`
- Bash: `bash tool/dev/restore_drill.sh --dry-run --target-ref staging-dryrun --prod-ref prod-protected`

## Exit Criteria
Another engineer can execute steps 1–7 end-to-end on staging without undocumented steps, and total RTO + takedown verification time is recorded in `docs/implementation/go-no-go/<date>.md`.
