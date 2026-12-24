import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createRightsCommandCaller } from "./db.ts";
import { createRightsCommandHandler } from "./handler.ts";
import { createMediaCleanup } from "../media-command/cleanup.ts";
import { createStorageAdapter } from "../media-command/storage.ts";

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
const sql = connectCommandDatabase(
  requiredEnv("EDGE_COMMAND_DB_URL"),
  Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
);
const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",").map((origin) => origin.trim()).filter(Boolean);
Deno.serve(
  createRightsCommandHandler({
    authenticate,
    callCommand: createRightsCommandCaller(
      sql,
      createMediaCleanup(
        sql,
        createStorageAdapter(
          requiredEnv("SUPABASE_URL"),
          requiredEnv("MEDIA_STORAGE_API_KEY"),
        ),
      ),
    ),
    allowedOrigins,
  }),
);
