import { deepEqual, equal, ok } from "node:assert/strict";
import postgres from "npm:postgres@4.2.0";
import {
  connectCommandDatabase,
  runCommandTransaction,
} from "../../_shared/db.ts";
import { createJobStore } from "../db.ts";
import type { OutboxEvent } from "../dispatch.ts";
import { createJobsHandler } from "../handler.ts";

function env(name: string) {
  return Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
}

const adminUrl = env("TEST_JOBS_ADMIN_DB_URL");
const edgeUrl = env("TEST_EDGE_COMMAND_DB_URL");

Deno.test({
  name: "AT-44 concurrent job workers skip locked claims and fence redelivery",
  ignore: !adminUrl || !edgeUrl,
  async fn() {
    const adminEndpoint = new URL(adminUrl!);
    const edgeEndpoint = new URL(edgeUrl!);
    if (
      !["127.0.0.1", "::1", "[::1]", "localhost"].includes(
        adminEndpoint.hostname,
      ) ||
      adminEndpoint.host !== edgeEndpoint.host ||
      adminEndpoint.pathname !== edgeEndpoint.pathname
    ) {
      throw new Error("Jobs test requires a disposable loopback database");
    }
    const admin = postgres(adminEndpoint.href, { max: 1, ssl: false });
    const first = connectCommandDatabase(edgeEndpoint.href);
    const second = connectCommandDatabase(edgeEndpoint.href);
    const store = createJobStore(second);
    const claimed = Promise.withResolvers<OutboxEvent[]>();
    const finish = Promise.withResolvers<void>();
    let transaction: Promise<unknown> | undefined;
    try {
      await admin`insert into private.outbox_events(event_type,aggregate_type,aggregate_id,payload)
        select 'jobs.local.test','fixture',gen_random_uuid(),'{}'::jsonb from generate_series(1,75)`;
      transaction = runCommandTransaction(first, {
        scope: "jobs.dispatch",
        principal: { kind: "system_job", job: "jobs.dispatch" },
      }, async (tx) => {
        const [row] = await tx<
          { result: OutboxEvent[] }[]
        >`select command.claim_outbox_batch() as result`;
        claimed.resolve(row.result);
        await finish.promise;
      }).catch((error: unknown) => {
        claimed.reject(error);
        throw error;
      });
      transaction.catch(() => {});
      const firstBatch = await claimed.promise;
      const secondBatch = await store.claim();
      equal(firstBatch.length, 50);
      equal(secondBatch.length, 25);
      equal(
        new Set([...firstBatch, ...secondBatch].map((row) => row.id)).size,
        75,
      );
      finish.resolve();
      await transaction;

      const event = firstBatch[0];
      const [deadline] = await admin`
        update private.outbox_events set lease_expires_at=clock_timestamp()+interval '2 seconds'
        where id=${event.id}::uuid returning lease_expires_at::text as expires
      `;
      let waitingAck: Promise<boolean> | undefined;
      await admin.begin(async (tx) => {
        await tx`select id from private.outbox_events where id=${event.id}::uuid for update`;
        waitingAck = store.complete(event);
        waitingAck.catch(() => {});
        for (;;) {
          await tx`select pg_stat_clear_snapshot()`;
          const [state] = await tx`
            select clock_timestamp()<${deadline.expires}::timestamptz as live,
              exists(select 1 from pg_stat_activity where usename='edge_command'
                and wait_event_type='Lock' and query like '%command.deliver_outbox_event%') as waiting
          `;
          ok(
            state.live,
            "the acknowledgement reaches the lock while the lease is live",
          );
          if (state.waiting) break;
          await new Promise((resolve) => setTimeout(resolve, 10));
        }
        await tx`select pg_sleep(greatest(0,extract(epoch from ${deadline.expires}::timestamptz-clock_timestamp()))+0.01)`;
      });
      equal(await waitingAck, false);
      equal(await store.complete(event), false);
      const secret = "b".repeat(64);
      const delivered = new Set<string>();
      const app = createJobsHandler(
        store,
        secret,
        new Map([["jobs.local.test", (row) => {
          ok(row.claim_token !== event.claim_token);
          equal(row.attempts, 2);
          delivered.add(row.id);
        }]]),
        () => {},
      );
      const call = () =>
        app(
          new Request("http://localhost/jobs-dispatch", {
            method: "POST",
            headers: {
              authorization: `Bearer ${secret}`,
              "x-beauty-job": "outbox",
            },
          }),
        );
      deepEqual(await (await call()).json(), {
        claimed: 1,
        completed: 1,
        failed: 0,
        stale: 0,
      });
      deepEqual(await (await call()).json(), {
        claimed: 0,
        completed: 0,
        failed: 0,
        stale: 0,
      });
      deepEqual([...delivered], [event.id]);
      const sweep = await store.sweep();
      equal(typeof sweep.notification_reminders, "number");
    } finally {
      finish.resolve();
      await transaction?.catch(() => {});
      await Promise.all([admin.end(), first.end(), second.end()]);
    }
  },
});
