# Hosted Supabase

The Flutter `dev` flavor connects over HTTPS to the selected Supabase project. The [developer setup guide](../docs/implementation/DEV_SETUP.md) describes the client environment file and emulator command.

Store database migrations under `supabase/migrations/`. Create migration files with `supabase migration new <name>`. Replay the migration history on a clean, isolated hosted test project or branch and run pgTAP through a PostgreSQL client. The `seed.sql` file is for synthetic test data. CI applies reviewed migrations to staging and production after verification. [Supabase deployment guide](https://supabase.com/docs/guides/deployment/database-migrations)

Verify Data API exposure, Auth signup and JWT lifetime, and the required Realtime and Storage settings before exercising the corresponding backend features. Keep application tables in the `public` Data API schema and command and authorization schemas private. Use synthetic phone numbers and fixed OTPs only on the isolated test target. The identity and Admin Auth tasks own SMS provider and TOTP verification.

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
