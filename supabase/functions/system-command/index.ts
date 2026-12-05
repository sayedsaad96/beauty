import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { connectCommandDatabase, createCommandCaller } from "../_shared/db.ts";
import { createSystemCommandHandler } from "./handler.ts";

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing Edge environment variable ${name}`);
  return value;
}

function publishableKey(): string {
  const keys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (keys) {
    const { default: key } = JSON.parse(keys);
    if (typeof key === "string" && key.startsWith("sb_publishable_")) {
      return key;
    }
  }
  return requiredEnv("SUPABASE_ANON_KEY");
}

const authenticate = createSupabaseAuthenticator({
  projectUrl: requiredEnv("SUPABASE_URL"),
  publishableKey: publishableKey(),
});
const sql = connectCommandDatabase(
  requiredEnv("EDGE_COMMAND_DB_URL"),
  Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
);
const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",").map((origin) => origin.trim()).filter(Boolean);

Deno.serve(createSystemCommandHandler({
  authenticate,
  callCommand: createCommandCaller(sql),
  allowedOrigins,
}));
