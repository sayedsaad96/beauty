import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createFakeVerificationProvider } from "../_shared/adapters/verification/fake.ts";
import { createVerificationCommandCaller } from "./db.ts";
import { createVerificationCommandHandler } from "./handler.ts";

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing Edge environment variable ${name}`);
  return value;
}

const projectUrl = requiredEnv("SUPABASE_URL");
const publishableKeys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
const publishableKey = publishableKeys
  ? JSON.parse(publishableKeys).default
  : Deno.env.get("SUPABASE_ANON_KEY");
if (typeof publishableKey !== "string" || !publishableKey) {
  throw new Error("Missing Supabase publishable key");
}

let provider: ReturnType<typeof createFakeVerificationProvider> | undefined;
if (Deno.env.get("VERIFICATION_PROVIDER_MODE") === "fake") {
  try {
    provider = createFakeVerificationProvider({
      deploymentEnvironment: Deno.env.get("VERIFICATION_DEPLOYMENT_ENV"),
      syntheticFixtures: Deno.env.get("VERIFICATION_SYNTHETIC_FIXTURES"),
      hosted: Boolean(
        Deno.env.get("DENO_DEPLOYMENT_ID") || Deno.env.get("SB_REGION"),
      ),
      projectUrl,
      databaseUrl: Deno.env.get("EDGE_COMMAND_DB_URL"),
    });
  } catch {
    // The command caller gives the public typed blocked response.
  }
}

const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",").map((origin) => origin.trim()).filter(Boolean);

Deno.serve(createVerificationCommandHandler({
  authenticate: createSupabaseAuthenticator({ projectUrl, publishableKey }),
  callCommand: createVerificationCommandCaller(
    connectCommandDatabase(
      requiredEnv("EDGE_COMMAND_DB_URL"),
      Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
    ),
    provider,
  ),
  allowedOrigins,
}));
