import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createStorageAdapter } from "../media-command/storage.ts";
import { createCollabCommandCaller } from "./db.ts";
import { createCollabCommandHandler } from "./handler.ts";

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing Edge environment variable ${name}`);
  return value;
}

const publishableKeys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
const key = publishableKeys ? JSON.parse(publishableKeys).default : undefined;
const projectUrl = requiredEnv("SUPABASE_URL");
const authenticate = createSupabaseAuthenticator({
  projectUrl,
  publishableKey: typeof key === "string" && key.startsWith("sb_publishable_")
    ? key
    : requiredEnv("SUPABASE_ANON_KEY"),
});
const mediaKey = Deno.env.get("MEDIA_STORAGE_API_KEY");
const callCommand = createCollabCommandCaller(
  connectCommandDatabase(
    requiredEnv("EDGE_COMMAND_DB_URL"),
    Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
  ),
  mediaKey ? createStorageAdapter(projectUrl, mediaKey) : undefined,
);
const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",")
  .map((origin) => origin.trim()).filter(Boolean);

Deno.serve(
  createCollabCommandHandler(
    { authenticate, callCommand, allowedOrigins },
  ),
);
