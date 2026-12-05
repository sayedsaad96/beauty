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

## Local admin fixtures

The optional `seed/admin_staff_local.sql` fixture creates `owner@beauty-admin.example` and `safety@beauty-admin.example` on a disposable local database. Run it in a transaction after setting `beauty.seed_environment` to `local` and supplying your fixture password through `beauty.local_admin_seed_password`. The script checks for a local connection and leaves existing fixtures and revoked grants intact. The fixtures have email and password credentials. Admin access requires TOTP.

## Reference data seeds

After replaying the migrations on an isolated test database, use `psql` with its connection configured for that database. Set the target seed environment in the same transaction as the SQL files:

```sh
psql -X --set=ON_ERROR_STOP=1 --single-transaction \
  --command="SET LOCAL beauty.seed_environment = 'staging'" \
  --file=supabase/seed/areas_egypt.sql \
  --file=supabase/seed/config_defaults.sql \
  --file=supabase/seed/legal_documents_drafts.sql
```

The geography seed covers the 27 governorates plus selected cities and districts in Cairo, Giza and Alexandria. The config seed accepts `dev`, `staging`, and `prod`. `local` is for isolated test runs and uses the `dev` flag namespace. Re-running the seeds keeps existing values on conflict.

For a reviewed production deployment, select `prod` and run only `areas_egypt.sql` and `config_defaults.sql`. The separate draft legal seed accepts `local` and `staging` and rejects a database already seeded for production. Publish approved legal documents before enabling production consent. The interim eligibility policy keeps the contract rule for ages 18–20 unresolved pending OD-01. [Open decisions](../docs/audit/open-decisions-and-blockers.md)

Public clients get the active reference projections, published legal documents, and flag and config fields explicitly marked `client_visible`. The flag response includes its environment. Raw settings and lock reasons are reserved for trusted database commands.
