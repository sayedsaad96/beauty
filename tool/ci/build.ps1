$ErrorActionPreference = 'Stop'
& node (Join-Path $PSScriptRoot 'runner.mjs') build @args
exit $LASTEXITCODE
