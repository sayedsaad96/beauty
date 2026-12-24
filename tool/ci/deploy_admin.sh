#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
ENVIRONMENT="staging"
ALLOWLIST_CONFIG="${ADMIN_ALLOWLIST_CONFIG:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --env) ENVIRONMENT="$2"; shift 2 ;;
    --allowlist) ALLOWLIST_CONFIG="$2"; shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ "$ENVIRONMENT" != "staging" && "$ENVIRONMENT" != "prod" ]]; then
  echo "Invalid environment: $ENVIRONMENT (expected staging|prod)" >&2
  exit 1
fi
if [[ "$DRY_RUN" -ne 1 && "${OD19_HOSTING_APPROVED:-}" != "true" ]]; then
  echo "GATED (OD-19): Live Admin deploy requires OD19_HOSTING_APPROVED=true and allowlist config." >&2
  exit 1
fi
if [[ "$DRY_RUN" -ne 1 && -z "$ALLOWLIST_CONFIG" ]]; then
  echo "GATED (OD-19): ADMIN_ALLOWLIST_CONFIG is required." >&2
  exit 1
fi

echo "[M10-10 Deploy Admin] Env=$ENVIRONMENT DryRun=$DRY_RUN"
echo "Steps: npm ci -> npm run build -> deno run --allow-read tool/ci/secret_scan.ts -> static deploy behind allowlist"
if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[DRY-RUN] Admin bundle requires network allowlist (OD-19) and zero secrets."
  exit 0
fi

(cd admin && npm ci && npm run build)
deno run --allow-read tool/ci/secret_scan.ts
