# Hosted Supabase

The Flutter `dev` flavor connects over HTTPS to the selected Supabase project. The [developer setup guide](../docs/implementation/DEV_SETUP.md) describes the client environment file and emulator command.

Store database migrations under `supabase/migrations/`. Create migration files with `supabase migration new <name>`. Replay the migration history on a clean, isolated hosted test project or branch and run pgTAP through a PostgreSQL client. The `seed.sql` file is for synthetic test data. CI applies reviewed migrations to staging and production after verification. [Supabase deployment guide](https://supabase.com/docs/guides/deployment/database-migrations)

Verify Data API exposure, Auth signup and JWT lifetime, and the required Realtime and Storage settings before exercising the corresponding backend features. Keep application tables in the `public` Data API schema and command and authorization schemas private. Use synthetic phone numbers and fixed OTPs only on the isolated test target. The identity and Admin Auth tasks own SMS provider and TOTP verification.

## Edge command gateway

`system-command` accepts POST requests with a Supabase user bearer and the [`system.ping` envelope](../contracts/commands/system.ping.request.json). It verifies the bearer against that project's Auth user endpoint. The function configuration delegates authentication to the handler so the handler can return the shared error envelope. For an ambiguous timeout, send the same command and inputs with the original idempotency key. A stored response preserves its original request and audit IDs.

Provision the dedicated `edge_command` login for each approved database. Set `EDGE_COMMAND_DB_URL` only in Edge secrets using its password and the hosted PostgreSQL pooler address. For the Supabase shared pooler, set `EDGE_COMMAND_DB_CA_BASE64` to the official Supabase CA PEM encoded as a single base64 string. The gateway uses the CA to verify remote TLS connections. For browser callers, set `EDGE_COMMAND_ALLOWED_ORIGINS` to a comma-separated list of exact origins. Hosted Supabase supplies the project URL and publishable keys. [Supabase database TLS](https://supabase.com/docs/guides/platform/ssl-enforcement) · [Edge environment variables](https://supabase.com/docs/guides/functions/secrets)

On an isolated hosted target, replay the migrations before deploying with `supabase functions deploy system-command --remote=<test-ref> --use-api`. The PostgreSQL-backed Deno test takes `TEST_EDGE_COMMAND_DB_URL` for a disposable test database with the dedicated login and synthetic active Auth profiles `10400000-0000-4000-8000-000000000041` and `10400000-0000-4000-8000-000000000042`. It starts an HTTP listener on loopback and exercises the command transaction with those fixtures.

Run the PostgreSQL-backed suite over a direct or session-pooler connection from `supabase/functions` with `deno test --frozen --allow-env --allow-net=127.0.0.1,<test-db-host> system-command/tests/postgres.test.ts`. Substitute the disposable database hostname in the network allowlist.

## Account commands

`account-command` uses the shared Edge database login and an authenticated user session. Set `PUSH_TOKEN_KEY` in Edge secrets to 32 random bytes encoded as 64 hex characters. Device registration stores a version byte (`1`), a 12-byte nonce, and the AES-GCM ciphertext with its tag. The SHA-256 token fingerprint is the authenticated additional data. Reuse the client idempotency key for retries. A registration returns the device ID needed to unregister before sign-out.

Consent documents are checked against the latest published version for their type and locale. An adult declaration records an affirmative consent timestamp with no document. An account deletion request marks the account pending and queues the event used by the later deletion workflow.

## Brand commands

`brand-command` uses the shared Edge database login, verifies the caller's Supabase session, and rechecks brand permissions in the database. Load `seed/plans.sql` before testing `brand.create`. An incomplete `brand.publish` returns the required fields in `error.missing`. Use a new idempotency key for a new publish attempt after addressing the checklist.

Set `LINK_DOMAIN` to an HTTPS origin to return manually shareable manager invitation links. For local tests, use `https://beauty-test.invalid`. Invitations expire after seven days and are bound to the signed-in account when accepted.

The local HTTP integration test in `brand-command/tests/postgres.test.ts` uses `TEST_EDGE_COMMAND_DB_URL`, synthetic Auth users `20500000-0000-4000-8000-000000000001` and `20500000-0000-4000-8000-000000000002`, and an active `service_categories` fixture with ID `20500000-0000-4000-8000-000000000020` in a fresh database. Run it from `supabase/functions` with `deno test --frozen --allow-env --allow-net=127.0.0.1 brand-command/tests/postgres.test.ts`.

## Media commands

`media-command` uses the restricted Edge database login and a server-only Supabase Storage secret in `MEDIA_STORAGE_API_KEY`. `media.requestUpload` returns a JSON string containing `full` and `thumb` signed upload URLs in `next_action`. Upload both renditions before calling `media.finalize`. Images must be JPEG or WebP, within the configured byte limit, with a full edge at most 2048 px and a thumbnail edge at most 480 px. The backend rejects images with EXIF or other supported location-bearing metadata, removes rejected objects, and queues a second cleanup after the signed upload window. `media.signedRead` returns a 60-second URL in `next_action`. [Signed upload lifetime](https://supabase.com/docs/reference/javascript/file-buckets-createsigneduploadurl)

Self-owned publication requires the actor to have accepted the current rights declaration. For collaboration assets, use `rights.changeOrReport` with `DECLARE_SUBJECTS` to attest to every pictured model in the collaboration session. Then publish with `source: "COLLABORATION"`, the current confirmed agreement version for every declared model, and a separate photographer declaration. Portfolio rights support optional ISO 8601 `starts_at` and `expires_at` limits. Unsupported restrictions prevent publication.

Each publication uses a fresh `public_path` in `public-portfolio` with `full` and `thumb` renditions. Withdrawal and upheld reports remove affected API results and attempt deletion of the exact public generations. The original asset and rights evidence are retained. The scheduled sweep retries queued deletions and reconciles expired rights when `MEDIA_STORAGE_API_KEY` is configured. The standalone `POST /functions/v1/media-command/cleanup` path also accepts its separate `MEDIA_CLEANUP_TOKEN`, a 64-character lowercase hexadecimal secret. Previously fetched files remain subject to Storage caching. [Public bucket serving](https://supabase.com/docs/guides/storage/buckets/fundamentals)

For the PostgreSQL integration test, load `seed/plans.sql` and `tests/fixtures/m2_08_media_http.sql` on a fresh local database, setting `beauty.seed_environment` to `local` in the fixture transaction. Set the restricted login URI in `TEST_EDGE_COMMAND_DB_URL`. From `supabase/functions`, run `deno test --frozen --allow-env --allow-net=127.0.0.1 media-command/tests/postgres.test.ts`. The test defaults to in-memory object storage. Set `TEST_MEDIA_SUPABASE_URL` and `TEST_MEDIA_STORAGE_API_KEY` to exercise the same scenarios against a local Supabase Storage instance. Only a loopback URL is accepted for this test.

## Share links and attribution

Published brand and portfolio views expose the current relative `share_path`. `link-command` uses the HTTPS `LINK_DOMAIN` origin to return an absolute URL when an authorized member rotates a link. For local tests, use `https://beauty-test.invalid`. A withdrawn portfolio generation loses its link permanently. Guest resolution checks current visibility on every request.

`attribution.touch` returns a signed token in `next_action` for a currently public link or discovery brand. Store `ATTRIBUTION_HMAC_KEY` only on the server as 32 random bytes encoded in 64 hex characters. The token expiry uses `app_config.attribution_ttl_days`. Guest resolution and attribution use per-runtime Edge rate limits. The future booking command can verify the signature, expiry and expected brand with `_shared/attribution.ts`.

Run the link HTTP integration test against an isolated local database with `tests/fixtures/m2_10_link_http.sql` loaded under `beauty.seed_environment=local`. From `supabase/functions`, run `deno test --frozen --allow-env --allow-net=127.0.0.1 link-command/tests/postgres.test.ts` using the restricted URI in `TEST_EDGE_COMMAND_DB_URL`.

## Booking commands

`booking.preview` returns its quote, branch time zone and candidate slots as JSON encoded in `next_action`. The booking form should use the returned `start_at_utc`, `plan_kind` and `quote_hash` for `booking.request`. The request rechecks the selected slot under resource locks. `QUOTE_CHANGED` includes the latest quote in `next_action` so the form can show the new price and submit a new intent if the customer accepts it. The booking function uses the same server `ATTRIBUTION_HMAC_KEY` as `link-command`. Absent or invalid attribution produces `UNKNOWN` without blocking the booking.

Run the preview HTTP and booking request tests against a disposable database. Load `tests/fixtures/m3_03_booking_http.sql` and, for request tests, `tests/fixtures/m3_05_request_http.sql`, with `beauty.seed_environment=local` in the fixture transaction. Use the restricted URI in `TEST_EDGE_COMMAND_DB_URL` and, for the request assertions, the local fixture-writer URI in `TEST_RESERVATION_DB_URL`. From `supabase/functions`, run `deno test --frozen --allow-env --allow-net=127.0.0.1 booking-command/tests/preview_postgres.test.ts booking-command/tests/request_postgres.test.ts`.

`booking.confirm` and `booking.reject` require the booking ID and its current `expected_version`. Confirmation keeps the price and policy snapshots from the original request. If another request took the slot, `SLOT_UNAVAILABLE` includes up to five alternatives in `next_action`. Confirmation of an expired request records the expiry before returning `REQUEST_EXPIRED`. For `booking-command/tests/confirmation_postgres.test.ts`, also load `tests/fixtures/m3_06_confirmation_http.sql` under the same local fixture setting.

`booking.depositEvent` and `booking.refundEvent` record manual actions against the booking version. A late receipt returns `HOLD_EXPIRED` with `REBOOK_OR_REFUND` after committing the receipt. `command.expire_due_booking_holds()` is the internal sweep for M3-11 to schedule. It covers bookings without resource allocations. The migration preserves stored legacy reservation deadlines and makes legacy holds with no recorded deadline due for expiry.

For the local deposit and refund HTTP test, load all three booking fixtures above and seed active Trust & Safety user `11400000-0000-4000-8000-000000000043` on the disposable database. Set both test URIs as above and run `deno test --frozen --allow-env --allow-net=127.0.0.1 booking-command/tests/deposit_postgres.test.ts` from `supabase/functions`. The test supplies synthetic authentication and simulates the cancellation and dispute-resolution decisions from later tasks.

For the local cancellation and reschedule HTTP test, load the three booking fixtures above followed by `tests/fixtures/m3_08_booking_changes_http.sql`. Set the same local test URIs and run `deno test --frozen --allow-env --allow-net=127.0.0.1 booking-command/tests/changes_postgres.test.ts` from `supabase/functions`. The test uses separate Edge connections for the new booking and reschedule race.

For the local completion, no-show and dispute HTTP test, load the preview and request fixtures followed by `tests/fixtures/m3_09_booking_lifecycle_http.sql`. Set the same test URIs and run `deno test --frozen --allow-env --allow-net=127.0.0.1 booking-command/tests/lifecycle_postgres.test.ts` from `supabase/functions`. The test calls the internal eligibility function directly to exercise the review window. Scheduled calls are part of M3-11.

### Reservation races

The booking reservation helpers run inside trusted SQL commands. They lock the source first, then its branch and resources in order. A future reschedule must lock the union of its old and new resources before releasing the original reservation. Hold conversion returns the original and replacement reservation IDs so the calling command can relink its allocations in the same transaction.

Run the isolated two-session race tests against a disposable local PostgreSQL database with all migrations applied. Set `TEST_RESERVATION_DB_URL` to its fixture-writer URI and run `deno test --frozen --allow-env=TEST_RESERVATION_DB_URL --allow-net=127.0.0.1 booking-command/tests/reservation_postgres.test.ts` from `supabase/functions`. The test requires a loopback database and creates synthetic resources. It checks conflicting multi-resource requests and a hold expiring while confirmation waits on a locked resource.

The M3-10 booking race suite runs 200 trials for each of five scenarios. Start with a disposable loopback database with all migrations applied and a dedicated `edge_command` login. Set `TEST_CONCURRENCY_DISPOSABLE=1`, `TEST_CONCURRENCY_ADMIN_DB_URL` to the fixture-writer URI and `TEST_EDGE_COMMAND_DB_URL` to the restricted login URI on that same database. From the repository root, run `./tool/ci/backend.ps1 --local-concurrency` on Windows or `sh tool/ci/backend.sh --local-concurrency` on other platforms. The suite creates synthetic fixtures and exercises real PostgreSQL transactions. Its output is local verification evidence.

The M6-10 tests use the same local race runner. They run 200 trials each for a final casting seat, overlapping agreements for one model, and a session and booking that need the same studio. Enable `beauty.seed_environment=local` for the command login only on the disposable database so the confirmation guard accepts the suite's allowlisted synthetic verification. [Verification runbook](../docs/implementation/runbooks/verification-provider.md)

For M6-11, `v_collaboration_session_lifecycle` supplies the session version for writes, and `v_collaboration_pending_amendments` supplies the exact proposed agreement version and the current aggregate versions. A model can read only her own proposal row. Read proposed terms through the existing agreement terms view and submit approvals or cancellations through `collab-command`.

### Background jobs

The migrations register two jobs that run every minute. The scheduler reads `jobs_dispatch_url` and `jobs_cron_secret` from Vault at invocation time. Store the full URL ending in `/functions/v1/jobs-dispatch` and use a dedicated 64-character lowercase hexadecimal secret. Supply the same value as `JOBS_CRON_SECRET` in the Edge function environment. The jobs stay idle until both Vault entries exist. Use a URL and secret for the environment that owns the database, and rotate these settings when restoring a database into another environment. [Supabase scheduling guide](https://supabase.com/docs/guides/functions/schedule-functions)

The worker leases up to 50 events per invocation and retries handler failures with backoff. Inbox entries, retention facts, push reservations and the outbox acknowledgment share one database transaction. The sweep expires bookings and holds, updates review eligibility, queues grant reminders and prunes finished rate windows and old completed command outcomes. The staff health view reports aggregate queue health.

Inbox entries work as soon as the worker is running. To enable device push, set `FCM_SERVICE_ACCOUNT_JSON` to the Firebase service-account credentials and use the same `PUSH_TOKEN_KEY` already configured for device registration. The service account needs Firebase Cloud Messaging send access to its configured project. The worker sends a generic Arabic message with an inbox reference and attempts each device delivery once. An explicit `UNREGISTERED` response revokes only the matching registration version. The local tests use a fake device and an intercepted HTTPS adapter. [Firebase HTTP v1 configuration](https://firebase.google.com/docs/cloud-messaging/send/v1-api)

The default lead time is 24 hours for confirmed bookings, collaboration sessions, and deliverables, and 15 minutes for deposit holds. Server-only `app_config` keys `booking_reminder_lead_minutes`, `collaboration_session_reminder_lead_minutes`, `collaboration_deliverable_reminder_lead_minutes`, and `deposit_reminder_lead_minutes` override those values. A value of zero disables the corresponding reminder. The worker checks the deadline again before delivery so an old notice is suppressed after cancellation or rescheduling.

The local PostgreSQL worker test uses `TEST_JOBS_ADMIN_DB_URL` and `TEST_EDGE_COMMAND_DB_URL` on the same disposable loopback database. From `supabase/functions`, run `deno test --frozen --allow-env --allow-net=127.0.0.1 jobs-dispatch/tests`.

## Staff Auth operations

`ops-command` verifies the caller's Supabase bearer, recent TOTP, and current `STAFF_MANAGE` permission. SQL records and audits the authorized operation before the server calls Supabase Auth. Provide `STAFF_AUTH_API_KEY` as a server-only Supabase secret API key and set `STAFF_INVITE_REDIRECT_URL` to the Admin SPA's `/accept-staff` URL, with no query or fragment. Add that exact URL to the Auth redirect allowlist and use `templates/staff_invite.html` as the Invite user email template. Local configuration includes `http://127.0.0.1:4173/accept-staff` and the template. The adapter uses this key exclusively for Auth invitations and deletion of recorded TOTP factors. Database access continues to use `EDGE_COMMAND_DB_URL` and the restricted `edge_command` login. [Supabase email templates](https://supabase.com/docs/guides/auth/auth-email-templates) · [Supabase Admin factor deletion](https://supabase.com/docs/reference/javascript/auth-admin-deletefactor)

Invitations create Trust & Safety memberships after the corresponding Auth invitation is verified. Keep the original idempotency key if the outcome is uncertain. A retry can reconcile an Auth user recorded by the original invitation. If Auth has no matching record after an ambiguous response, an operator must reconcile delivery before another invitation can be attempted. MFA reset retries target only TOTP factors belonging to the recorded user. Access remains suspended during reset and requires a newly verified factor afterward. Account management and other staff mutations remain available when the Staff Auth adapter is unconfigured.

The local integration test `ops-command/tests/staff_auth_postgres.test.ts` requires a fresh database with the migrations applied, the restricted login URI in `TEST_EDGE_COMMAND_DB_URL` and a local fixture writer URI in `TEST_STAFF_PROVIDER_DB_URL`. Seed active staff fixtures with UUIDs `11400000-0000-4000-8000-000000000041` as owner and `11400000-0000-4000-8000-000000000043` as Trust & Safety. From `supabase/functions`, run `deno test --frozen --allow-env --allow-net=127.0.0.1 ops-command/tests/staff_auth_postgres.test.ts`. The fixture writer simulates Auth writes in PostgreSQL and the test sends no email.

For browser coverage, run `npx playwright test --config playwright.staff.config.ts` from `admin`. For the database-backed run, start `deno run --frozen --allow-env --allow-net=127.0.0.1 ops-command/tests/staff_browser_bridge.ts` from `supabase/functions` with the same two fixture database URLs and set `E2E_STAFF_BRIDGE_URL` to the printed loopback URL. Give the seeded Trust & Safety account email `member@example.test`. The browser fixture intercepts Auth requests while the bridge exercises the real staff directory, invitation projection and command against the disposable database.

## Local admin fixtures

The optional `seed/admin_staff_local.sql` fixture creates `owner@beauty-admin.example` and `safety@beauty-admin.example` on a disposable local database. Run it in a transaction after setting `beauty.seed_environment` to `local` and supplying your fixture password through `beauty.local_admin_seed_password`. The script checks for a local connection and leaves existing fixtures and revoked grants intact. The fixtures have email and password credentials. Admin access requires TOTP.

## Reference data seeds

After replaying the migrations on an isolated test database, use `psql` with its connection configured for that database. Set the target seed environment in the same transaction as the SQL files:

```sh
psql -X --set=ON_ERROR_STOP=1 --single-transaction \
  --command="SET LOCAL beauty.seed_environment = 'staging'" \
  --file=supabase/seed/areas_egypt.sql \
  --file=supabase/seed/config_defaults.sql \
  --file=supabase/seed/plans.sql \
  --file=supabase/seed/legal_documents_drafts.sql
```

The geography seed covers the 27 governorates plus selected cities and districts in Cairo, Giza and Alexandria. The config seed accepts `dev`, `staging`, and `prod`. `local` is for isolated test runs and uses the `dev` flag namespace. Re-running the seeds keeps existing values on conflict.

The entitlement seed installs the approved Free limits and keeps the Pro bundle in draft pending OD-11. For a reviewed production deployment, select `prod` and load the geography, configuration and plans seeds. The separate draft legal seed accepts `local` and `staging` and rejects a database already seeded for production. Publish approved legal documents before enabling production consent. The interim eligibility policy keeps the contract rule for ages 18–20 unresolved pending OD-01. [Open decisions](../docs/audit/open-decisions-and-blockers.md)

Public clients get the active reference projections, published legal documents, and flag and config fields explicitly marked `client_visible`. The flag response includes its environment. Raw settings and lock reasons are reserved for trusted database commands.

Feature-gated SQL commands use the installation's operator-controlled environment. After applying the M1-12 migration, a trusted database operator must provision exactly one row in `private.flag_installation`, setting `environment` to `dev`, `staging`, or `prod` for that database. With no row, all gated commands fail closed. Do not grant application or Edge roles write access to this table. Commands must check `command._flag_enabled` within their own transaction and return `FEATURE_DISABLED` when false; client-visible flags are UX hints only.

Booking preview permits anonymous requests through the command gateway. Its current
in-process guest cap is shared by the worker and is not an IP or device quota;
production must configure an independently enforced, trusted per-client gateway
limit before exposing this route. Never derive client identity from an untrusted
forwarded header. The planner caps actual resource assignment attempts and returns
`ITINERARY_TOO_COMPLEX` when that bound is reached.
