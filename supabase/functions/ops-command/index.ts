import { createSupabaseAuthenticator } from "../_shared/auth.ts";
import { connectCommandDatabase } from "../_shared/db.ts";
import { createStaffAuthAdmin } from "./auth_admin.ts";
import { createOpsCommandCaller } from "./db.ts";
import { createOpsCommandHandler, createStaffAccessReader } from "./handler.ts";
import { createRestrictedExportHandler } from "./restricted_export.ts";

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing Edge environment variable ${name}`);
  return value;
}

const projectUrl = requiredEnv("SUPABASE_URL");
const keys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
const key = keys ? JSON.parse(keys).default : undefined;
const publishableKey =
  typeof key === "string" && key.startsWith("sb_publishable_")
    ? key
    : requiredEnv("SUPABASE_ANON_KEY");
const staffAuthKey = Deno.env.get("STAFF_AUTH_API_KEY");
const inviteRedirect = Deno.env.get("STAFF_INVITE_REDIRECT_URL");
const staffAuth = staffAuthKey?.startsWith("sb_secret_") && inviteRedirect
  ? createStaffAuthAdmin(projectUrl, staffAuthKey, inviteRedirect)
  : undefined;
const sql = connectCommandDatabase(
  requiredEnv("EDGE_COMMAND_DB_URL"),
  Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
);
const callCommand = createOpsCommandCaller(sql, staffAuth);
const allowedOrigins = (Deno.env.get("EDGE_COMMAND_ALLOWED_ORIGINS") ?? "")
  .split(",").map((origin) => origin.trim()).filter(Boolean);

const authenticate = createSupabaseAuthenticator({
  projectUrl,
  publishableKey,
});
const handleCommand = createOpsCommandHandler({
  authenticate,
  callCommand,
  allowedOrigins,
}, createStaffAccessReader(projectUrl, publishableKey));
const handleDownload = createRestrictedExportHandler(
  sql,
  authenticate,
  allowedOrigins,
);
Deno.serve((request) =>
  new URL(request.url).searchParams.has("export")
    ? handleDownload(request)
    : handleCommand(request)
);
