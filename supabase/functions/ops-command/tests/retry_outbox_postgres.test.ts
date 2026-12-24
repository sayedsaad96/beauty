import { equal } from "node:assert/strict";
import retry from "../../../../contracts/fixtures/admin.retryOutbox.request.json" with {
  type: "json",
};
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const variable = "TEST_OUTBOX_RETRY_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-12 PostgreSQL-backed Edge retries only dead events as Owner with fresh MFA",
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
              actorId: auth === "moderator"
                ? "90900000-0000-4000-8000-000000000003"
                : "90900000-0000-4000-8000-000000000001",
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
        (_request, permission) => Promise.resolve(permission === "AUDIT_READ"),
      );
      const send = async (body: object, auth = "owner") => {
        const response = await handler(
          new Request("http://localhost/ops-command", {
            method: "POST",
            headers: {
              "content-type": "application/json",
              ...(auth ? { authorization: auth } : {}),
            },
            body: JSON.stringify(body),
          }),
        );
        return { status: response.status, data: await response.json() };
      };
      equal((await send(retry, "")).status, 401);
      equal((await send(retry, "stale")).status, 403);
      equal((await send(retry, "moderator")).status, 403);
      const accepted = await send(retry);
      equal(accepted.status, 200, JSON.stringify(accepted.data));
      equal(accepted.data.state, "PENDING");
      equal(
        (await send(retry)).data.audit_event_id,
        accepted.data.audit_event_id,
      );
      equal(
        (await send({ ...retry, idempotency_key: crypto.randomUUID() })).status,
        409,
      );
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
