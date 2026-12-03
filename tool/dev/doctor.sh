#!/usr/bin/env bash
# Read-only local toolchain diagnostics.
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
manifest="$root/tool/versions.json"
failed=0
node_manifest=$manifest
if command -v cygpath >/dev/null 2>&1; then node_manifest=$(cygpath -w "$manifest"); fi
if [[ ! -f "$manifest" ]]; then
  echo '[WARN] tool/versions.json is missing; exact version checks are unavailable (M0-02).'
elif ! command -v node >/dev/null 2>&1 || ! node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$node_manifest" 2>/dev/null; then
  echo '[FAIL] Cannot read tool/versions.json (valid JSON and Node are required).'
  failed=1
fi
check_version() {
  local name=$1 cmd=$2 key=$3 hint=$4 output actual expected
  shift 4
  if ! command -v "$cmd" >/dev/null 2>&1; then echo "[FAIL] $name missing. $hint"; failed=1; return; fi
  if ! output=$("$cmd" "$@" 2>&1); then echo "[FAIL] $name version unavailable. $hint"; failed=1; return; fi
  actual=$(printf '%s\n' "$output" | sed -nE 's/^[^0-9]*([0-9]+(\.[0-9]+)+([-+][[:alnum:].-]+)?).*/\1/p' | head -n 1)
  if [[ -z $actual ]]; then echo "[FAIL] $name version unavailable. $hint"; failed=1; return; fi
  if [[ -f $manifest && -n $key ]]; then
    expected=$(node -e 'const v=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))[process.argv[2]]; if(v === undefined || v === null || v === "") process.exit(1); process.stdout.write(String(v))' "$node_manifest" "$key" 2>/dev/null) || { echo "[FAIL] $name has no readable version in tool/versions.json"; failed=1; return; }
    if [[ $actual != "$expected" ]]; then echo "[FAIL] $name $actual (expected $expected). $hint"; failed=1; return; fi
  fi
  echo "[OK] $name $actual"
}
check_version Flutter flutter flutter 'Install Flutter: https://docs.flutter.dev/get-started/install' --version --machine --no-version-check
check_version Dart dart dart 'Add Flutter bundled Dart to PATH.' --version
check_version Node node node 'Install Node.js: https://nodejs.org/' --version
check_version npm npm '' 'Install npm with Node.js.' --version
check_version Git git '' 'Install Git: https://git-scm.com/downloads' --version
check_version Deno deno deno 'Install Deno: https://docs.deno.com/runtime/getting_started/installation/' --version
check_version 'Supabase CLI' supabase supabase_cli 'Install Supabase CLI: https://supabase.com/docs/guides/local-development/cli/getting-started' --version
java_cmd=java
if [[ -n ${JAVA_HOME:-} ]] && command -v cygpath >/dev/null 2>&1; then JAVA_HOME=$(cygpath -u "$JAVA_HOME"); fi
if ! command -v java >/dev/null 2>&1; then
  if [[ -n ${JAVA_HOME:-} && -x "$JAVA_HOME/bin/java" ]]; then java_cmd="$JAVA_HOME/bin/java"
  elif [[ -n ${ProgramFiles:-} && -x "$ProgramFiles/Android/Android Studio/jbr/bin/java.exe" ]]; then java_cmd="$ProgramFiles/Android/Android Studio/jbr/bin/java.exe"; fi
fi
check_version Java "$java_cmd" java 'Install a JDK or Android Studio and set JAVA_HOME.' -version
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}
if [[ -z $sdk ]]; then case $(uname -s) in Darwin*) sdk="$HOME/Library/Android/sdk" ;; MINGW*|MSYS*) sdk="${LOCALAPPDATA:-$HOME/AppData/Local}/Android/Sdk" ;; *) sdk="$HOME/Android/Sdk" ;; esac; fi
if command -v cygpath >/dev/null 2>&1; then sdk=$(cygpath -u "$sdk"); fi
if [[ ! -d $sdk ]]; then echo '[FAIL] Android SDK missing. Install it with Android Studio and set ANDROID_HOME.'; failed=1
else
  expected=''
  if [[ -f $manifest ]]; then expected=$(node -e 'const v=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")).android_compile_sdk; if(v === undefined || v === null || v === "") process.exit(1); process.stdout.write(String(v))' "$node_manifest" 2>/dev/null) || { echo '[FAIL] android_compile_sdk missing or unreadable in tool/versions.json'; failed=1; }; fi
  if [[ -n $expected && ! -d "$sdk/platforms/android-$expected" ]]; then echo "[FAIL] Android SDK platform $expected missing. Install it in SDK Manager."; failed=1
  else platforms=("$sdk"/platforms/android-*); if [[ ! -d ${platforms[0]} ]]; then echo '[FAIL] No Android SDK platform installed. Use SDK Manager.'; failed=1; else echo "[OK] Android SDK: $sdk (platforms: ${platforms[*]##*/})"; fi; fi
fi
emulator="$sdk/emulator/emulator"
if [[ ! -f $emulator && -f $emulator.exe ]]; then emulator="$emulator.exe"; fi
check_version 'Android emulator' "$emulator" '' 'Install Android Emulator with SDK Manager.' -version
if command -v docker >/dev/null 2>&1; then
  check_version Docker docker '' 'Install Docker Desktop.' --version
  if docker info >/dev/null 2>&1; then
    echo '[OK] Docker daemon running'
  else
    echo '[FAIL] Docker daemon unavailable. Start Docker Desktop.'
    failed=1
  fi
else
  echo '[FAIL] Docker missing. Install and start Docker Desktop: https://docs.docker.com/get-docker/'
  failed=1
fi
exit "$failed"
