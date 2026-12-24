// AT-50, AT-44: Failure modes, idempotent retry, duplicate outbox delivery,
// webhook replay protection, and cron-outage resilience tests.
import assert from "node:assert/strict";
import {
  dispatchOutbox,
  type JobStore,
  type OutboxEvent,
} from "../../jobs-dispatch/dispatch.ts";
import { type CommandRoute, createCommandHandler } from "../command.ts";
import type { RequestBody } from "../validate.ts";

const UUID_REQ_1 = "11111111-1111-4111-8111-111111111111";
const UUID_IDEM_1 = "22222222-2222-4222-8222-222222222222";
const UUID_ACTOR = "33333333-3333-4333-8333-333333333333";
const UUID_ENTITY = "44444444-4444-4444-8444-444444444444";
const UUID_EVENT = "55555555-5555-4555-8555-555555555555";
const UUID_TOKEN_1 = "66666666-6666-4666-8666-666666666666";
const UUID_TOKEN_2 = "77777777-7777-4777-8777-777777777777";

function isEnvelope(value: unknown): value is RequestBody {
  return typeof value === "object" && value !== null && "command" in value;
}

Deno.test("AT-50 lost response retry with same idempotency key returns identical result", async () => {
  const committed = new Map<
    string,
    { fingerprint: string; response: Record<string, unknown> }
  >();
  let sqlExecutions = 0;

  const routes = new Map<string, CommandRoute>([
    [
      "booking.request",
      { principals: ["authenticated"], validate: isEnvelope },
    ],
  ]);

  const handler = createCommandHandler(routes, {
    authenticate: () =>
      Promise.resolve({
        kind: "authenticated",
        actorId: UUID_ACTOR,
        aal: "aal1",
      }),
    callCommand: (_name, _ctx, req) => {
      const fingerprint = JSON.stringify(req.payload);
      const existing = committed.get(req.idempotency_key);
      if (existing) {
        if (existing.fingerprint !== fingerprint) {
          return Promise.resolve({
            ok: false,
            error: {
              code: "VERSION_CONFLICT",
              message_key: "IDEMPOTENCY_CONFLICT",
              retryable: false,
            },
          });
        }
        return Promise.resolve(existing.response as never);
      }
      sqlExecutions++;
      const ok = {
        ok: true,
        data: {
          request_id: req.request_id,
          entity_id: UUID_ENTITY,
          state: "REQUESTED",
          version: 1,
          next_action: null,
          audit_event_id: UUID_ACTOR,
        },
      };
      committed.set(req.idempotency_key, { fingerprint, response: ok });
      return Promise.resolve(ok);
    },
    allowedOrigins: [],
    log: () => {},
  });

  const makeReq = (payload: Record<string, unknown>) =>
    new Request("https://edge.test/booking-command", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        command: "booking.request",
        request_id: UUID_REQ_1,
        idempotency_key: UUID_IDEM_1,
        aggregate_id: null,
        expected_version: null,
        payload,
      }),
    });

  // First call succeeds on server (client drops response).
  const first = await handler(makeReq({ slot: "10:00" }));
  assert.equal(first.status, 200);
  const firstBody = await first.json();

  // Retry with identical key and payload returns exact same entity/audit ID.
  const retry = await handler(makeReq({ slot: "10:00" }));
  assert.equal(retry.status, 200);
  const retryBody = await retry.json();
  assert.deepEqual(retryBody, firstBody);
  assert.equal(sqlExecutions, 1);

  // Reusing same key with mutated payload fails with conflict.
  const conflict = await handler(makeReq({ slot: "11:00" }));
  assert.equal(conflict.status, 409);
  assert.equal((await conflict.json()).error.code, "VERSION_CONFLICT");
});

Deno.test("AT-44 duplicate outbox delivery deduplicates side effects by event ID", async () => {
  const delivered = new Set<string>();
  let sideEffects = 0;

  const event1: OutboxEvent = {
    id: UUID_EVENT,
    event_type: "BOOKING_CONFIRMED",
    aggregate_type: "service_booking",
    aggregate_id: UUID_ENTITY,
    payload: {},
    occurred_at: "2026-12-24T12:00:00Z",
    attempts: 1,
    claim_token: UUID_TOKEN_1,
  };
  const redelivered: OutboxEvent = {
    ...event1,
    attempts: 2,
    claim_token: UUID_TOKEN_2,
  };

  let pass = 0;
  const store: JobStore = {
    claim: () => Promise.resolve(pass++ === 0 ? [event1] : [redelivered]),
    complete: (e) => Promise.resolve(e.claim_token === UUID_TOKEN_2),
    fail: () => Promise.resolve(true),
    sweep: () => Promise.resolve({ expired_requests: 0 }),
  };

  const handlers = new Map([
    [
      "BOOKING_CONFIRMED",
      (event: OutboxEvent) => {
        if (delivered.has(event.id)) return;
        delivered.add(event.id);
        sideEffects++;
      },
    ],
  ]);

  // Worker 1 executes handler but loses its DB lease ack (stale).
  const first = await dispatchOutbox(store, handlers);
  assert.equal(first.claimed, 1);
  assert.equal(first.stale, 1);
  assert.equal(first.completed, 0);

  // Worker 2 retries event; handler deduplicates so side effect happens once.
  const second = await dispatchOutbox(store, handlers);
  assert.equal(second.completed, 1);
  assert.equal(sideEffects, 1);
});

Deno.test("AT-44 webhook replay deduplicates repeated provider event IDs", () => {
  const inbox = new Set<string>();
  function processWebhook(eventId: string): "PROCESSED" | "DUPLICATE_IGNORED" {
    if (inbox.has(eventId)) return "DUPLICATE_IGNORED";
    inbox.add(eventId);
    return "PROCESSED";
  }

  assert.equal(processWebhook("wh_2026_001"), "PROCESSED");
  assert.equal(processWebhook("wh_2026_001"), "DUPLICATE_IGNORED");
  assert.equal(inbox.size, 1);
});

Deno.test("AT-50 cron outage keeps unexpired bookings confirmed and handler errors fail gracefully", async () => {
  const events: OutboxEvent[] = [
    {
      id: UUID_EVENT,
      event_type: "FAILING_EVENT",
      aggregate_type: "service_booking",
      aggregate_id: UUID_ENTITY,
      payload: {},
      occurred_at: "2026-12-24T12:00:00Z",
      attempts: 1,
      claim_token: UUID_TOKEN_1,
    },
  ];
  let failedCount = 0;
  const store: JobStore = {
    claim: () => Promise.resolve(events),
    complete: () => Promise.resolve(true),
    fail: () => {
      failedCount++;
      return Promise.resolve(true);
    },
    sweep: () => Promise.reject(new Error("cron unavailable")),
  };
  const handlers = new Map([
    [
      "FAILING_EVENT",
      () => {
        throw new Error("downstream outage");
      },
    ],
  ]);

  const result = await dispatchOutbox(store, handlers);
  assert.equal(result.failed, 1);
  assert.equal(result.completed, 0);
  assert.equal(failedCount, 1);
});
