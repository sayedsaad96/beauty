$ErrorActionPreference = 'Stop'
& node (Join-Path $PSScriptRoot 'runner.mjs') e2e @args
exit $LASTEXITCODE
