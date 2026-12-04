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
