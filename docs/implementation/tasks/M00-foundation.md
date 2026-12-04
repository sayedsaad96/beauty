# M0 — Repository, Toolchain & Skeletons

Goal: a reproducible repo where Flutter, hosted Supabase, Edge Functions, contracts and the Admin SPA build and test in CI, with the design-system foundation in place. No product features.

---

### M0-01 — Initialize git repository and conventions
- **Depends on:** — · **Requirements:** NFR-06 (process), Design §16.3 item 7 · **UI reference:** —
- **Files:** `.gitignore` (extend), `.gitattributes`, `.editorconfig`, `docs/implementation/CONTRIBUTING.md`
- **Steps:**
  1. `git init`; default branch `main`.
  2. Extend `.gitignore`: `supabase/.branches`, `supabase/.temp`, `**/.env*`, `!admin/.env.example`, `env/*.json`, `!env/*.example.json` (place exceptions after ignores), `admin/node_modules`, `admin/dist`, `coverage/`, `*.keystore`, `key.properties`, `android/app/google-services.json`.
  3. `.gitattributes`: `* text=auto eol=lf`; `*.ps1 eol=crlf`; binary for `*.png *.ttf *.otf *.webp *.jar`.
  4. `.editorconfig`: LF, UTF-8, 2 spaces (Dart/TS/SQL/MD).
  5. `CONTRIBUTING.md`: one task per commit/PR, message `<task-id>: <title>`, branch `task/<task-id>-<slug>`, never commit secrets, never edit applied migrations.
  6. Initial commit containing the current scaffold and `docs/`.
- **Acceptance criteria:** `git status` clean after commit; `git check-ignore` confirms that `env/dev.json`, `admin/.env.local` and keystores are ignored, and `env/dev.example.json` and `admin/.env.example` can be committed.
- **Tests:** none (process task).
- **DoD:** `docs/design/figma-make-source/` committed as reference (it is not built).

### M0-02 — Pin the toolchain and verify the Dart SDK constraint
- **Depends on:** M0-01 · **Requirements:** DOC-38 · **UI reference:** —
- **Files:** `pubspec.yaml`, `pubspec.lock`, `tool/versions.json`
- **Steps:**
  1. Read the active Flutter SDK and its bundled Dart version with `flutter --version`. Compare with `environment.sdk` in `pubspec.yaml`.
  2. The 2 Dec 2026 check found stable Dart 3.14.0 within `^3.13.1`. Pin the compatible stable toolchain. If another machine has an older Dart, align its Flutter SDK with the project constraint and verify dependency resolution.
  3. Create `tool/versions.json` with `flutter`, `dart`, `supabase_cli`, `deno`, `node`, `java`, `android_compile_sdk` exact versions used.
  4. `flutter pub get` succeeds; `flutter analyze` and `flutter test` pass on the scaffold.
- **Acceptance criteria:** clean `flutter pub get`; versions file present and accurate.
- **Tests:** existing `test/widget_test.dart` passes (it is replaced in M0-05).
- **DoD:** versions recorded; no other code changes.

### M0-03 — Local developer toolchain check script
- **Depends on:** M0-01 · **Requirements:** DOC-39 · **UI reference:** —
- **Files:** `tool/dev/doctor.ps1`, `tool/dev/doctor.sh`, `docs/implementation/DEV_SETUP.md`
- **Steps:**
  1. Check for Flutter, Dart, Android SDK and emulator, Java, Supabase CLI, Deno, Node, npm, and Git. Compare pinned versions with `tool/versions.json` when available. Print installation hints and exit nonzero when a required tool is missing.
  2. Document tool setup for Windows, macOS, and Linux, including emulator creation and the hosted HTTPS configuration for the `dev` flavor.
- **Acceptance criteria:** missing tools produce actionable install hints and a non-zero exit; a matching complete installation exits 0.
- **Tests:** run both scripts; paste output in `progress.md`.
- **DoD:** script is idempotent and read-only.

