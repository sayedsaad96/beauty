# System Architecture — V1 Implementation View

Derived from Design v1.6 §3, §11, §13 and ADR-16…ADR-34. This is the map every implementation task refers to for "where does this code go".

## 1. Runtime

```text
Android app (Flutter, ar-EG RTL)                 Admin SPA (React/TS, staff only, MFA)
  │ reads: supabase-dart → v_* views (RLS)         │ reads: supabase-js → admin views (RLS, aal2)
  │ writes: CommandClient → Edge Functions         │ writes: ops-command (aal2 + staff check)
  ▼                                                ▼
Supabase Edge Functions (Deno/TS)  ── verify JWT, validate /contracts schema, rate-limit, request_id
  │  EDGE_COMMAND_DB_URL (role edge_command, pooled)
  ▼
PostgreSQL  ── schema public (RLS tables + v_* views + publishable-only projection tables), command (SECURITY DEFINER commands),
              private (outbox, idempotency, webhook inbox, rate limits, birthdates, push devices)
  ├─ Storage buckets (public-portfolio, public-platform, private-media, model-media)
  ├─ pg_cron → jobs-dispatch (outbox fan-out, expiry cleanup, review windows, grant reminders)
  └─ Auth (Phone OTP via Send-SMS hook → auth-sms-hook Edge → SMS adapter; Admin email+TOTP)
External: FCM (push), SMS provider (OD-03), Liveness provider (OD-02), crash reporting (OD-16)
Link domain (OD-05): /.well-known/assetlinks.json + redirects only
```

## 2. Edge Functions (one folder each under `supabase/functions/`)

| Function | Commands (Design §13 + **[added v1.4.1]**) | Auth |
|---|---|---|
| `account-command` [added] | `account.updateProfile`, `account.acceptConsents`, `account.registerPushDevice`, `account.unregisterPushDevice`, `account.requestDeletion`, `model.register`, `model.updateProfile` | user |
| `brand-command` | `brand.create`, `brand.update`, `brand.publish`, `brand.pause`, `brand.requestProfessionalAccess`, `brand.inviteMember`, `brand.acceptInvite`, `brand.setMemberAccess`, `brand.revokeMember`, `branch.upsert`, `branch.setHours`, `branch.setCoverage`, `service.upsert`, `branchService.upsert`, `resource.upsert`, `resource.setCapacityRules`, `timeBlock.upsert`, `timeBlock.remove`, `policy.publishVersion`, `crm.upsertCustomer`, `crm.addNote`, `crm.eraseCustomer`, `review.reply`, `brand.requestOwnershipRecovery` | user + brand permission |
| `media-command` [added] | `media.requestUpload`, `media.finalize`, `portfolio.upsertItem`, `portfolio.setServiceLinks`, `portfolio.publish`, `portfolio.hide`, `model.portfolioUpsert`, `media.signedRead` | user |
| `booking-command` | `booking.preview` (anon allowed), `booking.request`, `booking.confirm`, `booking.reject`, `booking.reschedule`, `booking.cancel`, `booking.complete`, `booking.clientAckCompletion` [added], `booking.markNoShow`, `booking.reportDispute`, `booking.depositEvent`, `booking.refundEvent` | user (preview: anon) |
| `retention-command` | `portfolio.save`, `retention.rebookService`, `retention.rebookCollaboration`, `retention.updatePreferences` | user |
| `collab-command` | `model.setOpenCall`, `casting.publish`, `casting.submitForReview`, `casting.close`, `casting.cancel`, `casting.inviteModel`, `casting.apply`, `casting.respondToApplication`, `collaboration.offerOrCounter`, `collaboration.approveTerms`, `collaboration.confirmAgreement`, `collaboration.amendAgreement`, `collaboration.cancelAgreement`, `collaboration.amendSession`, `collaboration.cancelSession`, `collaboration.completeSession`, `collaboration.submitDeliverable`, `collaboration.acknowledgeDeliverable`, `collaboration.paymentEvent`, `collaboration.openDispute`, `collab.grantPhoneShare` [added], `collab.revokePhoneShare` [added], `collab.revealContact` [added], `directory.search` [added] | user + trust/permission |
| `rights-command` | `rights.changeOrReport` | user |
| `review-command` | `review.submitService`, `review.submitCollaboration`, `review.report` [added] | user |
| `safety-command` [added] | `safety.report`, `safety.block`, `safety.unblock`, `safety.appeal` | user |
| `verification-command` | `verification.start` | user (model) |
| `verification-webhook` | `verification.complete` | provider signature |
| `founder-command` | `founder.claimInvite` | user |
| `link-command` [added] | `attribution.touch`, `share.resolve`, `share.createLink` | touch/resolve allow anon for public data; issuance requires the owner or delegated permission for the target |
| `ops-command` | all `admin.*` in Design §13 + [added] `admin.decideCase`, `admin.resolveDispute`, `admin.reviewBrandTrust`, `admin.setFlag`, `admin.setConfig`, `admin.manageStaff`, `admin.approveRecovery`, `admin.publishLegalDoc`, `admin.approveBenefitBundle`, `admin.revealSensitive`, `admin.exportRestricted`, `admin.emergencyWithdraw`, `admin.manageAreas`, `admin.manageCategories` | aal2 staff |
| `auth-sms-hook` [added] | Supabase Send-SMS hook | hook secret |
| `jobs-dispatch` [added] | outbox fan-out, notifications, push, reminders, expiry cleanup | cron secret |

