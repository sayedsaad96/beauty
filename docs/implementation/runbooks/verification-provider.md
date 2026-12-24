# Liveness and Face Match verification

OD-02 is open. The implemented adapter is for synthetic models in local test databases. Staging and production keep the verification flow unavailable with `CONFIRMATION_BLOCKED` until the approved provider is integrated. Age and contractual eligibility use the separate model eligibility policy. [Open decisions and blockers](../../audit/open-decisions-and-blockers.md)

## Data flow

An authenticated model starts a check for the current version of her private reference photo. The gateway returns the provider session data for the capture client. The provider sends its result to the server webhook. The webhook verifies the signature before sending the result to the database. The database binds it to the pending provider session and photo version, records the minimal evidence, and applies the current eligibility and agreement signature checks.

Persist method, provider, assurance level, result, check and expiration times, and an opaque evidence reference. Keep raw selfies, video, face templates, callback bodies, and signed media URLs out of application storage and logs. Retain the event identifier and a payload digest for deduplication. Use the opaque evidence reference only for authorized review under the approved retention policy.

## Local synthetic verification

Use a disposable local PostgreSQL instance with the migrations applied and synthetic Auth and model fixtures. The fixture assigns the synthetic model a private reference-photo record and registers its ID in `private.local_verification_subjects`. Enable `beauty.seed_environment=local` on the disposable database connections for the test. Keep fixture records and that setting confined to the disposable database.

| Edge setting | Local value or purpose |
|---|---|
| `VERIFICATION_PROVIDER_MODE` | `fake` |
| `VERIFICATION_DEPLOYMENT_ENV` | `local` |
| `VERIFICATION_SYNTHETIC_FIXTURES` | `true` |
| `SUPABASE_URL` | Loopback project endpoint |
| `EDGE_COMMAND_DB_URL` | Loopback connection for the existing `edge_command` role |
| `VERIFICATION_DB_URL` | Separate loopback connection for the `edge_verification` role |
| `VERIFICATION_WEBHOOK_HMAC_KEY` | Local 32-byte random signing secret encoded as hex |

The synthetic callback test signs the exact JSON body with HMAC-SHA256 and supplies the timestamp and signature headers. The signing secret stays with the provider fixture and webhook. The client only receives session data. Keep the auth endpoint and the database credentials local, and discard the database once the run finishes.

For the database-backed Deno test, load `supabase/tests/fixtures/m6_05_castings_http.sql` and then `supabase/tests/fixtures/m6_09_verification_http.sql` into the disposable test database. Set `TEST_VERIFICATION_COMMAND_DB_URL` to the loopback command-role connection and `TEST_VERIFICATION_EDGE_DB_URL` to the loopback callback-role connection. From `supabase/functions`, run the test with `deno test --frozen --allow-env --allow-net=127.0.0.1:5432 verification-webhook/tests/postgres.test.ts`.

## OD-02 review

- Which legal entities operate the service and its subprocessors? Which countries handle capture, processing, backup, support, telemetry, and deletion? Which transfers and permissions require Legal, DPO, or Security approval?
- Which notice, consent or other approved legal basis covers the reference photo, capture, face templates, and evidence metadata? How can the model withdraw, request access or deletion, contest a result, and reach support?
- What does the provider collect from the app and server? What stays on the device? What encryption, access controls, incident reporting, and key rotation are supported? Can the provider access the private reference using a narrowly scoped, expiring credential?
- How long does each party retain data in active systems, backups, and logs? How are deletion and access requests propagated across subprocessors? Can the provider rule out model training, product improvement, and unrelated reuse of capture data in the contract?
- Which assurance level, presentation-attack tests, false-match thresholds, low-end device results, and manual alternatives do Security and Legal approve? How will staff handle retry exhaustion and appeals without collecting biometric files in support tools?

## Approved provider integration

1. Record the approved provider, DPA, privacy review, retention policy, permitted processing locations and assurance level under OD-02. Obtain the applicable real-data approval before using real participants.
2. Implement the provider session and callback behind the adapter interface. Use provider idempotency for session creation, bind the session to the model and photo version, and configure credentials in environment-specific secret storage. Provision the callback database role with execution of the result command only.
3. In isolated staging, verify the SDK session and signed callback from capture through the agreement becoming ready. Test unsigned and altered callbacks, duplicate events, expiry, changed reference photos, failed liveness or match, outages, retries, and operation on low-end supported devices. Verify data access, deletion, and logging against the approved data flow.
4. Record the build, environment, fixture or authorized participant cohort, and the results for AT-36 and AT-37. Attach the staging evidence to OD-02 before G4. [Release gates](../milestones-and-release-gates.md)
