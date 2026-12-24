#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
TARGET_REF="${STAGING_PROJECT_REF:-}"
PROD_REF="${PROD_PROJECT_REF:-}"
SNAPSHOT_ID="latest-staging-snapshot"
STORAGE_OBJECT_PATH="private-media/drill/sample.webp"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --target-ref) TARGET_REF="$2"; shift 2 ;;
    --prod-ref) PROD_REF="$2"; shift 2 ;;
    --snapshot-id) SNAPSHOT_ID="$2"; shift 2 ;;
    --storage-object) STORAGE_OBJECT_PATH="$2"; shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$TARGET_REF" ]]; then
  echo "ABORT: --target-ref (or STAGING_PROJECT_REF) is required." >&2
  exit 1
fi
if [[ -n "$PROD_REF" && "$TARGET_REF" == "$PROD_REF" ]]; then
  echo "ABORT: target ref matches PROD_PROJECT_REF." >&2
  exit 1
fi
if [[ "$TARGET_REF" == *prod* ]]; then
  echo "ABORT: target ref looks like a production identifier." >&2
  exit 1
fi

echo "[M10-02 Restore Drill] Target=$TARGET_REF Snapshot=$SNAPSHOT_ID DryRun=$DRY_RUN"
for step in \
  "1. Verify target ($TARGET_REF) is isolated from production" \
  "2. Restore DB snapshot '$SNAPSHOT_ID' into isolated staging target" \
  "3. Restore Storage object '$STORAGE_OBJECT_PATH' and verify checksum" \
  "4. Re-apply active rights withdrawals and content takedowns BEFORE enabling reads" \
  "5. Run supabase/tests/database/security/privileges.test.sql and rls_matrix.test.sql" \
  "6. Verify pg_cron jobs (beauty-outbox-dispatch, beauty-expiration-sweep) and outbox lag" \
  "7. Record RTO/RPO timings for M10-13 Go/No-Go evidence pack"; do
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[DRY-RUN] $step"
  else
    echo "[PENDING MANUAL/CLI EXECUTION] $step"
  fi
done

if [[ "$DRY_RUN" -ne 1 ]]; then
  echo "Live restore requires staging Supabase credentials and backup snapshot access." >&2
  exit 1
fi
