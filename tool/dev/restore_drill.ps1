param(
  [switch]$DryRun,
  [Parameter(Mandatory = $false)][string]$TargetRef = $env:STAGING_PROJECT_REF,
  [Parameter(Mandatory = $false)][string]$ProdRef = $env:PROD_PROJECT_REF,
  [Parameter(Mandatory = $false)][string]$SnapshotId = "latest-staging-snapshot",
  [Parameter(Mandatory = $false)][string]$StorageObjectPath = "private-media/drill/sample.webp"
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($TargetRef)) {
  throw "TargetRef (or STAGING_PROJECT_REF) is required."
}
if (-not [string]::IsNullOrWhiteSpace($ProdRef) -and $TargetRef -eq $ProdRef) {
  throw "ABORT: TargetRef matches PROD_PROJECT_REF ($ProdRef)."
}
if ($TargetRef -match 'prod') {
  throw "ABORT: TargetRef looks like a production identifier ($TargetRef)."
}

$started = Get-Date
Write-Host "[M10-02 Restore Drill] Target=$TargetRef Snapshot=$SnapshotId DryRun=$DryRun"

$steps = @(
  "1. Verify target ($TargetRef) is isolated from production",
  "2. Restore DB snapshot '$SnapshotId' into isolated staging target",
  "3. Restore Storage object '$StorageObjectPath' and verify checksum",
  "4. Re-apply active rights withdrawals and content takedowns BEFORE enabling reads",
  "5. Run supabase/tests/database/security/privileges.test.sql and rls_matrix.test.sql",
  "6. Verify pg_cron jobs (beauty-outbox-dispatch, beauty-expiration-sweep) and outbox lag",
  "7. Record RTO/RPO timings for M10-13 Go/No-Go evidence pack"
)

foreach ($step in $steps) {
  if ($DryRun) {
    Write-Host "[DRY-RUN] $step"
  } else {
    Write-Host "[PENDING MANUAL/CLI EXECUTION] $step"
  }
}

$elapsed = (Get-Date) - $started
Write-Host ("[M10-02 Restore Drill] Completed check in {0:N2}s" -f $elapsed.TotalSeconds)
if (-not $DryRun) {
  throw "Live restore requires staging Supabase credentials and backup snapshot access."
}
