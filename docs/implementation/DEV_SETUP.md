# Developer setup

V1 builds the Flutter app for Android only. The iOS host is kept for a future release.

Install the versions recorded in `tool/versions.json`. Run `./tool/dev/doctor.ps1` in PowerShell on Windows, or `bash tool/dev/doctor.sh` on macOS, Linux, or Git Bash. The scripts are read-only, report missing tools and mismatched pinned versions, and exit nonzero on failure. Until the manifest exists they warn and check availability without comparing versions. npm, Git, and the emulator are checked for availability and version but are not pinned.

1. Install Flutter and put Flutter and its bundled Dart on PATH. Use Android Studio's SDK Manager to install the Android SDK, Android Emulator, and the SDK platform matching `android_compile_sdk`. Set `ANDROID_HOME` to the SDK directory. Set `JAVA_HOME` to a compatible JDK, such as `D:/Android Studio/jbr` for an Android Studio installation at `D:/Android Studio`. [Flutter setup](https://docs.flutter.dev/get-started/install) · [Android Studio](https://developer.android.com/studio)
2. Install Node.js with npm, Git, and Deno. [Node.js](https://nodejs.org/) · [Git](https://git-scm.com/downloads) · [Deno](https://docs.deno.com/runtime/getting_started/installation/)
3. Install the pinned Supabase CLI through npm, Scoop, or Homebrew. For a project-local npm installation, add `node_modules/.bin` to PATH so the doctor finds `supabase`. [Supabase CLI installation](https://supabase.com/docs/guides/local-development/cli/getting-started)
4. Create a virtual device with a system image matching the application's `targetSdk` in Android Studio Device Manager. Start it before running the app.

Copy `env/dev.example.json` to `env/dev.json` and set the hosted development project's HTTPS URL, publishable key, and link domain. Set `FUNCTIONS_URL` to the project URL followed by `/functions/v1` and keep `FLAVOR` as `dev`. Git tracks the placeholder examples. The actual `env/dev.json` stays local. [Supabase API keys](https://supabase.com/docs/guides/getting-started/api-keys)

With the emulator running and `env/dev.json` configured, launch the app:

```sh
flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/dev.json
```

## CI checks

Run the provider-independent scripts from the repository root. Use `bash tool/ci/<stage>.sh` on Bash or `./tool/ci/<stage>.ps1` on PowerShell.

| Stage | Inputs and output |
| --- | --- |
| `verify` | Pinned Flutter, Dart, Deno and Node. Runs static checks, Flutter tests, Edge unit tests, schema checks, Admin tests and the three CI guards. Windows also compares the committed Flutter golden. |
| `e2e` | Install Chromium in `admin/` with `npm ci` and `npx --no-install playwright install chromium`. Runs Admin Playwright tests. Once `integration_test/` contains Flutter tests, start an Android emulator and set `CI_E2E_DART_DEFINES_FILE` to a `dev` defines file for the isolated hosted test project. |
| `build` | Uses the Android SDK and JDK to build a staging APK and AAB, builds Admin, and scans the output for secrets. By default it uses `env/staging.example.json`, which points to `example.invalid`. Set `CI_DART_DEFINES_FILE` to a staging file with publishable client configuration when producing a runnable staging build. |
| `backend` | Requires `psql`, `pg_prove` and a fresh disposable hosted Supabase test project. Replays the migration files against that target, runs the pgTAP suite, and checks the hosted Edge health endpoint. |

### Hosted backend checks

Deploy `health` to the disposable test project and configure it to accept the publishable `apikey` header before running the backend check. Use synthetic fixtures. Provision a fresh test database for each migration replay.

| Input | Value |
| --- | --- |
| `CI_TEST_DISPOSABLE_PROJECT_REF` | Project reference for the disposable hosted target |
| `CI_TEST_SUPABASE_URL` | `https://<test-project-ref>.supabase.co` |
| `CI_TEST_SUPABASE_PUBLISHABLE_KEY` | Publishable key for the disposable project |
| `CI_TEST_DATABASE_URL` | Direct or session-pooler PostgreSQL URI for the disposable database, with a percent-encoded password. The runner requires TLS. |
| `CI_PROTECTED_PROJECT_REFS` | Comma-separated references for all dev, staging and production app projects |

The [reference GitHub Actions workflow](../../.github/workflows/ci.yml) runs verification on pushes and pull requests, Admin E2E on pull requests to `main` and nightly, and sample staging builds on `main`. To enable its hosted job, set the repository variable `BEAUTY_BACKEND_CI` to `true` and put the inputs above in the `ci-backend` GitHub environment. Store the URI and publishable key as environment secrets. Limit the environment to trusted runs. For scheduled Android tests once the suite exists, set the repository variable `CI_E2E_DART_DEFINES_JSON` to the isolated project's public `dev` defines JSON. Keep server credentials out of all client defines.

[Supabase isolated environments](https://supabase.com/docs/guides/deployment/branching) · [GitHub environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)
