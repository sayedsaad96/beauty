import { createLogOnlyProvider } from "../_shared/adapters/sms/log_only.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createSmsHook, smsHookError } from "./handler.ts";
import { createOtpOutcomeRecorder, createOtpReservation } from "./quota.ts";

function configuredHandler() {
  const signingSecret = Deno.env.get("SEND_SMS_HOOK_SECRET");
  const quotaSecret = Deno.env.get("SMS_QUOTA_HMAC_KEY");
  if (
    !signingSecret ||
    !/^v1,whsec_[A-Za-z0-9+/]{32,}={0,2}$/.test(signingSecret) ||
    !quotaSecret || !/^[A-Fa-f0-9]{64}$/.test(quotaSecret)
  ) {
    return () => smsHookError(503, "PROVIDER_NOT_CONFIGURED");
  }
  const databaseUrl = Deno.env.get("EDGE_COMMAND_DB_URL");
  const provider =
    Deno.env.get("SMS_PROVIDER_MODE") === "log-only" && databaseUrl
      ? createLogOnlyProvider({
        environment: Deno.env.get("SMS_DEPLOYMENT_ENV"),
        synthetic: Deno.env.get("SMS_SYNTHETIC_FIXTURES") === "true",
        hosted: Boolean(
          Deno.env.get("DENO_DEPLOYMENT_ID") || Deno.env.get("SB_REGION"),
        ),
        projectUrl: Deno.env.get("SUPABASE_URL"),
        databaseUrl,
        testPhones: (Deno.env.get("SMS_TEST_PHONE_ALLOWLIST") ?? "").split(",")
          .map((phone) => phone.trim()).filter(Boolean),
      })
      : undefined;

  try {
    const sql = provider && databaseUrl
      ? connectCommandDatabase(
        databaseUrl,
        Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
      )
      : undefined;
    return createSmsHook({
      signingSecret,
      quotaSecret: quotaSecret.toLowerCase(),
      template: Deno.env.get("SMS_OTP_MESSAGE_AR"),
      provider,
      reserve: sql ? createOtpReservation(sql) : undefined,
      recordOutcome: sql ? createOtpOutcomeRecorder(sql, true) : undefined,
    });
  } catch {
    return () => smsHookError(503, "PROVIDER_NOT_CONFIGURED");
  }
}

Deno.serve(configuredHandler());
