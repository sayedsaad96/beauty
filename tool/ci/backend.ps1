$ErrorActionPreference = 'Stop'
& node (Join-Path $PSScriptRoot 'runner.mjs') backend @args
exit $LASTEXITCODE
