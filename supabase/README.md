# Hosted Supabase

The Flutter `dev` flavor connects over HTTPS to the selected Supabase project. The [developer setup guide](../docs/implementation/DEV_SETUP.md) describes the client environment file and emulator command.

Store database migrations under `supabase/migrations/`. Create migration files with `supabase migration new <name>`. Replay the migration history on a clean, isolated hosted test project or branch and run pgTAP through a PostgreSQL client. The `seed.sql` file is for synthetic test data. CI applies reviewed migrations to staging and production after verification. [Supabase deployment guide](https://supabase.com/docs/guides/deployment/database-migrations)

Verify Data API exposure, Auth signup and JWT lifetime, and the required Realtime and Storage settings before exercising the corresponding backend features. Keep application tables in the `public` Data API schema and command and authorization schemas private. Use synthetic phone numbers and fixed OTPs only on the isolated test target. The identity and Admin Auth tasks own SMS provider and TOTP verification.
