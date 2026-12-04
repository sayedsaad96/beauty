$ErrorActionPreference = 'Stop'
& node (Join-Path $PSScriptRoot 'runner.mjs') verify @args
exit $LASTEXITCODE
