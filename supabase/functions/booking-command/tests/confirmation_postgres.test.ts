import { deepEqual, equal, ok } from "node:assert/strict";
import postgres from "npm:postgres@4.2.0";
import type { Authenticate } from "../../_shared/auth.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBookingCommandCaller } from "../db.ts";
import { createBookingCommandHandler } from "../handler.ts";

function env(name: string): string | undefined {
  return Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
}

const edgeUrl = env("TEST_EDGE_COMMAND_DB_URL");
const fixtureUrl = env("TEST_RESERVATION_DB_URL");
const branch = "33000000-0000-4000-8000-000000000002";
const service = "36000000-0000-4000-8000-000000000031";
const depositService = "36000000-0000-4000-8000-000000000032";
const actors = new Map([
  ["client", "35000000-0000-4000-8000-000000000001"],
  ["owner", "35000000-0000-4000-8000-000000000002"],
  ["manager", "35000000-0000-4000-8000-000000000003"],
  ["scheduler", "36000000-0000-4000-8000-000000000004"],
]);

Deno.test({
  name:
    "AT-12: first HTTP confirmation wins, rejection and expiry persist, and deposit creates a hold",
  ignore: !edgeUrl || !fixtureUrl,
  async fn() {
    const fixture = new URL(fixtureUrl!);
    if (
      !["127.0.0.1", "localhost", "[::1]"].includes(fixture.hostname) ||
      new URL(edgeUrl!).host !== fixture.host
    ) {
      throw new Error(
        "The confirmation test requires both roles on one disposable loopback database",
      );
    }
    const admin = postgres(fixture.href, {
      ssl: false,
      max: 2,
      prepare: false,
    });
    const firstSql = connectCommandDatabase(edgeUrl!);
    const secondSql = connectCommandDatabase(edgeUrl!);
    const authenticate: Authenticate = (request) => {
      const actorId = actors.get(
        request.headers.get("authorization")?.slice(7) ?? "",
      );
      return Promise.resolve(
        actorId
          ? { kind: "authenticated", actorId, aal: "aal1" }
          : { kind: "anonymous" },
      );
    };
    const shared = { authenticate, allowedOrigins: [], log: () => {} };
    const firstHandler = createBookingCommandHandler({
      ...shared,
      callCommand: createBookingCommandCaller(firstSql),
    });
    const secondHandler = createBookingCommandHandler({
      ...shared,
      callCommand: createBookingCommandCaller(secondSql),
    });
    const server = Deno.serve(
      { hostname: "127.0.0.1", port: 0, onListen: () => {} },
      (request) =>
        (new URL(request.url).pathname.endsWith("/second")
          ? secondHandler
          : firstHandler)(request),
    );

    function request(
      command: string,
      payload: object,
      aggregate_id: string | null = null,
      expected_version: number | null = null,
    ) {
      return {
        command,
        payload,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
        aggregate_id,
        expected_version,
      };
    }
    async function post(
      body: ReturnType<typeof request>,
      actor?: string,
      concurrent = false,
    ) {
      const response = await fetch(
        `http://127.0.0.1:${server.addr.port}/booking-command${
          concurrent ? "/second" : ""
        }`,
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            ...(actor ? { authorization: `Bearer ${actor}` } : {}),
          },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(8000),
        },
      );
      return { status: response.status, body: await response.json() };
    }
    async function selection(branch_service_id: string, date: string) {
      const payload = {
        branch_id: branch,
        location_mode: "IN_BRANCH",
        items: [
          {
            branch_service_id,
            quantity: 1,
            execution_mode: "SEQUENTIAL",
            schedule_group: 0,
          },
        ],
      };
      const preview = await post(
        request("booking.preview", { ...payload, date }),
      );
      equal(preview.status, 200, preview.body.error?.message_key);
      const { slots, quote } = JSON.parse(preview.body.next_action);
      ok(slots.length);
      const { start_at_utc, plan_kind } = slots[0];
      return {
        ...payload,
        start_at_utc,
        plan_kind,
        quote_hash: quote.quote_hash,
      };
    }
    async function submit(payload: Awaited<ReturnType<typeof selection>>) {
      const response = await post(
        request("booking.request", payload),
        "client",
      );
      equal(response.status, 200, response.body.error?.message_key);
      equal(response.body.state, "REQUESTED");
      return response.body.entity_id as string;
    }

    try {
      const slot = await selection(service, "2100-06-01");
      const a = await submit(slot);
      const b = await submit(slot);
      equal(
        (await post(request("booking.confirm", {}, a, 1), "manager")).status,
        403,
      );
      const candidates = [
        request("booking.confirm", {}, a, 1),
        request("booking.confirm", {}, b, 1),
      ];
      const responses = await Promise.all([
        post(candidates[0], "owner"),
        post(candidates[1], "scheduler", true),
      ]);
      deepEqual(responses.map((response) => response.status).sort(), [
        200,
        409,
      ]);
      const winner = responses[0].status === 200 ? 0 : 1;
      equal(responses[winner].body.state, "CONFIRMED");
      equal(responses[1 - winner].body.error.code, "SLOT_UNAVAILABLE");
      const { slots: alternatives } = JSON.parse(
        responses[1 - winner].body.next_action,
      );
      ok(alternatives.length > 0 && alternatives.length <= 5);
      ok(alternatives.every((option: object) => !("allocations" in option)));
      deepEqual(
        await post(
          { ...candidates[winner], request_id: crypto.randomUUID() },
          winner === 0 ? "owner" : "scheduler",
        ),
        responses[winner],
      );
      const other = candidates[1 - winner].aggregate_id!;
      const [remaining] = await admin<{ status: string; held: number }[]>`
        select b.booking_status as status, (select count(*)::int from public.resource_reservations r
          where r.source_id=b.id and r.reservation_status='ACTIVE') as held
        from public.service_bookings b where b.id=${other}::uuid
      `;
      deepEqual(remaining, { status: "REQUESTED", held: 0 });

      const rejected = await post(
        request("booking.reject", { reason_code: "UNAVAILABLE" }, other, 1),
        "owner",
      );
      equal(rejected.status, 200, rejected.body.error?.message_key);
      equal(rejected.body.state, "REJECTED");

      const deposit = await submit(
        await selection(depositService, "2100-06-02"),
      );
      const approved = await post(
        request("booking.confirm", {}, deposit, 1),
        "owner",
      );
      equal(approved.status, 200, approved.body.error?.message_key);
      equal(approved.body.state, "AWAITING_DEPOSIT");
      const [hold] = await admin<{ kind: string; pending: boolean }[]>`
        select reservation_kind as kind, hold_expires_at>clock_timestamp() as pending
        from public.resource_reservations where source_id=${deposit}::uuid and reservation_status='ACTIVE'
      `;
      deepEqual(hold, { kind: "TEMP_HOLD", pending: true });

      const expiring = await submit(await selection(service, "2100-06-03"));
      await admin`update public.service_bookings set request_expires_at=clock_timestamp()+interval '3 seconds' where id=${expiring}::uuid`;
      const check = request("booking.confirm", {}, expiring, 1);
      const locked = Promise.withResolvers<void>();
      const release = Promise.withResolvers<void>();
      const blocker = admin.begin(async (tx) => {
        await tx`select id from public.resources where id='33000000-0000-4000-8000-000000000007' for update`;
        locked.resolve();
        await release.promise;
      }).catch((error: unknown) => {
        locked.reject(error);
        return error;
      });
      let confirmation: ReturnType<typeof post>;
      try {
        await locked.promise;
        confirmation = post(check, "owner");
        let waiting = false;
        for (let count = 0; count < 100 && !waiting; count++) {
          const [row] = await admin<{ waiting: boolean }[]>`
            select exists(select 1 from pg_stat_activity where usename='edge_command'
              and wait_event_type='Lock' and query like '%command.booking_confirm(%') as waiting
          `;
          waiting = row.waiting;
          if (!waiting) await new Promise((resolve) => setTimeout(resolve, 20));
        }
        ok(waiting, "confirmation waits on the resource lock before expiry");
        const [open] = await admin<
          { unexpired: boolean }[]
        >`select request_expires_at>clock_timestamp() as unexpired
          from public.service_bookings where id=${expiring}::uuid`;
        ok(open.unexpired);
        await admin`select pg_sleep(greatest(0,extract(epoch from (request_expires_at-clock_timestamp())))::double precision + 0.05)
          from public.service_bookings where id=${expiring}::uuid`;
      } finally {
        release.resolve();
      }
      equal(await blocker, undefined);
      const expired = await confirmation;
      equal(expired.status, 409);
      equal(expired.body.error.message_key, "REQUEST_EXPIRED");
      deepEqual(
        await post({ ...check, request_id: crypto.randomUUID() }, "owner"),
        expired,
      );
      const [final] = await admin<{ status: string; held: number }[]>`
        select b.booking_status as status, (select count(*)::int from public.resource_reservations r
          where r.source_id=b.id and r.reservation_status='ACTIVE') as held
        from public.service_bookings b where b.id=${expiring}::uuid
      `;
      deepEqual(final, { status: "EXPIRED", held: 0 });
    } finally {
      await server.shutdown();
      await Promise.all([firstSql.end(), secondSql.end(), admin.end()]);
    }
  },
});
