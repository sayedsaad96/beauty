import { deepEqual, equal } from "node:assert/strict";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../../ops-command/db.ts";
import { createOpsCommandHandler } from "../../ops-command/handler.ts";
import { createCollabCommandCaller } from "../db.ts";
import { createCollabCommandHandler } from "../handler.ts";

const variable = "TEST_FULFILLMENT_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;
const agreement = "61200000-0000-4000-8000-000000000032";
const actors = {
  brand: "60300000-0000-4000-8000-000000000001",
  model: "60500000-0000-4000-8000-000000000002",
  staff: "60300000-0000-4000-8000-000000000003",
} as const;
type Actor = keyof typeof actors;

Deno.test({
  name:
    "AT-28: PostgreSQL-backed Edge ledger, repeat requests, dispute review and refund",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const authenticate: CommandDependencies["authenticate"] = (request) => {
      const actor = request.headers.get("authorization")?.slice(7) as Actor;
      return Promise.resolve({
        kind: "authenticated",
        actorId: actors[actor],
        aal: actor === "staff" ? "aal2" : "aal1",
        verifiedMfaTime: actor === "staff"
          ? new Date(Date.now() - 1000).toISOString()
          : undefined,
      });
    };
    const shared = { authenticate, allowedOrigins: [], log: () => {} };
    const collab = createCollabCommandHandler({
      ...shared,
      callCommand: createCollabCommandCaller(sql),
    });
    const ops = createOpsCommandHandler({
      ...shared,
      callCommand: createOpsCommandCaller(sql),
    }, (request, permission) =>
      Promise.resolve(
        request.headers.get("authorization") === "Bearer staff" &&
          permission === "MODERATION_DECIDE",
      ));
    const make = (command: string, version: number, payload: object) => ({
      command,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      expected_version: version,
      aggregate_id: agreement,
      payload,
    });
    const post = async (actor: Actor, body: ReturnType<typeof make>) => {
      const handler = body.command.startsWith("admin.") ? ops : collab;
      const response = await handler(
        new Request("http://127.0.0.1/command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(body),
        }),
      );
      return { status: response.status, data: await response.json() };
    };
    const payment = (version: number, event: string, extras = {}) =>
      make("collaboration.paymentEvent", version, { event, ...extras });
    try {
      equal((await post("model", payment(1, "MARKED_SENT"))).status, 403);
      const sentRequest = payment(1, "MARKED_SENT");
      const sent = await post("brand", sentRequest);
      equal(sent.status, 200, JSON.stringify(sent.data));
      equal(JSON.parse(sent.data.next_action).payment_wording, "إقرار يدوي");
      deepEqual(await post("brand", sentRequest), sent);
      const stale = await post("model", payment(1, "RECEIVED_CONFIRMED"));
      equal(stale.data.error.code, "VERSION_CONFLICT");
      const disputed = await post(
        "model",
        payment(sent.data.version, "DISPUTED", { reason_text: "Synthetic" }),
      );
      equal(disputed.data.state, "DISPUTED", JSON.stringify(disputed.data));
      const disputeId = JSON.parse(disputed.data.next_action).reference_id;
      const reviewed = await post(
        "staff",
        make("admin.resolveDispute", disputed.data.version, {
          dispute_id: disputeId,
          action: "START_REVIEW",
        }),
      );
      equal(reviewed.data.state, "UNDER_REVIEW", JSON.stringify(reviewed.data));
      const resolved = await post(
        "staff",
        make("admin.resolveDispute", reviewed.data.version, {
          dispute_id: disputeId,
          action: "RESOLVE",
          resolution_code: "MUTUAL",
          reason_text: "Synthetic settlement",
          request_refund: true,
        }),
      );
      equal(resolved.data.state, "RESOLVED", JSON.stringify(resolved.data));
      equal(
        JSON.parse(resolved.data.next_action).fulfillment_status,
        "CLOSED_BY_RESOLUTION",
      );
      const refunded = await post(
        "brand",
        payment(resolved.data.version, "REFUNDED"),
      );
      equal(refunded.data.state, "REFUNDED", JSON.stringify(refunded.data));
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
