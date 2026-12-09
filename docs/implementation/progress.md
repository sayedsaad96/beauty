# Implementation Progress

Single source of task status. Update in the same commit as the task. Status values: `TODO`, `READY`, `IN_PROGRESS`, `BLOCKED`, `DONE`, `GATED` (see `README.md`). Re-evaluate dependent tasks after each status change. Mark one `READY` when its prerequisites meet the readiness rule in `README.md`, recording any verified local interface used from a `GATED` dependency.

External evidence due: M1-06 approved SMS delivery before G3 (OD-03); M6-09/M7-11 approved verification integration before G4 (OD-02); M4-11 controlled staging-domain verification at G4 and final production domain at G5 (OD-05). M10-10 tracks Play upload/admin hosting (OD-06, OD-19); P1 billing/commission require OD-13/OD-14.

| # | Task | Title | Status | Date | Notes |
|---|---|---|---|---|---|
| 1 | M0-01 | Initialize git repository and conventions | DONE | 2026-12-03 | Initialized `main`. `git check-ignore` verified local environment and Android secrets are ignored and both example paths are trackable. |
| 2 | M0-02 | Pin the toolchain and verify the Dart SDK constraint | DONE | 2026-12-03 | Recorded verified versions in `tool/versions.json`. Flutter 3.50.1 bundles Dart 3.14.0, which satisfies `^3.13.1`. `flutter pub get` and `flutter analyze --no-pub` passed. `flutter test --no-pub` passed (1 test) after correcting the scaffold smoke test to check its greeting without initializing Supabase. |
| 3 | M0-03 | Local developer toolchain check script | DONE | 2026-12-04 | Updated the checks for the hosted Supabase workflow. PowerShell and Git Bash both returned 0 with the pinned tools, including Supabase CLI 2.116.0 and Deno 2.9.8. |
| 4 | M0-04 | Remove unused platform folders | DONE | 2026-12-04 | Removed the Web, Linux, macOS, and Windows Flutter hosts. Android and iOS are the only Flutter host directories. `flutter analyze --no-pub` reported zero issues. `flutter build apk --debug --no-pub` produced `build/app/outputs/flutter-apk/app-debug.apk` (165,902,487 bytes). Updated AGP to 9.1.1 and Kotlin to 2.4.10 to meet Flutter 3.50.1 minimums. Gradle used a temporary local repository for engine artifacts matched against official checksums after remote downloads stalled. Installed the APK on the connected Android emulator and captured the rendered `Hello, Beauty!` screen. |
| 5 | M0-05 | Flutter app skeleton, flavors and lint baseline | DONE | 2026-12-04 | Resolved dependencies and generated Arabic localizations. `flutter analyze --no-pub` reported zero issues. One widget test passed and verified the Arabic title, RTL and injected environment. The environment probe verified all three flavors and rejected missing values and a mismatched flavor. Gradle listed all three debug variants. `flutter run --flavor dev` built and installed `com.example.beauty.dev` on the connected emulator. Verified the Arabic screen using a synthetic local environment without contacting a live backend. |
| 6 | M0-06 | Connect the hosted Supabase project | DONE | 2026-12-04 | Verified the linked Beauty project is healthy and recorded no application tables or migrations. The hosted Auth health endpoint returned HTTP 200 with the publishable key. The `dev` flavor built, initialized Supabase, and stayed foregrounded on the connected emulator. The actual `env/dev.json` is Git-ignored. |
| 7 | M0-07 | Baseline database migration | DONE | 2026-12-05 | Embedded PostgreSQL 19 passed 25 baseline assertions and detected the missing baseline in the negative control. The seven checked-in migrations were applied in order to the empty hosted Beauty database on PostgreSQL 17.12 and recorded with their Git versions. All 26 hosted baseline assertions passed, including `pg_cron`. |
| 8 | M0-08 | Edge Functions shared library skeleton | DONE | 2026-12-05 | Deno 2.9.8 formatting, lint, and type checks passed. Ten tests passed for envelopes, error mapping, request IDs, CORS, and log redaction. The Deno loopback server returned HTTP 200 for `GET /health` with `ok: true` and version `1.0.0`, and HTTP 405 for POST. The `health` Edge Function is deployed on Beauty. Hosted GET returned HTTP 200 with `ok: true` and version `1.0.0`. POST returned HTTP 405. |
| 9 | M0-09 | Contracts package | DONE | 2026-12-04 | The locked Deno checker compiled the four draft 2020-12 schemas and matched 55 dictionary enums and 22 Edge error codes. Isolated fixtures accepted one request and both response variants, and rejected nine invalid payload, response, reference, enum, and filename cases. Deno formatting, lint, and type checks passed. |
| 10 | M0-10 | Admin SPA skeleton | DONE | 2026-12-04 | The Arabic RTL shell includes eight P0 placeholder routes. Type checking, production build, ESLint, Vitest, and Playwright passed. Chrome verified all eight routes, both self-hosted Arabic fonts, and all navigation links visible at 390 px. |
| 11 | M0-11 | Flutter design tokens, theme, fonts, localization | DONE | 2026-12-04 | `flutter analyze --no-pub` reported zero issues and `flutter test --no-pub` passed 66 tests. Bundled IBM Plex Sans Arabic 400–700, Amiri 400/700 and Cormorant Garamond 600 with their OFL texts and SHA-256 values under `assets/fonts/`; tests load them through the asset bundle. `AppTheme.light()` maps every §1–4 token to `ColorScheme`, `TextTheme`, button and input themes (48dp minimum) and the `BeautyTokens`, `BeautyRadii`, `BeautyMotion`, `BeautySpacing` extensions; `BeautyMotion.of(context)` returns zero durations when animations are disabled. 250 ARB labels named `<camelCaseEnum>_<VALUE>` cover all 55 dictionary enums and are checked against `contracts/schemas/enums.json`. Contrast: every text pair is at least 4.5:1 and `outline` is at least 3:1 on `surface`, `surfaceCard` and `surfaceAccent`. The RTL token-sheet golden was generated on Windows. Notes: `outline` on `surfaceMuted` measures 2.95:1, so keep input borders and outline buttons off `surfaceMuted`. `AppTheme.light()` is not yet attached to `MaterialApp` in `lib/app/app.dart`, which is outside this task's files; attach it in M1-09. Goldens depend on the host renderer; regenerate them on the CI image in M0-12. |
| 12 | M0-12 | CI pipeline scripts and reference workflow | GATED | 2026-12-05 | Windows verification passed 66 Flutter tests, 10 Edge unit tests, contract validation, Admin checks, and the CI guards. The full verify command rejected a temporary Dart `service_role` marker. Git Bash built staging sample APK and AAB and Admin; the scanner inspected all artifacts, including compressed Android entries. Playwright passed in Chrome. Embedded PostgreSQL verified the clean target checks, and a synthetic protected project was rejected before connection. The seven suites and deployed health check passed in a manual run on hosted Beauty. The automated backend replay on a disposable target and GitHub CI on `main` remain pending. |
| 13 | M0-13 | AT coverage reporter | GATED | 2026-12-04 | Generated a source inventory with all 63 ATs and flagged the 58 P0-bearing ATs without tagged tests. Added 74 staging cases for G4/G5 and a GitHub workflow that checks the staging run and candidate SHA before enforcing results. Nine Deno tests passed. Full-manifest synthetic evidence passed both gates, while missing, skipped, failed, wrong-build, wrong-environment and mock-only real-provider evidence was rejected in fixtures. Actual release enforcement awaits dated staging runner artifacts for the candidate build. |
| 14 | M1-01 | Reference data, legal documents, app config, flags | DONE | 2026-12-05 | Six RLS source tables and five invoker views use dedicated read-only public projections. Seeds cover 27 governorates, 24 pilot cities, 62 pilot districts, five categories, 20 config defaults and seven flags per environment. The interim eligibility rule leaves OD-01 unresolved. Embedded PostgreSQL passed 78 pgTAP assertions, including allow and deny access for both client roles and projection changes on publication, update and withdrawal. Separate checks rejected legal draft seeding against production, including a mislabeled staging invocation. Local CI verification passed. All 78 hosted assertions passed on Beauty. Applied geography and config seeds under `dev` and confirmed their counts. The hosted Data API exposed 27 governorates and five categories and returned no legal documents. Publishing approved legal text remains subject to OD-07. |
| 15 | M1-02 | Profiles and identity tables | GATED | 2026-12-05 | Added the seven identity tables, self-only RLS, Auth signup and phone synchronization triggers, and invoker capability view. The migration backfills existing Auth users and clears the profile phone on soft deletion. Embedded PostgreSQL passed 45 pgTAP assertions, including two-user isolation, profile column grants, account restriction timing, and private push devices. A separate fixture verified backfill and bootstrap under the limited Auth role. Local CI verification passed. All 45 hosted assertions passed. Two temporary password identities signed in to Supabase Auth and could read only their own profiles through the hosted Data API. Removed both fixtures and verified their profiles and sessions were deleted. Phone OTP signup still requires the M1-06 delivery evidence. |
| 16 | M1-03 | Command framework in SQL | DONE | 2026-12-05 | The command framework installs after M0-07. The diagnostic command also uses the active M1-02 profile. Embedded PostgreSQL passed 33 pgTAP assertions. A two-connection PostgreSQL 17.12 run verified retry after commit and rollback, concurrent fingerprint conflicts, actor isolation, atomic rate limiting, and rejection of stale transaction context. Flutter analysis, 66 Flutter tests, 10 Edge tests, 13 CI tool tests, and contract validation passed locally. All 33 hosted assertions passed on PostgreSQL 17.12. The pgTAP fixture grants its own ability to switch to `edge_command` for the transaction and rolls back that grant. |
| 17 | M1-04 | Edge command gateway | DONE | 2026-12-05 | Added the authenticated `system.ping` gateway, shared schemas and transaction-local principal bridge. The 26 Deno tests passed. PostgreSQL 17.12 verified HTTP timeout replay, one audit and outbox entry per actor, principal isolation, and connection reuse after commit and rollback. The bundled HTTP entry point accepted a signed synthetic JWT through an Auth fixture and rejected missing and invalid tokens. The credential guard rejected raw Edge database URLs in source and bundled client output. Deployed `system-command` to Beauty with the restricted `edge_command` login and explicit Supabase pooler CA validation. Hosted requests without a bearer returned HTTP 401. Authenticated `system.ping` returned HTTP 200, and replay returned the original request and audit IDs with one audit entry and one outbox event. |
| 18 | M1-05 | Admin staff tables and admin authorization helpers | DONE | 2026-12-05 | Added the two V1 staff roles, live permission grants, aal2-gated audit reads, the self-only `v_admin_me` view, and an internal admin command check with optional recent MFA. Embedded PostgreSQL passed 46 admin pgTAP assertions and 181 earlier assertions, excluding the hosted `pg_cron` assertion. PostgreSQL 17.12 verified that grant revocation and staff suspension serialize with authorized commands. The local seed verified two password identities, refused staging, and preserved a revoked grant on rerun. The full local CI verifier passed. All 46 hosted assertions passed. A temporary Trust & Safety account saw no staff permissions at AAL1 and the expected scoped permissions at AAL2 after TOTP enrollment and verification. Suspending the staff membership removed access for the same AAL2 session. Removed the temporary accounts, memberships and factors. |
| 19 | M1-06 | Phone OTP via Send-SMS hook | GATED | 2026-12-05 | Added Standard Webhooks verification, Egyptian destination validation, Arabic OTP configuration, shared phone and signed-IP quotas, and duplicate-event protection. Passed 14 hook unit tests, 15 OTP pgTAP assertions, and the full local CI verifier. PostgreSQL 17.12 verified the shared quota across two Edge connections and ran the existing `system.ping` integration test. The bundled hook accepted a signed local fixture and suppressed OTP logging with a hosted marker. All 15 hosted OTP quota assertions passed on Beauty. Hook activation and SMS delivery evidence on a controlled staging line still require OD-03 approval. |
| 20 | M1-07 | `account-command` | DONE | 2026-12-05 | Added five authenticated account commands with ten command schemas and ten fixtures. Passed 25 account pgTAP assertions, AES-GCM encryption tests, and the native PostgreSQL 17.12 HTTP flow. The native check verified ciphertext-only storage, device ownership, deletion replay with one outbox event, and rejection of stale consent after a concurrent publication. All 25 account assertions passed on hosted Beauty. Deployed `account-command` to Beauty. All five commands passed over hosted HTTP with two temporary Auth accounts, using an adult declaration for consent. Verified encrypted token storage, device owner enforcement, idempotent registration and deletion, one deletion outbox event, and rejection of later account mutations. Removed the temporary accounts and their data, including outbox events, and retained the six append-only audit entries from both functions. |
| 21 | M1-08 | Flutter core | DONE | 2026-12-05 | Wired Supabase Auth and the hosted command functions through Riverpod. Commands keep their idempotency key in encrypted storage when the outcome is uncertain, reject changed inputs for the same intent, and retry canonical conflicts up to three times. Added Cairo and branch timezone conversion, Arabic date and EGP formatting, and Egyptian mobile normalization. Local CI verification passed with zero Flutter analysis issues and 87 passing Flutter tests, including the response fixtures and both 2026 Cairo DST transitions. The connected Android development build stopped with Windows resource exhaustion during compilation. 2026-12-07 review fixes: `CommandClient.send` now requires an `intentId`, so a retried user action always reuses its pending key; pending keys carry a creation time and `purgeStale` removes abandoned ones after 7 days. The Supabase session moved from SharedPreferences to `SecureSessionStorage`, migrating an existing session on start. Android disables backup and device transfer and uses the Arabic app label. Local CI passed with 120 Flutter tests; the `devDebug` merged manifest keeps the backup settings. |
| 22 | M1-09 | Flutter design-system components | DONE | 2026-12-06 | Added the shared controls, cards, navigation, dialogs, status pills and async states. Flutter uses `AppTheme.light()`. The Arabic catalog is registered in `main_dev.dart` and route tests cover all three flavors. Local CI passed with 114 Flutter tests, including 27 component tests and 20 Windows-rendered goldens at 100% and 200% text scale. Both scales passed label and 48dp touch-target checks on a 360dp RTL layout. Built the x86_64 development APK, installed it, and opened the Arabic catalog from the app on the connected Android emulator. 2026-12-07 review fixes: icons now use Lucide (`lucide_icons_flutter`) with the prototype's mapping, and the `Wordmark` renders the temporary Latin name in Cormorant Garamond at sm/md/lg with an optional foil gradient. The 20 goldens were regenerated and checked visually. Not yet rerun on the emulator. |
| 23 | M1-10 | Flutter authentication & onboarding entry | DONE | 2026-12-09 | Implemented Splash (arch motif, foil wordmark, reduced-motion aware), Welcome (guest-browse default, no demo role cards), Phone entry (+20 normalization for Western and Arabic-Indic digits, `returnTo` context banner), 6-digit OTP verification with 60s resend countdown and explicit UI handling for invalid number, send failed, wrong code, expired, `RATE_LIMITED` lockout, and offline errors, minimal Client profile onboarding (`account.updateProfile` + `account.acceptConsents` with stable intent IDs and outdated-version reload), and the versioned `LegalDocumentSheet` reading `v_public_legal_documents`. Existing users skip onboarding and return to sanitized `returnTo` routes. `dart format` clean, `flutter analyze` zero issues, 136 Flutter tests passed (including 12 auth/onboarding/legal widget & unit tests tagged AT-01/AT-42 and 4 RTL goldens with 48dp touch-target and semantics checks). Added hosted integration test `integration_test/auth/otp_sign_in_test.dart` (skipped unless runtime `--dart-define` test OTP values are supplied; hosted emulator run awaits configured Supabase test phone numbers and live target). |
| 24 | M1-11 | Router, shells, role switcher | DONE | 2026-12-09 | Implemented `go_router` route table (`lib/app/router/routes.dart`), UX-only capability guards (`guards.dart`), four 5-tab role-aware `StatefulShellRoute` shells (Guest/Client, Makeup Artist, Beauty Center, Model) with `ShellBackHandler` (`PopScope`: pop nested stack → first tab → system exit), server-driven capability provider reading `v_my_capabilities` with locally-persisted-only `ActiveExperienceController`, membership-based `RoleSwitcherSheet` (lists only returned capabilities + add-professional-role entries), and `AccountHubScreen` (AU-10 without prototype rows). Attached `MaterialApp.router` in `lib/app/app.dart` while keeping `/design-system` dev-only. `dart format` clean, `flutter analyze` zero issues, 147 Flutter tests passed (including 10 router/guard/switcher/back tests tagged AT-22 and AT-41 and the Account Hub RTL golden with 48dp touch-target and semantics checks). |
| 25 | M1-12 | Feature flags and config consumption | READY | | M1-01, M1-04 and M1-08 are `DONE`. Hosted reference data and the command gateway are verified. M1-08 provides the Flutter Supabase client provider. |
| 26 | M1-13 | Admin authentication (TOTP, aal2) | DONE | 2026-12-09 | Implemented Admin login (`LoginPage`, no prefill, no role picker, lockout/error states), TOTP enrollment (QR + secret) and challenge (`MfaPage` with documented owner-assisted reset for lost devices), `AuthGuard` enforcing `aal2` + active `v_admin_me` before mounting protected routes, generic `ForbiddenPage` (403 + request reference ID, no table names), `SessionExpiredPage` (AD-04), 30-min idle timeout with 2-min warning, and 5-min `requireRecentMfa` step-up modal. `npm run lint`, `npm run typecheck`, `npm run build` (zero `service_role` in bundle), 7 Vitest tests (tagged AT-57), and Playwright Chrome E2E (`shell.spec.ts` + `login-mfa.spec.ts`, 2 passed; live seeded TOTP case skips without runtime credentials) all passed. |
| 27 | M1-14 | `ops-command` gateway and staff management | READY | | M1-04, M1-05 and M1-13 are `DONE`. |
| 28 | M1-15 | Safety core tables | READY | | M1-03 is `DONE`. M1-02 provides the identity tables, self-only RLS and Auth profile bootstrap verified on hosted Beauty. |
| 29 | M2-01 | Brand core tables and helpers | READY | | M1-03 is `DONE`. M1-02 provides the identity tables and profile bootstrap verified on hosted Beauty. |
| 30 | M2-02 | Branches, catalog, policies, branch services | TODO | | |
| 31 | M2-03 | Resources and reservation table | TODO | | |
| 32 | M2-04 | Media, portfolio tables, buckets | TODO | | |
| 33 | M2-09 | Entitlement core | TODO | | Pro bundle DRAFT until OD-11 |
| 34 | M2-05 | `brand-command`: create/update/publish/pause | TODO | | |
| 35 | M2-06 | `brand-command`: catalog/resources/policies | TODO | | |
| 36 | M2-07 | `brand-command`: team | TODO | | |
| 37 | M2-08 | Media pipeline & portfolio commands | TODO | | |
| 38 | M2-10 | Share links & attribution tokens | TODO | | domain OD-05 |
| 39 | M2-11 | Arabic search & discovery filters | TODO | | |
| 40 | M2-12 | Flutter: brand onboarding wizard | TODO | | |
| 41 | M2-13 | Flutter: brand settings & share link | TODO | | |
| 42 | M2-14 | Flutter: branches | TODO | | |
| 43 | M2-15 | Flutter: services catalog | TODO | | |
| 44 | M2-16 | Flutter: resources & time blocks | TODO | | |
| 45 | M2-17 | Flutter: team & permissions | TODO | | |
| 46 | M2-18 | Flutter: brand portfolio management | TODO | | |
| 47 | M2-19 | Flutter: plan & grant status | TODO | | |
| 48 | M2-20 | CMS tables & public home content | TODO | | |
| 49 | M3-01 | Booking tables | TODO | | |
| 50 | M3-02 | CRM tables | TODO | | |
| 51 | M3-03 | Availability preview | TODO | | |
| 52 | M3-04 | Reservation core | TODO | | |
| 53 | M3-05 | `booking.request` | TODO | | |
| 54 | M3-06 | `booking.confirm` / `reject` / expiry | TODO | | |
| 55 | M3-07 | Deposit & refund events | TODO | | |
| 56 | M3-08 | Cancel & atomic reschedule | TODO | | client rule OD-17 default |
| 57 | M3-09 | Completion, ack, no-show, disputes | TODO | | |
| 58 | M3-10 | Booking race suite | TODO | | |
| 59 | M3-11 | Jobs dispatch & sweeps | TODO | | |
| 60 | M4-01 | Home | TODO | | |
| 61 | M4-02 | Explore & search | TODO | | |
| 62 | M4-03 | Look detail | TODO | | |
| 63 | M4-04 | Brand profile | TODO | | |
| 64 | M4-05 | Booking wizard + guest OTP gate | TODO | | |
| 65 | M4-06 | My bookings & booking detail | TODO | | |
| 66 | M4-07 | Saves backend | TODO | | |
| 67 | M4-08 | Saves screen | TODO | | |
| 68 | M4-09 | Rebook service | TODO | | |
| 69 | M4-10 | Service reviews | TODO | | |
| 70 | M4-11 | App Links & deep-link landing | TODO | | G4 staging-device evidence; G5 final domain OD-05 |
| 71 | M5-01 | Business shell & today dashboard | TODO | | |
| 72 | M5-02 | Unified calendar | TODO | | |
| 73 | M5-03 | Manual booking builder | TODO | | |
| 74 | M5-04 | Business bookings & actions | TODO | | |
| 75 | M5-05 | CRM | TODO | | |
| 76 | M5-06 | Reviews management | TODO | | |
| 77 | M5-07 | Business insights | TODO | | |
| 78 | M5-08 | Brand activity log | TODO | | |
| 79 | M6-01 | Model tables & eligibility | TODO | | 18–20 blocked by default (OD-01) |
| 80 | M6-02 | Model registration, profile, open call, portfolio | TODO | | |
| 81 | M6-03 | Brand professional trust gate | TODO | | |
| 82 | M6-04 | Model Directory | TODO | | |
| 83 | M6-05 | Castings, sessions, first-casting review | TODO | | |
| 84 | M6-07 | Agreements schema & isolation | TODO | | |
| 85 | M6-06 | Applications & invitations | TODO | | |
| 86 | M6-08 | Offers, counters, approvals | TODO | | |
| 87 | M6-09 | Verification adapter | TODO | | approved staging verification before G4 (OD-02) |
| 88 | M6-10 | Atomic agreement confirmation | TODO | | |
| 89 | M6-11 | Cancel/amend agreement & session | TODO | | |
| 90 | M6-12 | Phone-share consent & reveal | TODO | | |
| 91 | M6-13 | Payments, deliverables, fulfillment, disputes | TODO | | |
| 92 | M6-14 | Collaboration reviews (blind) | TODO | | |
| 93 | M6-15 | Rights & collaboration media publishing | TODO | | |
| 94 | M6-16 | Rebook collaboration | TODO | | |
| 95 | M7-01 | Business collaborations hub & trust gate | TODO | | |
| 96 | M7-02 | Model Directory & profile (business) | TODO | | |
| 97 | M7-03 | Create/edit casting & review states | TODO | | |
| 98 | M7-04 | Applications & offer composer | TODO | | |
| 99 | M7-05 | Session & agreement management (business) | TODO | | |
| 100 | M7-06 | Repeat collaboration invite | TODO | | |
| 101 | M7-07 | Model onboarding | TODO | | |
| 102 | M7-08 | Model opportunities & apply | TODO | | |
| 103 | M7-09 | Model applications & invitations | TODO | | |
| 104 | M7-10 | Model collaborations & agreement detail | TODO | | |
| 105 | M7-11 | Verification UX | TODO | | real-provider SDK and staging evidence for G4 (OD-02) |
| 106 | M7-12 | Model profile, portfolio, open call | TODO | | |
| 107 | M8-01 | Notifications backend | TODO | | |
| 108 | M8-02 | Flutter notifications | TODO | | |
| 109 | M8-03 | Preference center | TODO | | |
| 110 | M8-04 | Safety backend | TODO | | |
| 111 | M8-05 | Flutter safety | TODO | | |
| 112 | M8-06 | Home-visit safety | TODO | | |
| 113 | M8-07 | Retention events | TODO | | |
| 114 | M8-08 | Account management | IN_PROGRESS | 2026-12-09 | Implemented the Flutter Account management UI (`EditProfileScreen`, `PhoneChangeScreen` with `OtpType.phoneChange` verification on the new number, `AccountDeletionScreen` with consequences + confirmation calling `account.requestDeletion`, `DataExportScreen`, `HelpSupportScreen` with FAQs and external WhatsApp/Email links, and `LegalDocumentsHubScreen`), wired guarded `/account/*` routes into `go_router` and `AccountHubScreen`. `dart format` clean, `flutter analyze` zero issues, 158 Flutter tests passed (including 7 account management unit/widget tests tagged AT-42 and 4 RTL goldens with 48dp touch-target and semantics checks). Added hosted integration test `integration_test/account/phone_change_test.dart`. Remaining backend work: migration `m8_08_account_requests.sql` (`account_request_data_export`) + pgTAP replay (requires Postgres tooling) and hosted emulator OTP phone-change run. |
| 115 | M8-09 | Brand ownership recovery | TODO | | two staff needed in prod (OD-09) |
| 116 | M9-01 | Admin shell & templates | DONE | 2026-12-09 | Implemented permission-filtered P0 sidebar navigation (`admin/src/app/nav.ts`: 8 groups, 19 P0 routes, zero P1 items; `TRUST_SAFETY` never sees grants, invites, CMS, flags, legal, or staff items and direct routes render forbidden `PageState`), environment badge (`LOCAL`/`STAGING`/`PRODUCTION`), data scope indicator, live session countdown timer, and reusable admin components (`DataTable` with `aria-sort`, focus-trapped `Dialog`, blank-default `ReasonPicker` and `ConfirmWithReason`, `StepUpMfa`, `StatusPill` with Arabic + mono enum code, `PageState`). `npm run lint`, `npm run typecheck`, `npm run build`, 13 Vitest tests (3 files, tagged AT-57), and Playwright Chrome E2E all passed. |
| 117 | M9-02 | Owner overview | TODO | | |
| 118 | M9-03 | Accounts & Account 360 | TODO | | |
| 119 | M9-04 | Moderation & appeals | TODO | | playbooks OD-08 |
| 120 | M9-05 | First-casting & brand trust review | TODO | | |
| 121 | M9-06 | Disputes resolution | TODO | | |
| 122 | M9-07 | CMS basic & reference data | TODO | | |
| 123 | M9-08 | Founder invites | TODO | | |
| 124 | M9-09 | Promotional Pro grants | TODO | | bundle approval OD-11 |
| 125 | M9-10 | Plans & benefit bundles | TODO | | |
| 126 | M9-11 | Flags & config | TODO | | |
| 127 | M9-12 | Audit, health, safety dashboards | TODO | | |
| 128 | M9-13 | Recovery review, emergency, restricted export | TODO | | |
| 129 | M9-14 | Legal documents & eligibility policy | TODO | | texts OD-07, policy OD-01 |
| 130 | M9-15 | Staff management | TODO | | |
| 131 | M10-01 | RLS/Storage/privilege adversarial suite | TODO | | |
| 132 | M10-02 | Failure, retry, recovery drills | TODO | | |
| 133 | M10-03 | Time & DST sweep | TODO | | |
| 134 | M10-04 | Performance & load | TODO | | |
| 135 | M10-05 | Accessibility & RTL audit | TODO | | |
| 136 | M10-06 | Low-bandwidth & low-end QA | TODO | | |
| 137 | M10-07 | Privacy operations | TODO | | |
| 138 | M10-08 | Security review & dependency audit | TODO | | |
| 139 | M10-09 | Observability & alerts | TODO | | crash vendor OD-16 |
| 140 | M10-10 | Release pipeline | TODO | | GATED OD-06, OD-19 |
| 141 | M10-11 | Commerce exclusion verification | TODO | | |
| 142 | M10-12 | E2E suites & beta runbooks | TODO | | |
| 143 | M10-13 | Go/No-Go evidence pack | TODO | | |
| 144 | P1-01 | Editorial Collections rail | TODO | | P1 |
| 145 | P1-02 | Short video in portfolio | TODO | | P1 |
| 146 | P1-04 | Commission ledger | TODO | | P1, GATED OD-14 |
| 147 | P1-05 | Paid digital subscriptions | TODO | | P1, GATED OD-13 |
| 148 | P1-06 | Featured placement | TODO | | P1 |
| 149 | P1-07 | Promoted casting | TODO | | P1 |
| 150 | P1-08 | Loyalty offers | TODO | | P1 |
| 151 | P1-09 | Follow & weekly digest | TODO | | P1 |
| 152 | P1-11 | Referral program | TODO | | P1 |
| 153 | P1-12 | Advanced analytics | TODO | | P1 |
| 154 | P1-13 | Extra admin roles, bulk grants, SSO | TODO | | P1 |
| 155 | P1-03 | CMS scheduling & review | TODO | | P1 |
| 156 | P1-10 | Marketing campaigns | TODO | | P1 |
| 157 | P1-14 | CRM bulk import & linking | TODO | | P1 |