### M0-04 — Remove unused platform folders
- **Depends on:** M0-02 · **Requirements:** PD-01, ADR-16 · **UI reference:** —
- **Files:** delete `web/`, `linux/`, `macos/`, `windows/`; keep `android/`, `ios/`; update `.metadata` if needed
- **Steps:** delete folders; run `flutter build apk --debug`; ensure no references remain (`flutter analyze`).
- **Acceptance criteria:** debug APK builds; repo contains only `android/` and `ios/` platform hosts.
- **Tests:** build command output in `progress.md`.
- **DoD:** `ios/` untouched and documented as "not built in V1" in `DEV_SETUP.md`.

### M0-05 — Flutter app skeleton, flavors and lint baseline
- **Depends on:** M0-04 · **Requirements:** ADR-16, ADR-20, ADR-29 · **UI reference:** —
- **Files:** `lib/main_dev.dart`, `lib/main_staging.dart`, `lib/main_prod.dart`, `lib/app/bootstrap.dart`, `lib/app/app.dart`, `lib/core/env/env.dart`, `env/dev.example.json`, `env/staging.example.json`, `env/prod.example.json`, `pubspec.yaml`, `l10n.yaml`, `lib/l10n/app_ar.arb`, `analysis_options.yaml`, `android/app/build.gradle.kts` (productFlavors dev/staging/prod with applicationIdSuffix `.dev`/`.staging`), `test/app/app_smoke_test.dart`; delete `lib/main.dart` counter code and `test/widget_test.dart`
- **Steps:**
  1. Create the folder layout from `system-architecture.md` §4 (empty `features/` subfolders are not needed; create as used).
  2. `Env` reads `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `FUNCTIONS_URL`, `FLAVOR`, `LINK_DOMAIN` via `--dart-define-from-file`; throws a clear error when missing. Example files contain placeholders only.
  3. Android product flavors; keep `applicationId = "com.example.beauty"` (OD-06) with flavor suffixes.
  4. `analysis_options.yaml`: `flutter_lints` + strict casts/inference/raw types, `prefer_relative_imports: false`, `always_use_package_imports: true`, `avoid_print: true`.
  5. Add dependencies (latest stable compatible; record in lock): `flutter_riverpod`, `go_router`, `supabase_flutter`, `freezed_annotation`, `json_annotation`, `intl`, `flutter_localizations` (sdk), `timezone`, `uuid`, `url_launcher`, `app_links`, `cached_network_image`, `image_picker`, `flutter_image_compress`, `share_plus`; dev: `build_runner`, `freezed`, `json_serializable`, `mocktail`, `integration_test` (sdk).
  6. Enable `flutter.generate` in `pubspec.yaml`, configure `l10n.yaml` with `app_ar.arb` as the template, add `appTitle`, and register the generated localization delegates and Arabic locale. Render the localized title in the RTL scaffold.
- **Acceptance criteria:** `flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/dev.json` launches; `flutter analyze` 0 issues.
- **Tests:** `app_smoke_test.dart` pumps `App` with a fake env and finds the title; asserts `Directionality` is RTL.
- **DoD:** no secrets in example files; `env/*.json` (non-example) ignored by git.

### M0-06 — Connect the hosted Supabase project
- **Depends on:** M0-03, M0-05 · **Requirements:** PD-13, ADR-29, DOC-35 · **UI reference:** —
- **Files:** `supabase/seed.sql`, `supabase/README.md`, ignored `env/dev.json`
- **Steps:**
  1. Confirm the linked hosted project is healthy. Configure `dev` with its HTTPS URL, publishable key, and Functions base URL in the ignored environment file.
  2. Verify the Auth health endpoint with the publishable key and launch the `dev` flavor on an emulator.
  3. Keep an empty synthetic seed file for the isolated hosted test target. Document migration replay and hosted settings to verify before implementing the backend tasks that use them.
- **Acceptance criteria:** hosted Auth returns HTTP 200 and the `dev` flavor launches with the hosted configuration.
- **Tests:** record the HTTP status and emulator result in `progress.md`.
- **DoD:** commit placeholders and documentation only. Record clean migration replay, Auth provider settings, and backend test results under their owning tasks.

### M0-07 — Baseline database migration (schemas, roles, extensions, Arabic normalization)
- **Depends on:** M0-06 · **Requirements:** ADR-17, ADR-24, Design §11.4 · **UI reference:** —
- **Files:** `supabase/migrations/<ts>_m0_07_baseline.sql`, `supabase/tests/database/core/m0_07_baseline.test.sql`
- **Steps:**
  1. Extensions: `pgcrypto`, `btree_gist`, `pg_trgm`, `unaccent`, `pg_cron`, `pgtap` (tests).
  2. Schemas `command`, `private`, and non-exposed `authz`; revoke PUBLIC, anon and authenticated access, then grant schema usage and individual helper EXECUTE only to roles whose RLS policies actually invoke them, as those policies are introduced. Keep `authz` out of exposed Data API schemas; test schema-qualified policy calls under each affected role and denial of direct RPC exposure. Revoke PUBLIC EXECUTE on definers and configure defaults for actual creating roles; no privileged definer in exposed `public`.
  3. Role `edge_command` (created `NOLOGIN`; M1-04 local-only setup enables test login, hosted credentials are provisioned through deployment secrets): `grant usage on schema command`; nothing on `private` tables directly (functions are definers).
  4. `alter default privileges in schema public revoke all on tables from anon, authenticated;` (grants are explicit per table).
  5. `public.ar_normalize(text) returns text immutable` per ADR-24.
  6. Helper `public.raise_command_error(code text, message_key text)` raising SQLSTATE `P0001` with `code` in `DETAIL` (for failures that roll back; Edge maps them to ADR-33 errors). Commands with a committed domain outcome, such as a late deposit, return their stored envelope normally.
- **Acceptance criteria:** the migration applies to a clean hosted test target, and `anon` lacks `USAGE` on `command` and `private`.
- **Tests (pgTAP):** `ar_normalize('إِسْرَاء')='اسراء'`, `('مكياج  العروسة')` collapses spaces, `ى→ي`, `ة→ه`, Arabic-Indic digits → Latin; privilege checks with `has_schema_privilege`.
- **DoD:** a fresh hosted test target can replay the committed migration.

### M0-08 — Edge Functions shared library skeleton
- **Depends on:** M0-06 · **Requirements:** ADR-17, ADR-31, ADR-33 · **UI reference:** —
- **Files:** `supabase/functions/deno.json`, `supabase/functions/_shared/{envelope.ts,errors.ts,log.ts,request_id.ts,cors.ts}`, `supabase/functions/health/index.ts`, `supabase/functions/_shared/tests/*.test.ts`
- **Steps:**
  1. `envelope.ts`: types for request/response per Design §13; `ok()` / `fail()` builders.
  2. `errors.ts`: ADR-33 code union + HTTP status mapping (`VALIDATION_ERROR` 400, `UNAUTHENTICATED` 401, `FORBIDDEN_SCOPE`/`MFA_REQUIRED`/`NOT_TRUSTED` 403, `NOT_FOUND` 404, `VERSION_CONFLICT`/`ILLEGAL_TRANSITION`/`SLOT_UNAVAILABLE`/`CASTING_FULL` 409, `RATE_LIMITED` 429, others 422; `CONFLICT_RETRY` retryable).
  3. `log.ts`: JSON logger that masks phone-like strings (`+20…` → `+20*********12`), drops keys named `phone|address|dob|selfie|token`.
  4. `health` function returns `{ok:true, version}`.
- **Acceptance criteria:** `health` responds HTTP 200 after deployment to the isolated hosted test target.
- **Tests:** Deno unit tests for envelope builders, error mapping, PII masking.
- **DoD:** `deno fmt --check` and `deno lint` pass.

### M0-09 — Contracts package
- **Depends on:** M0-08 · **Requirements:** Design §13 wire contract, ADR-33 · **UI reference:** —
- **Files:** `contracts/README.md`, `contracts/schemas/envelope.request.json`, `contracts/schemas/envelope.response.json`, `contracts/schemas/error.json`, `contracts/schemas/enums.json` (all canonical + proposed enums from the data dictionary), `tool/codegen/contracts_check.ts`
- **Steps:**
  1. JSON Schema 2020-12. `enums.json` lists every enum exactly as `data-dictionary.md` §1.
  2. `contracts_check.ts` validates every `contracts/fixtures/**.json` against its schema and that every command schema references `envelope`.
  3. README: naming (`<command>.request.json`), versioning (`v1` suffix only when breaking), how Edge imports schemas, how Dart tests load fixtures.
- **Acceptance criteria:** check script passes; enums file diff-matches the data dictionary (script compares the markdown tables to JSON).
- **Tests:** script run in CI.
- **DoD:** no command schemas yet (added by command tasks).

### M0-10 — Admin SPA skeleton
- **Depends on:** M0-01 · **Requirements:** ADR-18, PRD §14 · **UI reference:** admin shell AD-05 (visual only)
- **Files:** `admin/` (Vite React TS), `admin/src/app/{main.tsx,router.tsx,Layout.tsx}`, `admin/src/design/tokens.css`, `admin/tailwind.config` (or v4 CSS theme), `admin/.env.example`, `admin/vitest.config.ts`, `admin/playwright.config.ts`, `admin/src/app/Layout.test.tsx`
- **Steps:**
  1. Scaffold with Vite React TS; add Tailwind, React Router, TanStack Query, `@supabase/supabase-js`, Vitest, Testing Library, Playwright, ESLint, Prettier.
  2. `<html dir="rtl" lang="ar">`; tokens from `design-system.md` as CSS variables; fonts self-hosted.
  3. Layout: plum sidebar placeholder with P0 section names only (Overview, Accounts, Safety, CMS, Founder Invites, Pro Grants, Plans, System & Audit), all routes render "قريبًا" placeholders.
  4. Env: `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`, `VITE_FUNCTIONS_URL`, `VITE_ENV_NAME`.
- **Acceptance criteria:** `npm run build`, `npm run lint`, `npm run typecheck`, `npm test` pass.
- **Tests:** Layout renders RTL and the 8 P0 nav items; no P1 section names present.
- **DoD:** no secret env vars defined; build output scanned in M0-12.

### M0-11 — Flutter design tokens, theme, fonts and localization setup
- **Depends on:** M0-05, M0-09 · **Requirements:** NFR-08, ADR-32, design-system.md §1–4 · **UI reference:** design-system-extraction §1–4, §7
- **Files:** `assets/fonts/**` (+ `LICENSES/`), `pubspec.yaml` (fonts, `generate: true`), `l10n.yaml`, `lib/l10n/app_ar.arb`, `lib/design_system/tokens/{colors.dart,typography.dart,spacing.dart,radii.dart,elevation.dart,motion.dart}`, `lib/design_system/theme/{app_theme.dart,beauty_tokens.dart}`, `test/design_system/tokens_golden_test.dart`, `test/design_system/contrast_test.dart`
- **Steps:**
  1. Bundle IBM Plex Sans Arabic, Amiri, Cormorant Garamond with their OFL license texts.
  2. Implement every token in `design-system.md` as constants + `ThemeExtension` (`BeautyTokens`, `BeautyRadii`, `BeautyMotion`, `BeautySpacing`); `AppTheme.light()` builds `ThemeData` with `ColorScheme`, `TextTheme` (§2 scale), input/button themes with 48dp minimum.
  3. Extend the Arabic ARB created in M0-05 with the canonical enum label keys (`bookingStatus_REQUESTED`, …) for every enum in the data dictionary.
  4. `BeautyMotion.of(context)` returns zero durations when `MediaQuery.disableAnimations`.
- **Acceptance criteria:** theme compiles; every enum value has an ARB label key (test enumerates `contracts/schemas/enums.json`).
- **Tests:** golden "token sheet" (colors, type scale) in RTL; contrast test asserting ≥ 4.5:1 for every text/background pair listed as text in `design-system.md` and ≥ 3:1 for `outline` vs surfaces; ARB completeness test.
- **DoD:** no raw style values outside `lib/design_system/`.

### M0-12 — CI pipeline scripts and reference workflow
- **Depends on:** M0-05, M0-07, M0-08, M0-09, M0-10, M0-11 · **Requirements:** PD-14, FR-A25, FR-SC01 (AT-63 static part), Design §11.3 · **UI reference:** —
- **Files:** `tool/ci/{verify,backend,e2e,build}.sh` + `.ps1`, `tool/ci/secret_scan.ts`, `tool/ci/commerce_guard.ts`, `tool/ci/check_raw_styles.ts`, `.github/workflows/ci.yml` (reference wrapper, OD-18)
- **Steps:**
  1. `verify`: dart format check, flutter analyze, flutter test, deno fmt/lint/test (`supabase/functions`, `tool`), contracts check, admin lint/typecheck/test, `check_raw_styles`, `secret_scan`, `commerce_guard`.
  2. `backend`: replay migrations against a clean, isolated hosted test target. Run pgTAP through a PostgreSQL client and run Edge integration and concurrency suites with Deno. Use synthetic fixtures only.
  3. `secret_scan.ts`: fails on `service_role`, `sb_secret_`, `-----BEGIN PRIVATE KEY`, `EDGE_COMMAND_DB_URL=`, JWT-looking secrets in `lib/`, `admin/src/`, `android/`, `env/`, and in `build/app/outputs/**` + `admin/dist/**` when present.
  4. `commerce_guard.ts`: fails if routes, ARB keys, file names or SQL migrations contain `shop`, `cart`, `checkout`, `seller`, `product`, `order` (as Commerce entities; allowlist words like "products used" in docs only) — AT-63 static evidence.
  5. GitHub Actions workflow calls the scripts (jobs: verify, backend; e2e nightly; build on main).
- **Acceptance criteria:** scripts pass locally on the current tree; deliberately adding `service_role` to a Dart file makes `verify` fail (revert after).
- **Tests:** document the negative checks in `progress.md`.
- **DoD:** CI is green on `main`.

### M0-13 — AT coverage reporter
- **Depends on:** M0-12 · **Requirements:** ADR-28, PRD §18 · **UI reference:** —
- **Files:** `tool/ci/at_coverage.ts`, `tool/ci/at-required-cases.json` (AT, layer, stable case ID, required environment and provider mode), `docs/implementation/at-coverage.md` (generated), parser and enforcement tests
- **Steps:** scan test sources (`supabase/tests`, `supabase/functions/**/tests`, `test/`, `integration_test/`, `admin/src`, `admin/e2e`) for `AT-\d\d`; read the AT list and P0/P1 scope from `traceability-matrix.md`; write a table AT → test files → layers; flag P0 ATs with no tests. Source mode inventories tags only. Mode `--enforce <milestone>` joins the required-case manifest by AT ID, layer and stable case ID to machine-readable test-runner artifacts for the target milestone; release CI requires staging artifacts with run date, build ID, environment and provider mode. Fail closed for missing artifacts or required cases, failures, skips, wrong environment/build, or mock-only results when the case requires the approved real provider. Surface per-case results and artifact links; a tagged source file alone never passes execution enforcement.
- **Acceptance criteria:** report generated with all 63 ATs listed (currently uncovered); release enforcement rejects missing, failed, skipped and mock-only required real-provider cases, and accepts matching successful required cases with staging evidence.
- **Tests:** unit tests for parser and manifest/artifact joins, including missing case/artifact, failed, skipped, wrong environment/build, mock-only and valid real-provider results.
- **DoD:** `backend` stage runs the source inventory (non-enforcing until M3); release CI runs execution enforcement against required staging artifacts before G4/G5 and fails closed on incomplete evidence.
