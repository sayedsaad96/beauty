import { deepEqual, equal, ok } from "node:assert/strict";
import {
  bookingRequest,
  createFixture,
  createHarness,
  enabled,
  iterations,
  quote,
  race,
  request,
  run,
  slot,
} from "./_harness.ts";

Deno.test({
  name: "AT-13 expired-hold-during-confirmation",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    try {
      const f = await createFixture(h, 1, { deposit: true });
      const hash = await quote(h, f);
      for (let i = 0; i < iterations; i++) {
        const start = slot(i);
        const original = await run(
          h,
          0,
          f.clients[i * 2 % f.clients.length],
          "booking.request",
          bookingRequest(f, hash, start),
        );
        equal(original.state, "AWAITING_DEPOSIT");
        const id = String(original.entity_id);
        const release = Promise.withResolvers<void>();
        let blocker: PromiseLike<unknown> | undefined;
        let expires = "";
        const verify = request("booking.depositEvent", id, 1, {
          event: "VERIFIED_MANUALLY",
        });
        const entrants = [{
          actor: f.owner,
          scope: "booking.depositEvent",
          request: verify,
        }, {
          actor: f.clients[(i * 2 + 1) % f.clients.length],
          scope: "booking.request",
          request: bookingRequest(f, hash, start),
        }];
        let results;
        try {
          results = await race(h, entrants, {
            async onReady() {
              const locked = Promise.withResolvers<void>();
              const jitter =
                (crypto.getRandomValues(new Uint8Array(1))[0] % 40) / 1000;
              // Commit the fixture's shortened deadline before the contender locks the booking.
              expires = await h.admin.begin(async (tx) => {
                const [row] = await tx`
                  update public.service_bookings set deposit_hold_expires_at =
                    clock_timestamp() + make_interval(secs => ${0.4 + jitter})
                  where id = ${id}::uuid returning deposit_hold_expires_at::text as deadline
                `;
                await tx`update public.resource_reservations set hold_expires_at=${row.deadline}::timestamptz
                  where source_type='BOOKING_ALLOCATION' and source_id=${id}::uuid and reservation_kind='TEMP_HOLD'`;
                return String(row.deadline);
              });
              blocker = h.admin.begin(async (tx) => {
                await tx`select id from public.resources where id=any(${f.resources}::uuid[]) order by id for update`;
                locked.resolve();
                await release.promise;
              }).catch((error: unknown) => {
                locked.reject(error);
                throw error;
              });
              Promise.resolve(blocker).catch(() => {});
              await locked.promise;
            },
            async onRelease(pids) {
              try {
                for (;;) {
                  const [state] = await h.admin`
                    select clock_timestamp() < ${expires}::timestamptz as live,
                      (select count(*)::int from pg_stat_activity
                       where pid=any(${pids}::int[]) and wait_event_type='Lock') as waiting
                  `;
                  ok(
                    state.live,
                    "both contenders reach the resource lock before the hold expires",
                  );
                  if (state.waiting === pids.length) break;
                  await new Promise((resolve) => setTimeout(resolve, 4));
                }
                await h
                  .admin`select pg_sleep(greatest(0, extract(epoch from ${expires}::timestamptz - clock_timestamp())) + 0.005)`;
              } finally {
                release.resolve();
                await blocker;
              }
            },
          });
        } finally {
          release.resolve();
          await blocker;
        }
        const [late, next] = results.map((result) => {
          if (result.status === "rejected") throw result.reason;
          return result.value;
        });
        equal((late.error as { code: string }).code, "HOLD_EXPIRED");
        equal(late.next_action, "REBOOK_OR_REFUND");
        equal(next.state, "AWAITING_DEPOSIT");
        const [state] = await h.admin`
          select b.booking_status, d.deposit_status,
            (select count(*)::int from public.resource_reservations r where r.source_id=b.id and r.reservation_status='ACTIVE') as old_active,
            (select count(*)::int from public.resource_reservations r where r.source_id=b.id and r.reservation_status='EXPIRED') as expired,
            (select count(*)::int from public.resource_reservations r where r.branch_id=b.branch_id and r.start_at=${start}::timestamptz
              and r.reservation_status='ACTIVE') as active_at_slot,
            (select count(*)::int from public.resource_reservations r where r.source_id=${
          String(next.entity_id)
        }::uuid
              and r.reservation_kind='TEMP_HOLD' and r.reservation_status='ACTIVE') as replacement
          from public.service_bookings b join public.booking_deposits d on d.booking_id=b.id where b.id=${id}::uuid
        `;
        deepEqual({ ...state }, {
          booking_status: "EXPIRED",
          deposit_status: "VERIFIED_MANUALLY",
          old_active: 0,
          expired: f.resources.length,
          active_at_slot: f.resources.length,
          replacement: f.resources.length,
        });
      }
      console.log(
        `AT-13: ${iterations} holds expired during a lock wait with no double allocation`,
      );
    } finally {
      await h.close();
    }
  },
});
