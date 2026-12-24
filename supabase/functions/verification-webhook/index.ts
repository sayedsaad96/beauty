import { createFakeVerificationProvider } from "../_shared/adapters/verification/fake.ts";
import { connectVerificationDatabase } from "../_shared/db.ts";
import { createVerificationResultRecorder } from "./db.ts";
import { createVerificationWebhook, webhookError } from "./handler.ts";

function configuredHandler() {
  const projectUrl = Deno.env.get("SUPABASE_URL");
  const databaseUrl = Deno.env.get("VERIFICATION_DB_URL");
  const synthetic = Deno.env.get("VERIFICATION_SYNTHETIC_FIXTURES");
  const mode = Deno.env.get("VERIFICATION_PROVIDER_MODE");
  try {
    createFakeVerificationProvider({
      deploymentEnvironment: Deno.env.get("VERIFICATION_DEPLOYMENT_ENV"),
      syntheticFixtures: synthetic,
      hosted: Boolean(
        Deno.env.get("DENO_DEPLOYMENT_ID") || Deno.env.get("SB_REGION"),
      ),
      projectUrl,
      databaseUrl,
    });
  } catch {
    return () => webhookError(422, "VERIFICATION_PROVIDER_NOT_APPROVED");
  }
  const secret = Deno.env.get("VERIFICATION_WEBHOOK_HMAC_KEY");
  if (mode !== "fake" || !secret || !databaseUrl) {
    return () => webhookError(422, "VERIFICATION_PROVIDER_NOT_APPROVED");
  }
  try {
    return createVerificationWebhook({
      signingSecret: secret,
      record: createVerificationResultRecorder(
        connectVerificationDatabase(
          databaseUrl,
          Deno.env.get("VERIFICATION_DB_CA_BASE64"),
        ),
      ),
    });
  } catch {
    return () => webhookError(503, "VERIFICATION_PROVIDER_UNAVAILABLE");
  }
}

Deno.serve(configuredHandler());
