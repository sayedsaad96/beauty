import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { createAttributionSigner } from "../_shared/attribution.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createBookingCommandCaller } from "./db.ts";
import { createBookingCommandHandler } from "./handler.ts";
function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing Edge environment variable ${name}`);
  return value;
}
const keys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
const key = keys ? JSON.parse(keys).default : undefined;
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
const attributionKey = Deno.env.get("ATTRIBUTION_HMAC_KEY");
const attribution = attributionKey
  ? createAttributionSigner(attributionKey)
  : undefined;
const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",").map((s) => s.trim()).filter(Boolean);
Deno.serve(
  createBookingCommandHandler({
    authenticate,
    callCommand: createBookingCommandCaller(sql, attribution),
    allowedOrigins,
  }),
);