`_shared/`: `auth.ts` (JWT verify, aal), `db.ts` (pooled `edge_command` client, verified context transaction-local on the command connection per ADR-17), `envelope.ts` (request/response/error mapping), `validate.ts` (JSON Schema from `/contracts`), `ratelimit.ts`, `idempotency.ts` (fingerprint), `log.ts` (structured, PII mask), `adapters/{sms,push,verification}/`.

## 3. SQL conventions

- Command function per command: `command.<aggregate>_<verb>(p_request jsonb) returns jsonb`, with principal derived from ADR-17 transaction-local context, e.g. `command.booking_confirm`. Shared cores: `command._reserve_resources(...)`, `command._release_reservations(...)`, `command._idempotency_begin/_end(...)`, `command._audit(...)`, `command._outbox(...)`, `command._require_permission(...)`.
- Read-only computations used by Edge: `command.booking_preview(...)` (no writes).
- Migrations created with `supabase migration new <milestone>_<task>_<slug>`; one task = one or more migrations; never edit an applied migration — add a new one.
- Every migration that creates a table also enables RLS in the same file, revokes default grants, and adds the policies from `security-model.md` §4.

## 4. Flutter app modules

```text
lib/
  main_dev.dart, main_staging.dart, main_prod.dart   flavor entrypoints
  app/            bootstrap.dart, app.dart, router/ (routes.dart, guards.dart, shells/), theme/
  core/           env/, supabase/, command/ (CommandClient, envelope, errors), time/ (cairo tz),
                  l10n/, analytics/, media/ (compress, upload), links/ (app links), result.dart
  design_system/  tokens/ (colors, typography, spacing, radii, shadows, motion), components/, patterns/
  l10n/           app_ar.arb
  features/
    auth/ onboarding/ account/ role_switch/ notifications/ safety/ legal/
    discovery/ search/ brand_profile/ portfolio_view/ booking/ client_bookings/ saves/ reviews/
    business_shell/ business_dashboard/ calendar/ manual_booking/ booking_admin/ crm/
    catalog/ branches/ resources/ team/ portfolio_manage/ brand_settings/ plans/ share_links/
    collab_business/ (castings, directory, applications, sessions, agreements)
    model/ (profile, open_call, castings, applications, collaborations, portfolio)
    verification/
```

Each feature: `data/` (repositories: views + commands), `domain/` (models, enums, pure logic), `presentation/` (screens, widgets, controllers). Features never import another feature's `data/`.

## 5. Admin SPA modules

```text
admin/src/
  app/ (router, auth guard, layout shell RTL)   lib/ (supabase, ops client, contracts types, formatters)
  design/ (tokens from design-system.md, components)
  features/ auth/ overview/ accounts/ brands/ models/ bookings-collabs/ moderation/ casting-review/
            cms/ invites/ grants/ plans/ flags-config/ audit/ health/ staff/ recovery/ legal-docs/ reference-data/
```

## 6. Environments

| Env | Supabase | Android flavor | Admin | Data |
|---|---|---|---|---|
| dev | linked hosted Supabase project | `dev` over HTTPS | `vite dev` | synthetic only |
| test | isolated hosted Supabase project or branch | `dev` with test configuration | local or preview build | clean migration replay and synthetic fixtures |
| staging | project `beauty-staging` | `staging` | staging host | synthetic only until OD-04 |
| prod | project `beauty-prod` (region per OD-04) | `prod` | prod host + allowlist | real data after gates |

## 7. CI/CD pipeline (provider-agnostic scripts in `tool/ci/`, OD-18)

| Stage | Trigger | Steps |
|---|---|---|
| `verify` | every push / PR | `dart format --set-exit-if-changed`, `flutter analyze`, `flutter test` (unit/widget/golden), `deno fmt --check`, `deno lint`, `deno test` (unit), admin `lint`+`typecheck`+`vitest`, secret scan, Commerce guard scan (AT-63) |
| `backend` | every PR | replay migrations on a clean hosted test target, run pgTAP through a PostgreSQL client, run Deno Edge integration and race tests, generate the AT coverage report |
| `e2e` | PR to `main` (nightly at minimum) | hosted test target with `flutter test integration_test` on the emulator and Playwright Admin E2E |
| `build` | `main` | APK/AAB `staging` flavor, admin build, artifact secret scan |
| `deploy-staging` | `main` | `supabase db push` (staging), `supabase functions deploy`, set secrets check, admin deploy, distribute staging APK |
| Release evidence | G4/G5 candidate | M0-13 checks M10 runner results against the required cases for the candidate build and staging environment. Required real-provider and domain cases carry their integration evidence. |
| `deploy-prod` | release tag + manual approval | backup verified → `db push` → functions deploy → admin deploy → AAB to Play closed/internal track |

## 8. Backup & recovery (NFR-06, AT-50)
Prod: daily backups + PITR if budget allows; Storage objects copied to an independent backup location per retention policy (Design §14 item 10). Restore drill in staging each milestone gate from M8 onward: restore DB, restore a Storage object, verify path/permissions, re-apply takedowns before reads are re-enabled.
