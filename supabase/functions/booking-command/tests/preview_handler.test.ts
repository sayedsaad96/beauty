import { deepEqual, equal } from "node:assert/strict";
import { createBookingCommandHandler } from "../handler.ts";
Deno.test("guest preview is validated, rate limited and replayable", async () => {
  let rateCalls = 0;
  let calls = 0;
  const handler = createBookingCommandHandler({
    authenticate: () => Promise.resolve({ kind: "anonymous" }),
    callCommand: (_name, context, req) => {
      equal(context.principal.kind, "anonymous");
      calls++;
      return Promise.resolve({
        request_id: req.request_id,
        entity_id: String(req.payload.branch_id),
        state: "AVAILABLE",
        version: 1,
        next_action: JSON.stringify({
          slots: [],
          quote: { quote_hash: "a".repeat(64) },
          branch_timezone: "Africa/Cairo",
        }),
        audit_event_id: "",
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, () => {
    rateCalls++;
  });
  const body = {
    command: "booking.preview",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: null,
    expected_version: null,
    payload: {
      branch_id: crypto.randomUUID(),
      date: "2030-01-01",
      location_mode: "IN_BRANCH",
      items: [{
        branch_service_id: crypto.randomUUID(),
        quantity: 1,
        execution_mode: "PARALLEL",
        schedule_group: 0,
      }],
    },
  };
  const post = (b: unknown) =>
    handler(
      new Request("https://example.invalid/booking-command", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(b),
      }),
    );
  const a = await post(body);
  equal(a.status, 200);
  const value = await a.json();
  const b = await post(body);
  equal(b.status, 200);
  deepEqual(await b.json(), value);
  equal(
    (await post({
      ...body,
      payload: { ...body.payload, booking_origin: "UNKNOWN" },
    })).status,
    400,
  );
  equal(rateCalls, 2);
  equal(calls, 2);
});
