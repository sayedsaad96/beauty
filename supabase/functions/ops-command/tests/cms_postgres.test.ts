import { equal } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const variable = "TEST_EDITORIAL_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-07 PostgreSQL-backed CMS requires rights and publishes through Edge",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    try {
      const handler = createOpsCommandHandler(
        {
          authenticate(request) {
            const auth = request.headers.get("authorization");
            if (!auth) return Promise.resolve({ kind: "anonymous" });
            return Promise.resolve({
              kind: "authenticated",
              actorId: "90700000-0000-4000-8000-000000000001",
              aal: "aal2",
              verifiedMfaTime: new Date(
                Date.now() - (auth === "stale" ? 360_000 : 1000),
              ).toISOString(),
            });
          },
          callCommand: createOpsCommandCaller(sql),
          allowedOrigins: [],
          log: () => {},
        },
        (request, permission) =>
          Promise.resolve(
            permission === "CMS_PUBLISH" &&
              request.headers.get("authorization") !== "moderator",
          ),
      );
      const send = (
        command: string,
        payload: object,
        auth = "recent",
        aggregate_id: string | null = null,
        expected_version: number | null = null,
      ) =>
        handler(
          new Request("http://localhost/ops-command", {
            method: "POST",
            headers: {
              "content-type": "application/json",
              ...(auth ? { authorization: auth } : {}),
            },
            body: JSON.stringify({
              command,
              request_id: crypto.randomUUID(),
              idempotency_key: crypto.randomUUID(),
              aggregate_id,
              expected_version,
              payload,
            }),
          }),
        );
      const draft = {
        title: "Local editorial hero",
        placement: "HOME_HERO",
        cover_media_id: "90700000-0000-4000-8000-000000000010",
      };
      equal((await send("admin.upsertEditorial", draft, "")).status, 401);
      equal((await send("admin.upsertEditorial", draft, "stale")).status, 403);
      equal(
        (await send("admin.upsertEditorial", draft, "moderator")).status,
        403,
      );
      const created = await send("admin.upsertEditorial", draft);
      equal(created.status, 200);
      const record = await created.json();
      equal(record.state, "DRAFT");
      const denied = await send(
        "admin.publishEditorial",
        { reason_text: "Rights absent" },
        "recent",
        record.entity_id,
        1,
      );
      equal((await denied.json()).error.code, "CONTENT_RIGHTS_DENIED");
      const published = await send(
        "admin.publishEditorial",
        { rights_verified: true, reason_text: "Rights verified locally" },
        "recent",
        record.entity_id,
        1,
      );
      equal(published.status, 200);
      equal((await published.json()).state, "PUBLISHED");
      const archived = await send(
        "admin.archiveEditorial",
        { reason_text: "Campaign ended" },
        "recent",
        record.entity_id,
        2,
      );
      equal(archived.status, 200);
      equal((await archived.json()).state, "ARCHIVED");
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
