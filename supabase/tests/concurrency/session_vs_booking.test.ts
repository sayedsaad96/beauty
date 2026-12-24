import { equal, ok } from "node:assert/strict";
import { CommandError } from "../../functions/_shared/errors.ts";
import {
  bookingRequest,
  createHarness,
  enabled,
  iterations,
  quote,
  race,
} from "./_harness.ts";
import {
  assertAgreementAtomicity,
  collabSlot,
  confirmRequest,
  createCollaborationFixture,
  createReadyAgreement,
} from "./m6_10_harness.ts";

Deno.test({
  name:
    "AT-10 M6-10: session resource and client booking cannot double reserve a studio",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    try {
      const f = await createCollaborationFixture(h, { signers: 1, models: 1 });
      const hash = await quote(h, f);
      let agreementWins = 0;
      let bookingWins = 0;
      for (let i = 0; i < iterations; i++) {
        const client = f.clients[i % f.clients.length];
        const agreement = await createReadyAgreement(h, f, {
          iteration: i,
          model: f.models[0],
          signer: f.signers[0],
          modelSlots: 1,
          resource: f.resources[0],
        });
        const settled = await race(h, [
          {
            actor: agreement.signer,
            scope: "collaboration.confirmAgreement",
            request: confirmRequest(agreement),
          },
          {
            actor: client,
            scope: "booking.request",
            request: bookingRequest(f, hash, collabSlot(i)),
          },
        ]);
        let agreementWon = false;
        let bookingId: string | null = null;
        for (const result of settled) {
          if (result.status === "fulfilled") {
            if (result.value.entity_id === agreement.agreement) {
              agreementWon = true;
            } else {
              equal(result.value.state, "CONFIRMED");
              bookingId = String(result.value.entity_id);
            }
          } else {
            ok(result.reason instanceof CommandError);
            equal(result.reason.code, "SLOT_UNAVAILABLE");
          }
        }
        equal(Number(agreementWon) + Number(bookingId !== null), 1);
        agreementWins += Number(agreementWon);
        bookingWins += Number(bookingId !== null);
        await assertAgreementAtomicity(h, agreement, agreementWon);
        const [state] = await h.admin`
          select count(*)::int as active, count(distinct source_id)::int as sources,
            count(*) filter (where source_type='SESSION_REQUIREMENT')::int as session_rows,
            count(*) filter (where source_type='BOOKING_ALLOCATION')::int as booking_rows,
            (select count(*)::int from public.service_bookings b where b.client_user_id=${client}::uuid
              and b.scheduled_start_at=${
          collabSlot(i)
        }::timestamptz) as bookings,
            (select count(*)::int from public.booking_item_allocations a join public.booking_items bi on bi.id=a.booking_item_id
              join public.service_bookings b on b.id=bi.booking_id where b.client_user_id=${client}::uuid
                and b.scheduled_start_at=${
          collabSlot(i)
        }::timestamptz) as allocations,
            (select count(*)::int from public.resource_reservations r where r.source_type='BOOKING_ALLOCATION'
              and r.reservation_status='ACTIVE' and r.resource_id=any(${f.resources}::uuid[])
              and r.start_at=${collabSlot(i)}::timestamptz) as all_booking_rows
          from public.resource_reservations where resource_id=${
          f.resources[0]
        }::uuid
            and reservation_status='ACTIVE' and start_at=${
          collabSlot(i)
        }::timestamptz`;
        equal(state.active, 1);
        equal(state.sources, 1);
        equal(state.session_rows, agreementWon ? 1 : 0);
        equal(state.booking_rows, agreementWon ? 0 : 1);
        equal(state.bookings, agreementWon ? 0 : 1);
        equal(state.allocations, agreementWon ? 0 : f.resources.length);
        equal(state.all_booking_rows, agreementWon ? 0 : f.resources.length);
      }
      ok(
        agreementWins > 0 && bookingWins > 0,
        "both resource contenders must win across trials",
      );
      console.log(
        `M6-10 session vs booking: ${iterations} resource races passed`,
      );
    } finally {
      await h.close();
    }
  },
});
