import { deepEqual, equal, ok, rejects } from "node:assert/strict";
import { CommandError } from "../../functions/_shared/errors.ts";
import {
  bookingRequest,
  createFixture,
  createHarness,
  enabled,
  invoke,
  iterations,
  quote,
  race,
  request,
  run,
  slot,
} from "./_harness.ts";

Deno.test({
  name: "AT-12 first-confirmation-wins",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    try {
      const f = await createFixture(h, 1, { requiresApproval: true });
      const hash = await quote(h, f);
      const [connection] = await h.edge[0]`select pg_backend_pid() as pid`;
      const missingContext = async () => {
        await rejects(
          () =>
            h.edge[0].begin((tx) =>
              invoke(tx, "booking.request", bookingRequest(f, hash, slot(0)))
            ),
          { code: "P0001", detail: "UNAUTHENTICATED" },
        );
      };
      await missingContext();
      for (let i = 0; i < iterations; i++) {
        const start = slot(i);
        const bookings = await Promise.all(
          [0, 1].map((lane) =>
            run(
              h,
              lane,
              f.clients[(i * 2 + lane) % f.clients.length],
              "booking.request",
              bookingRequest(f, hash, start),
            )
          ),
        );
        bookings.forEach((reply) => equal(reply.state, "REQUESTED"));
        const ids = bookings.map((reply) => String(reply.entity_id));
        const entrants = [f.owner, f.manager].map((actor, lane) => ({
          actor,
          scope: "booking.confirm",
          request: request("booking.confirm", ids[lane], 1, {}),
        }));
        const results = (await race(h, entrants)).map((result) => {
          if (result.status === "rejected") throw result.reason;
          return result.value;
        });
        const winner = results.findIndex((reply) =>
          reply.state === "CONFIRMED"
        );
        ok(winner >= 0);
        const [failed, won] = [1 - winner, winner];
        equal(
          (results[failed].error as { code: string }).code,
          "SLOT_UNAVAILABLE",
        );
        const rows = await h.admin`
          select b.id, b.booking_status, b.version, count(r.id)::int as active
          from public.service_bookings b left join public.resource_reservations r
            on r.source_id = b.id and r.reservation_status = 'ACTIVE'
          where b.id = any(${ids}::uuid[]) group by b.id
        `;
        for (const row of rows) {
          const confirmed = row.id === ids[won];
          deepEqual(
            [row.booking_status, row.version, row.active],
            confirmed
              ? ["CONFIRMED", 2, f.resources.length]
              : ["REQUESTED", 1, 0],
          );
        }
        equal(rows.length, 2);
        if (i === 0) {
          await missingContext();
          deepEqual(
            await run(
              h,
              won,
              entrants[won].actor,
              "booking.confirm",
              entrants[won].request,
            ),
            results[won],
          );
          await rejects(
            () =>
              run(
                h,
                0,
                f.manager,
                "booking.confirm",
                request("booking.confirm", ids[won], 1, {}),
              ),
            (error: unknown) =>
              error instanceof CommandError &&
              error.code === "VERSION_CONFLICT",
          );
          await missingContext();
          const [reused] = await h.edge[0]`select pg_backend_pid() as pid`;
          equal(reused.pid, connection.pid);
        }
      }
      console.log(`AT-12: ${iterations} first-confirmation races passed`);
    } finally {
      await h.close();
    }
  },
});
