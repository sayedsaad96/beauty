import { deepEqual, equal, notEqual } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createRetentionCommandCaller } from "../db.ts";
import { createRetentionCommandHandler } from "../handler.ts";

const dbEnv = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable: dbEnv }).state ===
      "granted"
    ? Deno.env.get(dbEnv)
    : undefined;
const actors = [
  "47000000-0000-4000-8000-000000000001",
  "47000000-0000-4000-8000-000000000002",
];
const target = "47000000-0000-4000-8000-000000000011";

Deno.test({
  name:
    "save gateway executes authenticated commands with per-user idempotency",
  ignore: !databaseUrl,
  async fn() {
    const sql = connectCommandDatabase(databaseUrl!);
    const handler = createRetentionCommandHandler({
      authenticate: (r) =>
        Promise.resolve({
          kind: "authenticated",
          actorId:
            actors[r.headers.get("authorization") === "Bearer second" ? 1 : 0],
          aal: "aal1",
        }),
      callCommand: createRetentionCommandCaller(sql),
      allowedOrigins: [],
      log: () => {},
    });
    const body = {
      command: "portfolio.save",
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: null,
      expected_version: null,
      payload: { target_type: "BRAND", target_id: target, saved: true },
    };
    const post = async (value: object, actor: string) => {
      const response = await handler(
        new Request("https://beauty.invalid/retention-command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(value),
        }),
      );
      return { status: response.status, body: await response.json() };
    };
    try {
      const first = await post(body, "first");
      equal(first.status, 200, first.body.error?.message_key);
      equal(first.body.state, "SAVED");
      deepEqual(await post(body, "first"), first);
      const second = await post(body, "second");
      equal(second.status, 200, second.body.error?.message_key);
      equal(second.body.state, "SAVED");
      notEqual(second.body.audit_event_id, first.body.audit_event_id);
      const removed = await post({
        ...body,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
        payload: { ...body.payload, saved: false },
      }, "second");
      equal(removed.status, 200, removed.body.error?.message_key);
      equal(removed.body.state, "UNSAVED");
    } finally {
      await sql.end();
    }
  },
});
