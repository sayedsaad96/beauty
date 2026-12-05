import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createAccountCommandCaller } from "./db.ts";
import { createAccountCommandHandler } from "./handler.ts";
import { createPushTokenProtector } from "./push_token.ts";

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing Edge environment variable ${name}`);
  return value;
}

const publishableKeys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
const key = publishableKeys ? JSON.parse(publishableKeys).default : undefined;
const authenticate = createSupabaseAuthenticator({
  projectUrl: requiredEnv("SUPABASE_URL"),
  publishableKey: typeof key === "string" && key.startsWith("sb_publishable_")
    ? key
    : requiredEnv("SUPABASE_ANON_KEY"),
});
const callCommand = createAccountCommandCaller(
  connectCommandDatabase(
    requiredEnv("EDGE_COMMAND_DB_URL"),
    Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
  ),
);
const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",")
  .map((origin) => origin.trim()).filter(Boolean);

Deno.serve(
  createAccountCommandHandler(
    { authenticate, callCommand, allowedOrigins },
    createPushTokenProtector(Deno.env.get("PUSH_TOKEN_KEY")),
  ),
);
