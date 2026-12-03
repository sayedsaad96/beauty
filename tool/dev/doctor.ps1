$ErrorActionPreference = 'Continue'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$manifest = Join-Path $root 'tool/versions.json'
$failed = $false
$versions = $null
if (Test-Path $manifest) {
  try { $versions = Get-Content -Raw $manifest | ConvertFrom-Json } catch { Write-Host '[FAIL] Invalid tool/versions.json'; $failed = $true }
} else { Write-Host '[WARN] tool/versions.json is missing; exact version checks are unavailable (M0-02).' }
function Check-Version($name, $command, $arguments, $key, $hint) {
  $exe = Get-Command $command -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $exe) { Write-Host "[FAIL] $name missing. $hint"; $script:failed = $true; return }
  $output = (& $exe.Source @arguments 2>&1 | Out-String)
  if ($LASTEXITCODE -ne 0 -or $output -notmatch '(\d+(?:\.\d+)+(?:[-+][\w.-]+)?)') { Write-Host "[FAIL] $name version unavailable. $hint"; $script:failed = $true; return }
  $actual = $Matches[1]
  $expected = if ($versions -and $key) { $versions.$key } else { $null }
  if ($versions -and $key -and ($null -eq $expected -or "$expected" -eq '')) { Write-Host "[FAIL] $name has no version in tool/versions.json"; $script:failed = $true; return }
  if ($null -ne $expected -and "$expected" -ne $actual) { Write-Host "[FAIL] $name $actual (expected $expected). $hint"; $script:failed = $true } else { Write-Host "[OK] $name $actual" }
}
Check-Version 'Flutter' flutter @('--version', '--machine', '--no-version-check') flutter 'Install the pinned Flutter SDK: https://docs.flutter.dev/get-started/install'
Check-Version 'Dart' dart @('--version') dart 'Add Flutter bundled Dart to PATH.'
Check-Version 'Node' node @('--version') node 'Install Node.js: https://nodejs.org/'
Check-Version 'npm' npm @('--version') $null 'Install npm with Node.js.'
Check-Version 'Git' git @('--version') $null 'Install Git: https://git-scm.com/downloads'
Check-Version 'Deno' deno @('--version') deno 'Install Deno: https://docs.deno.com/runtime/getting_started/installation/'
Check-Version 'Supabase CLI' supabase @('--version') supabase_cli 'Install the Supabase CLI: https://supabase.com/docs/guides/local-development/cli/getting-started'
$java = Get-Command java -ErrorAction SilentlyContinue | Select-Object -First 1
if ($java) { $javaPath = $java.Source } elseif ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin/java.exe'))) { $javaPath = Join-Path $env:JAVA_HOME 'bin/java.exe' } elseif (Test-Path "$env:ProgramFiles/Android/Android Studio/jbr/bin/java.exe") { $javaPath = "$env:ProgramFiles/Android/Android Studio/jbr/bin/java.exe" } else { $javaPath = 'java' }
Check-Version 'Java' $javaPath @('-version') java 'Install a JDK or Android Studio and set JAVA_HOME.'
$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
$expectedSdk = if ($versions) { $versions.android_compile_sdk } else { $null }
if (-not (Test-Path $sdk)) { Write-Host '[FAIL] Android SDK missing. Install it with Android Studio and set ANDROID_HOME.'; $failed = $true }
elseif ($versions -and ($null -eq $expectedSdk -or "$expectedSdk" -eq '')) { Write-Host '[FAIL] android_compile_sdk missing from tool/versions.json'; $failed = $true }
elseif ($expectedSdk -and -not (Test-Path (Join-Path $sdk "platforms/android-$expectedSdk"))) { Write-Host "[FAIL] Android SDK platform $expectedSdk missing. Install it in SDK Manager."; $failed = $true }
elseif (-not (Get-ChildItem (Join-Path $sdk 'platforms/android-*') -Directory -ErrorAction SilentlyContinue)) { Write-Host '[FAIL] No Android SDK platform installed. Use SDK Manager.'; $failed = $true }
else { $platforms = (Get-ChildItem (Join-Path $sdk 'platforms/android-*') -Directory | Select-Object -ExpandProperty Name) -join ', '; Write-Host "[OK] Android SDK: $sdk ($platforms)" }
$emulator = Join-Path $sdk 'emulator/emulator.exe'
Check-Version 'Android emulator' $emulator @('-version') $null 'Install Android Emulator with SDK Manager.'
$docker = Get-Command docker -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $docker) {
  Write-Host '[FAIL] Docker missing. Install and start Docker Desktop: https://docs.docker.com/get-docker/'
  $failed = $true
} else {
  Check-Version 'Docker' docker @('--version') $null 'Install Docker Desktop.'
  & $docker.Source info *> $null
  if ($LASTEXITCODE -ne 0) {
    Write-Host '[FAIL] Docker daemon unavailable. Start Docker Desktop.'
    $failed = $true
  } else {
    Write-Host '[OK] Docker daemon running'
  }
}
if ($failed) { exit 1 } else { exit 0 }
