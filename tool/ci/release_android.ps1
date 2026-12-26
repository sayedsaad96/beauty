param(
  [switch]$DryRun,
  [ValidateSet("staging", "prod")][string]$Flavor = "staging",
  [string]$VersionCode = $env:CI_BUILD_NUMBER,
  [string]$VersionName = "1.0.0",
  [string]$ApplicationId = $env:BEAUTY_APPLICATION_ID,
  [string]$LinkDomain = $env:BEAUTY_LINK_DOMAIN,
  [switch]$UploadPlay
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($VersionCode)) {
  if ($DryRun) {
    $VersionCode = "1"
  } else {
    throw "CI_BUILD_NUMBER (or -VersionCode) is required."
  }
}

if ($UploadPlay -and $env:OD06_PLAY_APPROVED -ne "true") {
  throw "GATED (OD-06): Play internal track upload requires OD06_PLAY_APPROVED=true, final trade name, applicationId, and Play Console account."
}

if ($Flavor -eq "prod" -and -not $DryRun) {
  if ([string]::IsNullOrWhiteSpace($ApplicationId) -or $ApplicationId -eq "com.example.beauty") {
    throw "GATED (OD-06): prod release requires BEAUTY_APPLICATION_ID (non-placeholder)."
  }
  if ([string]::IsNullOrWhiteSpace($LinkDomain) -or $LinkDomain -eq "beauty.example") {
    throw "GATED (OD-05): prod release requires BEAUTY_LINK_DOMAIN (non-placeholder)."
  }
}

$envFile = "env/$Flavor.json"
$artifact = if ($Flavor -eq "prod") {
  "appbundle --release --flavor prod -t lib/main_prod.dart --build-number=$VersionCode --build-name=$VersionName --dart-define-from-file=$envFile"
} else {
  "apk --release --split-per-abi --flavor staging -t lib/main_staging.dart --build-number=$VersionCode --build-name=$VersionName --dart-define-from-file=$envFile"
}

Write-Host "[M10-10 Release Android] Flavor=$Flavor Version=$VersionName+$VersionCode DryRun=$DryRun UploadPlay=$UploadPlay"
Write-Host "Command: flutter build $artifact"
Write-Host "Post-build guard: deno run --allow-read tool/ci/secret_scan.ts"

if ($DryRun) {
  Write-Host "[DRY-RUN] Keystore never committed; CI injects android/key.properties from secrets."
  if ($UploadPlay) { Write-Host "[DRY-RUN] Would upload AAB to Play internal track." }
  exit 0
}

if (-not (Test-Path "android/key.properties")) {
  throw "Missing android/key.properties (must be provisioned from CI secrets; see android/key.properties.example)."
}
if (-not (Test-Path $envFile)) {
  throw "Missing $envFile."
}

if (-not [string]::IsNullOrWhiteSpace($ApplicationId)) {
  $env:ORG_GRADLE_PROJECT_beautyApplicationId = $ApplicationId
}
if (-not [string]::IsNullOrWhiteSpace($LinkDomain)) {
  $env:ORG_GRADLE_PROJECT_linkDomain = $LinkDomain
}

Invoke-Expression "flutter build $artifact"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
deno run --allow-read tool/ci/secret_scan.ts
exit $LASTEXITCODE
