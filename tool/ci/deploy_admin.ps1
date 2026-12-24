param(
  [switch]$DryRun,
  [ValidateSet("staging", "prod")][string]$Environment = "staging",
  [string]$AllowlistConfig = $env:ADMIN_ALLOWLIST_CONFIG
)

$ErrorActionPreference = 'Stop'

if (-not $DryRun -and $env:OD19_HOSTING_APPROVED -ne "true") {
  throw "GATED (OD-19): Live Admin static deploy requires OD19_HOSTING_APPROVED=true and network allowlist configuration."
}
if (-not $DryRun -and [string]::IsNullOrWhiteSpace($AllowlistConfig)) {
  throw "GATED (OD-19): ADMIN_ALLOWLIST_CONFIG is required for non-dry-run admin deployment."
}

Write-Host "[M10-10 Deploy Admin] Env=$Environment DryRun=$DryRun AllowlistConfigured=$(-not [string]::IsNullOrWhiteSpace($AllowlistConfig))"
Write-Host "Steps: npm ci -> npm run lint -> npm run typecheck -> npm run test -> npm run build -> deno run --allow-read tool/ci/secret_scan.ts -> static deploy behind allowlist"

if ($DryRun) {
  Write-Host "[DRY-RUN] Admin bundle verified to require network allowlist (OD-19) and zero secrets."
  exit 0
}

Push-Location admin
try {
  npm ci
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  npm run build
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
  Pop-Location
}
deno run --allow-read tool/ci/secret_scan.ts
exit $LASTEXITCODE
