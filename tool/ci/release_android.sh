#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
FLAVOR="staging"
VERSION_CODE="${CI_BUILD_NUMBER:-}"
VERSION_NAME="1.0.0"
UPLOAD_PLAY=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --flavor) FLAVOR="$2"; shift 2 ;;
    --version-code) VERSION_CODE="$2"; shift 2 ;;
    --version-name) VERSION_NAME="$2"; shift 2 ;;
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

ENV_FILE="env/${FLAVOR}.json"
if [[ "$FLAVOR" == "prod" ]]; then
  BUILD_ARGS=(build appbundle --release --flavor prod --build-number="$VERSION_CODE" --build-name="$VERSION_NAME" --dart-define-from-file="$ENV_FILE")
else
  BUILD_ARGS=(build apk --release --split-per-abi --flavor staging --build-number="$VERSION_CODE" --build-name="$VERSION_NAME" --dart-define-from-file="$ENV_FILE")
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
flutter "${BUILD_ARGS[@]}"
deno run --allow-read tool/ci/secret_scan.ts
