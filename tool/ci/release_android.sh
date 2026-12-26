#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
FLAVOR="staging"
VERSION_CODE="${CI_BUILD_NUMBER:-}"
VERSION_NAME="1.0.0"
UPLOAD_PLAY=0
APP_ID="${BEAUTY_APPLICATION_ID:-}"
LINK_DOMAIN="${BEAUTY_LINK_DOMAIN:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --flavor) FLAVOR="$2"; shift 2 ;;
    --version-code) VERSION_CODE="$2"; shift 2 ;;
    --version-name) VERSION_NAME="$2"; shift 2 ;;
    --application-id) APP_ID="$2"; shift 2 ;;
    --link-domain) LINK_DOMAIN="$2"; shift 2 ;;
    --upload-play) UPLOAD_PLAY=1; shift ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ "$FLAVOR" != "staging" && "$FLAVOR" != "prod" ]]; then
  echo "Invalid flavor: $FLAVOR (expected staging|prod)" >&2
  exit 1
fi
if [[ -z "$VERSION_CODE" ]]; then
  if [[ "$DRY_RUN" -eq 1 ]]; then VERSION_CODE="1"
  else echo "CI_BUILD_NUMBER (or --version-code) is required." >&2; exit 1
  fi
fi
if [[ "$UPLOAD_PLAY" -eq 1 && "${OD06_PLAY_APPROVED:-}" != "true" ]]; then
  echo "GATED (OD-06): Play internal track upload requires OD06_PLAY_APPROVED=true." >&2
  exit 1
fi
if [[ "$FLAVOR" == "prod" && "$DRY_RUN" -eq 0 ]]; then
  if [[ -z "$APP_ID" || "$APP_ID" == "com.example.beauty" ]]; then
    echo "GATED (OD-06): prod release requires BEAUTY_APPLICATION_ID (non-placeholder)." >&2
    exit 1
  fi
  if [[ -z "$LINK_DOMAIN" || "$LINK_DOMAIN" == "beauty.example" ]]; then
    echo "GATED (OD-05): prod release requires BEAUTY_LINK_DOMAIN (non-placeholder)." >&2
    exit 1
  fi
fi

ENV_FILE="env/${FLAVOR}.json"
if [[ "$FLAVOR" == "prod" ]]; then
  BUILD_ARGS=(build appbundle --release --flavor prod -t lib/main_prod.dart --build-number="$VERSION_CODE" --build-name="$VERSION_NAME" --dart-define-from-file="$ENV_FILE")
else
  BUILD_ARGS=(build apk --release --split-per-abi --flavor staging -t lib/main_staging.dart --build-number="$VERSION_CODE" --build-name="$VERSION_NAME" --dart-define-from-file="$ENV_FILE")
fi

echo "[M10-10 Release Android] Flavor=$FLAVOR Version=${VERSION_NAME}+${VERSION_CODE} DryRun=$DRY_RUN UploadPlay=$UPLOAD_PLAY"
echo "Command: flutter ${BUILD_ARGS[*]}"
echo "Post-build guard: deno run --allow-read tool/ci/secret_scan.ts"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[DRY-RUN] Keystore never committed; CI injects android/key.properties from secrets."
  exit 0
fi

test -f android/key.properties || { echo "Missing android/key.properties" >&2; exit 1; }
test -f "$ENV_FILE" || { echo "Missing $ENV_FILE" >&2; exit 1; }
if [[ -n "$APP_ID" ]]; then export ORG_GRADLE_PROJECT_beautyApplicationId="$APP_ID"; fi
if [[ -n "$LINK_DOMAIN" ]]; then export ORG_GRADLE_PROJECT_linkDomain="$LINK_DOMAIN"; fi
flutter "${BUILD_ARGS[@]}"
deno run --allow-read tool/ci/secret_scan.ts
