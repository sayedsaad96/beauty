import { deepEqual, equal, ok } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBookingCommandCaller } from "../db.ts";
import { createBookingCommandHandler } from "../handler.ts";
const env = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable: env }).state === "granted"
    ? Deno.env.get(env)
    : undefined;
Deno.test({
  name: "guest preview and replay through HTTP and PostgreSQL",
  ignore: !databaseUrl,
  async fn() {
    const sql = connectCommandDatabase(databaseUrl!);
    const handler = createBookingCommandHandler({
      authenticate: () => Promise.resolve({ kind: "anonymous" }),
      callCommand: createBookingCommandCaller(sql),
      allowedOrigins: [],
      log: () => {},
    });
    const server = Deno.serve({
      hostname: "127.0.0.1",
      port: 0,
      onListen: () => {},
    }, handler);
    const body = {
      command: "booking.preview",
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: null,
      expected_version: null,
      payload: {
        branch_id: "33000000-0000-4000-8000-000000000002",
        date: "2030-01-01",
        location_mode: "IN_BRANCH",
        items: [{
          branch_service_id: "33000000-0000-4000-8000-000000000006",
          quantity: 2,
          execution_mode: "PARALLEL",
          schedule_group: 0,
        }],
      },
    };
    async function post() {
      const r = await fetch(
        `http://127.0.0.1:${server.addr.port}/booking-command`,
        {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(5000),
        },
      );
      return { status: r.status, body: await r.json() };
    }
    try {
      const first = await post();
      equal(first.status, 200, first.body.error?.message_key);
      deepEqual(await post(), first);
      const data = JSON.parse(first.body.next_action);
      equal(data.branch_timezone, "Africa/Cairo");
      ok(data.slots.length > 0);
      equal(data.slots[0].plan_kind, "SEQUENTIAL_ALTERNATIVE");
      ok(!("allocations" in data.slots[0]));
      const samples: number[] = [];
      for (let i = 0; i < 20; i++) {
        const start = performance.now();
        const sample = await post();
        equal(sample.status, 200);
        samples.push(performance.now() - start);
      }
      samples.sort((a, b) => a - b);
      console.log(
        `booking.preview loopback p95: ${
          samples[Math.ceil(samples.length * 0.95) - 1].toFixed(2)
        } ms (${samples.length} samples)`,
      );
    } finally {
      await server.shutdown();
      await sql.end();
    }
  },
});
