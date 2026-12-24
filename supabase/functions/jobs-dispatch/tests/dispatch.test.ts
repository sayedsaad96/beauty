import { deepEqual, equal } from "node:assert/strict";
import type { JobStore, OutboxEvent } from "../dispatch.ts";
import { createJobsHandler } from "../handler.ts";

const secret = "a".repeat(64);
const event: OutboxEvent = {
  id: "fixture",
  event_type: "booking.confirmed",
  aggregate_type: "booking",
  aggregate_id: "fixture-booking",
  payload: {},
  occurred_at: "2026-01-01T00:00:00Z",
  attempts: 1,
  claim_token: "first",
};

function call(job: string, bearer = secret) {
  return new Request("http://localhost/jobs-dispatch", {
    method: "POST",
    headers: { authorization: `Bearer ${bearer}`, "x-beauty-job": job },
  });
}

function store(replace: Partial<JobStore> = {}): JobStore {
  return {
    claim: () => Promise.resolve([event]),
    complete: () => Promise.resolve(true),
    fail: () => Promise.resolve(true),
    sweep: () => Promise.resolve({ requests_expired: 1 }),
    ...replace,
  };
}

Deno.test("cron authentication and job selection run before any database effects", async () => {
  let calls = 0;
  const handle = createJobsHandler(
    store({
      sweep: () => {
        calls++;
        return Promise.resolve({ requests_expired: 1 });
      },
    }),
    secret,
    new Map(),
    () => {},
  );
  equal((await handle(call("sweep", "b".repeat(64)))).status, 401);
  equal((await handle(call("unknown"))).status, 400);
  equal(
    (await handle(new Request("http://localhost/jobs-dispatch"))).status,
    405,
  );
  equal(calls, 0);
  deepEqual(await (await handle(call("sweep"))).json(), {
    requests_expired: 1,
  });
  equal(calls, 1);
});

Deno.test("handler failures leave other events dispatchable and logs omit payloads", async () => {
  const logs: unknown[] = [];
  const traced: string[] = [];
  const other = { ...event, id: "other", event_type: "unregistered" };
  const handle = createJobsHandler(
    store({
      claim: () => Promise.resolve([event, other]),
      complete: (value) => {
        traced.push(value.id);
        return Promise.resolve(true);
      },
      fail: (value) => {
        traced.push(value.id);
        return Promise.resolve(true);
      },
    }),
    secret,
    new Map([[event.event_type, () => {
      throw new Error("PRIVATE_FIXTURE_CONTENT");
    }]]),
    (entry) => logs.push(entry),
  );
  deepEqual(await (await handle(call("outbox"))).json(), {
    claimed: 2,
    completed: 1,
    failed: 1,
    stale: 0,
  });
  deepEqual(traced, ["fixture", "other"]);
  equal(JSON.stringify(logs).includes("PRIVATE_FIXTURE_CONTENT"), false);
});

Deno.test("AT-50 redelivery after a lost acknowledgement preserves one handler effect", async () => {
  let attempts = 0;
  const effects = new Set<string>();
  const handle = createJobsHandler(
    store({
      claim: () =>
        Promise.resolve([{
          ...event,
          claim_token: String(++attempts),
          attempts,
        }]),
      complete: () => {
        if (attempts === 1) {
          return Promise.reject(
            new Error("simulated lost database connection"),
          );
        }
        return Promise.resolve(true);
      },
      fail: () => {
        return Promise.reject(
          new Error(
            "must preserve the claim after acknowledgement failure",
          ),
        );
      },
    }),
    secret,
    new Map([[event.event_type, (value: OutboxEvent) => {
      effects.add(value.id);
    }]]),
    () => {},
  );
  equal((await handle(call("outbox"))).status, 503);
  deepEqual(await (await handle(call("outbox"))).json(), {
    claimed: 1,
    completed: 1,
    failed: 0,
    stale: 0,
  });
  deepEqual([...effects], [event.id]);
});
