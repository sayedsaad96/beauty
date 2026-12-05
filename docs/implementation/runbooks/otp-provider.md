# Send SMS hook

M1-06 implements signature verification, an Arabic OTP template, and shared PostgreSQL quotas. OD-03 is open. Keep the hosted Send SMS hook disabled until the provider is approved and the isolated staging test passes. The hook returns `PROVIDER_NOT_CONFIGURED` when delivery is unavailable. See [open decisions](../../audit/open-decisions-and-blockers.md).

## Synthetic checks

Run the Deno suite in `supabase/functions`. The PostgreSQL-backed test uses `TEST_EDGE_COMMAND_DB_URL` pointing to a disposable database with the migrations applied and the `edge_command` login provisioned. Give Deno network access only to that test database and keep the database password in the test environment.

```sh
deno test --frozen auth-sms-hook/tests
deno test --frozen --allow-env --allow-net=127.0.0.1,<test-db-host> auth-sms-hook/tests/postgres.test.ts
```

For a standalone loopback hook process, use `SMS_PROVIDER_MODE=log-only`, `SMS_DEPLOYMENT_ENV=local`, `SMS_SYNTHETIC_FIXTURES=true`, and the exact comma-separated synthetic numbers in `SMS_TEST_PHONE_ALLOWLIST`. `SUPABASE_URL` and the database endpoint in `EDGE_COMMAND_DB_URL` must both be local. Use an isolated hook signing secret and sign fixtures using the Standard Webhooks format. Keep fixture output on the local console. Hosted development can use Supabase test phone settings for app flows. Those settings can bypass delivery and do not exercise this hook. [Supabase Send SMS Hook](https://supabase.com/docs/guides/auth/auth-hooks/send-sms-hook)

## Secrets and limits

| Edge setting | Purpose |
|---|---|
| `SEND_SMS_HOOK_SECRET` | Supabase-generated `v1,whsec_…` secret for this endpoint. Use a different secret for each environment. |
| `SMS_QUOTA_HMAC_KEY` | Independent 32 random bytes encoded as 64 hex characters. Keep it stable across instances. Rotating it resets active quota and replay keys. |
| `EDGE_COMMAND_DB_URL` | Dedicated Edge database login on the selected test or deployment database. |
| `SMS_OTP_MESSAGE_AR` | Optional Arabic message template containing one `{otp}` placeholder. The built-in template is used when unset. |

Database settings `otp_max_per_phone_per_hour` and `otp_max_per_device_per_day` default to 5 and 10. They use fixed UTC windows. The device limit uses the IP in signed GoTrue metadata when supplied. All requests still use the phone quota. The database stores HMAC keys and counters. Preserve Supabase Auth's project-level SMS and OTP issuance limits as a separate control. [Supabase Auth rate limits](https://supabase.com/docs/guides/auth/rate-limits)

A quota reservation counts an attempted send and is committed before the provider call. The hook rejects a repeat event during the signature acceptance window. An ambiguous delivery failure remains a failure. A future provider adapter must reconcile uncertain responses or use provider-side idempotency before retrying a send.

## Approved provider rollout

1. Record the OD-03 approval, sender configuration, and controlled provider-owned test line. Obtain OD-04 approval before using real personal data.
2. Implement the approved provider behind `SmsProvider`. Use server secrets for its credentials, send the rendered Arabic template, and treat rejected, timed-out, and ambiguous results as delivery failures. Keep message contents, recipients, and the provider response out of deployment logs.
3. Set a spend limit and alert thresholds with the approved provider. Configure alerts for cost and abnormal request or failure volume. Record the thresholds and recipients in the staging run.
4. Deploy `auth-sms-hook` to the isolated staging project. Configure **Authentication → Hooks → Send SMS** to call its HTTPS endpoint with the matching signing secret. Verify a successful delivery to the controlled line, a signature rejection, quota enforcement, and a provider failure with no data leak. Record the date, build, provider outcome, and evidence link before G3. [Supabase Auth Hooks](https://supabase.com/docs/guides/auth/auth-hooks)
