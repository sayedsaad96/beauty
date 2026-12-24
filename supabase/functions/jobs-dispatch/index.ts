import { connectCommandDatabase } from "../_shared/db.ts";
import { FcmHttpV1 } from "../_shared/adapters/push/FcmHttpV1.ts";
import { createMediaCleanup } from "../media-command/cleanup.ts";
import { createStorageAdapter } from "../media-command/storage.ts";
import { createJobStore } from "./db.ts";
import { createJobsHandler } from "./handler.ts";
import { createPushDispatcher } from "./handlers/notify.ts";

const sql = connectCommandDatabase(
  Deno.env.get("EDGE_COMMAND_DB_URL") ?? "",
  Deno.env.get("EDGE_COMMAND_DB_CA_BASE64"),
);
const storageUrl = Deno.env.get("SUPABASE_URL");
const storageKey = Deno.env.get("MEDIA_STORAGE_API_KEY");
const cleanupMedia = storageUrl && storageKey
  ? createMediaCleanup(sql, createStorageAdapter(storageUrl, storageKey))
  : undefined;
const pushConfig = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
const pushKey = Deno.env.get("PUSH_TOKEN_KEY");
let dispatchPush: (() => Promise<Record<string, number>>) | undefined;
if (pushConfig && pushKey) {
  try {
    dispatchPush = createPushDispatcher(
      sql,
      new FcmHttpV1(pushConfig),
      pushKey,
    );
  } catch {
    console.error("FCM configuration rejected");
  }
}
Deno.serve(
  createJobsHandler(
    createJobStore(sql, cleanupMedia, Boolean(dispatchPush)),
    Deno.env.get("JOBS_CRON_SECRET") ?? "",
    undefined,
    undefined,
    dispatchPush,
  ),
);
