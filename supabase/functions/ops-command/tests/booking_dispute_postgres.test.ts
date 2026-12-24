import { deepEqual, equal, ok } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const variable = "TEST_BOOKING_DISPUTE_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-06 PostgreSQL-backed Edge booking dispute and refund recommendation",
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
            const authorization = request.headers.get("authorization");
            if (!authorization) return Promise.resolve({ kind: "anonymous" });
            return Promise.resolve({
              kind: "authenticated",
              actorId: "90600000-0000-4000-8000-000000000001",
              aal: "aal2",
              verifiedMfaTime: new Date(
                Date.now() - (authorization === "stale" ? 360_000 : 1000),
              ).toISOString(),
            });
          },
          callCommand: createOpsCommandCaller(sql),
          allowedOrigins: [],
          log: () => {},
        },
        (_request, permission) =>
          Promise.resolve(permission === "MODERATION_DECIDE"),
      );
      const make = (expected_version: number, action: string, extra = {}) => ({
        command: "admin.resolveBookingDispute",
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
        aggregate_id: "90600000-0000-4000-8000-000000000012",
        expected_version,
        payload: {
          dispute_id: "90600000-0000-4000-8000-000000000010",
          action,
          reason_text: "Reviewed the synthetic booking evidence",
          ...extra,
        },
      });
      const send = (body: object, auth = "recent") =>
        handler(
          new Request("http://localhost/ops-command", {
            method: "POST",
            headers: {
              "content-type": "application/json",
              ...(auth ? { authorization: auth } : {}),
            },
            body: JSON.stringify(body),
          }),
        );

      const review = make(1, "START_REVIEW");
      equal((await send(review, "")).status, 401);
      equal((await send(review, "stale")).status, 403);
      equal(
        (await send(
          make(1, "RESOLVE", { payment_status: "RECEIVED_CONFIRMED" }),
        )).status,
        400,
      );
      const started = await send(review);
      equal(started.status, 200);
      equal((await started.json()).state, "UNDER_REVIEW");
      equal(
        (await send(make(1, "RESOLVE", { resolution_code: "REFUND_DUE" })))
          .status,
        409,
      );
      const resolution = make(2, "RESOLVE", { resolution_code: "REFUND_DUE" });
      const resolved = await send(resolution);
      equal(resolved.status, 200);
      const receipt = await resolved.json();
      equal(receipt.state, "RESOLVED");
      ok(JSON.parse(receipt.next_action).refund_suggested);
      deepEqual(await (await send(resolution)).json(), receipt);
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
