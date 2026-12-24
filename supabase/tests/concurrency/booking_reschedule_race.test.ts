import { equal, ok } from "node:assert/strict";
import { CommandError } from "../../functions/_shared/errors.ts";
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
  name: "AT-14 reschedule-preserves-old-slot-on-failure",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    let moves = 0;
    try {
      const f = await createFixture(h, 1);
      const hash = await quote(h, f);
      for (let i = 0; i < iterations; i++) {
        const original = slot(i);
        const target = slot(i, 180);
        const client = f.clients[i * 2 % f.clients.length];
        const nextClient = f.clients[(i * 2 + 1) % f.clients.length];
        const booking = await run(
          h,
          0,
          client,
          "booking.request",
          bookingRequest(f, hash, original),
        );
        equal(booking.state, "CONFIRMED");
        const id = String(booking.entity_id);
        const bias = 12 + (crypto.getRandomValues(new Uint8Array(1))[0] % 9);
        const [move, created] = await race(h, [{
          actor: f.owner,
          scope: "booking.reschedule",
          delayMs: i % 2 ? bias : undefined,
          request: request("booking.reschedule", id, 1, {
            start_at_utc: target,
          }),
        }, {
          actor: nextClient,
          scope: "booking.request",
          delayMs: i % 2 ? undefined : bias,
          request: bookingRequest(f, hash, target),
        }]);
        if (move.status === "rejected") throw move.reason;
        const moved = move.value.state === "CONFIRMED";
        if (moved) {
          moves++;
          ok(
            created.status === "rejected" &&
              created.reason instanceof CommandError,
          );
          equal(created.reason.code, "SLOT_UNAVAILABLE");
        } else {
          equal(
            (move.value.error as { code: string }).code,
            "SLOT_UNAVAILABLE",
          );
          ok(created.status === "fulfilled");
          equal(created.value.state, "CONFIRMED");
        }
        const [check] = await h.admin`
          select b.version,
            b.scheduled_start_at = ${
          moved ? target : original
        }::timestamptz as scheduled,
            (select count(*)::int from public.resource_reservations r where r.source_id=b.id
              and r.start_at=${original}::timestamptz and r.reservation_status=${
          moved ? "RELEASED" : "ACTIVE"
        }::public.reservation_status) as old_rows,
            (select count(*)::int from public.resource_reservations r where r.branch_id=b.branch_id
              and r.start_at=${target}::timestamptz and r.reservation_status='ACTIVE'
              and r.source_id=${
          moved
            ? id
            : created.status === "fulfilled"
            ? String(created.value.entity_id)
            : id
        }::uuid) as new_rows,
            (select count(*)::int from public.resource_reservations r where r.branch_id=b.branch_id
              and r.start_at=${target}::timestamptz and r.reservation_status='ACTIVE') as total_at_target
          from public.service_bookings b where b.id=${id}::uuid
        `;
        equal(check.version, moved ? 2 : 1);
        ok(check.scheduled);
        equal(check.old_rows, f.resources.length);
        equal(check.new_rows, f.resources.length);
        equal(check.total_at_target, f.resources.length);
      }
      ok(
        moves > 0 && moves < iterations,
        "both contenders should win across the trials",
      );
      console.log(
        `AT-14: ${iterations} races, ${moves} moves won and ${
          iterations - moves
        } kept their original slots`,
      );
    } finally {
      await h.close();
    }
  },
});
