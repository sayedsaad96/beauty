import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createMediaCleanup } from "./cleanup.ts";
import { createMediaCommandCaller } from "./db.ts";
import { createMediaGateway } from "./gateway.ts";
import { createMediaCommandHandler } from "./handler.ts";
import { createStorageAdapter } from "./storage.ts";

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing Edge environment variable ${name}`);
  return value;
}

const projectUrl = requiredEnv("SUPABASE_URL");
const publishableKeys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
const key = publishableKeys ? JSON.parse(publishableKeys).default : undefined;
const authenticate = createSupabaseAuthenticator({
  projectUrl,
  publishableKey: typeof key === "string" && key.startsWith("sb_publishable_")
    ? key
    : requiredEnv("SUPABASE_ANON_KEY"),
});
const sql = connectCommandDatabase(
  requiredEnv("EDGE_COMMAND_DB_URL"),
  Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
);
const storage = createStorageAdapter(
  projectUrl,
  requiredEnv("MEDIA_STORAGE_API_KEY"),
);
const callCommand = createMediaCommandCaller(sql, storage);
const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",").map((origin) => origin.trim()).filter(Boolean);

Deno.serve(createMediaGateway(
  createMediaCommandHandler({ authenticate, callCommand, allowedOrigins }),
  createMediaCleanup(sql, storage),
  Deno.env.get("MEDIA_CLEANUP_TOKEN"),
));
