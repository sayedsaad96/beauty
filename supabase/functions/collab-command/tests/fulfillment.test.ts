import { equal } from "node:assert/strict";
import { createCollabCommandHandler } from "../handler.ts";

Deno.test("fulfillment routes validate commands and conditional fields", async () => {
  const id = crypto.randomUUID();
  let calls = 0;
  const handler = createCollabCommandHandler({
    authenticate: () =>
      Promise.resolve({ kind: "authenticated", actorId: id, aal: "aal1" }),
    callCommand: (_name, _context, request) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: id,
        state: "OPEN",
        version: 2,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const send = (
    command: string,
    payload: object,
    expected_version: number | null = 1,
  ) =>
    handler(
      new Request("https://example.test", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          authorization: "Bearer test",
        },
        body: JSON.stringify({
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          command,
          aggregate_id: id,
          expected_version,
          payload,
        }),
      }),
    );
  for (
    const [command, payload] of [
      ["collaboration.paymentEvent", { event: "MARKED_SENT" }],
      ["collaboration.submitDeliverable", {
        deliverable_id: id,
        url: "https://example.com/file",
      }],
      ["collaboration.acknowledgeDeliverable", {
        deliverable_id: id,
        decision: "RECEIVED",
      }],
      ["collaboration.openDispute", {
        reason_code: "OTHER",
        reason_text: "Problem",
        affects_reviews: true,
        affects_capacity: false,
      }],
    ] as const
  ) equal((await send(command, payload)).status, 200);
  equal(
    (await send("collaboration.paymentEvent", { event: "DISPUTED" })).status,
    400,
  );
  equal(
    (await send("collaboration.submitDeliverable", {
      deliverable_id: id,
      url: "http://example.com",
    })).status,
    400,
  );
  equal(
    (await send("collaboration.acknowledgeDeliverable", {
      deliverable_id: id,
      decision: "REVISION_REQUESTED",
    })).status,
    400,
  );
  equal(
    (await send("collaboration.paymentEvent", { event: "MARKED_SENT" }, null))
      .status,
    400,
  );
  equal(calls, 4);
});
