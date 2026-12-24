import { equal, ok } from "node:assert/strict";
import { CommandError } from "../../functions/_shared/errors.ts";
import { createHarness, enabled, iterations, race } from "./_harness.ts";
import {
  assertAgreementAtomicity,
  confirmRequest,
  createCollaborationFixture,
  createReadyAgreement,
} from "./m6_10_harness.ts";

Deno.test({
  name:
    "AT-26 M6-10: competing confirmations for the final casting seat are atomic",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    try {
      const f = await createCollaborationFixture(h, { signers: 2, models: 2 });
      for (let i = 0; i < iterations; i++) {
        const first = await createReadyAgreement(h, f, {
          iteration: i,
          model: f.models[0],
          signer: f.signers[0],
          modelSlots: 1,
        });
        const second = await createReadyAgreement(h, f, {
          iteration: i,
          model: f.models[1],
          signer: f.signers[1],
          casting: first.casting,
          session: first.session,
        });
        const settled = await race(h, [
          {
            actor: first.signer,
            scope: "collaboration.confirmAgreement",
            request: confirmRequest(first),
          },
          {
            actor: second.signer,
            scope: "collaboration.confirmAgreement",
            request: confirmRequest(second),
          },
        ]);
        const won = settled.map((result, lane) => {
          if (result.status === "fulfilled") {
            equal(result.value.state, "CONFIRMED");
            return lane;
          }
          ok(result.reason instanceof CommandError);
          equal(result.reason.code, "CASTING_FULL");
          return -1;
        }).filter((lane) => lane >= 0);
        equal(won.length, 1);
        const winner = won[0];
        await assertAgreementAtomicity(h, first, winner === 0);
        await assertAgreementAtomicity(h, second, winner === 1);
        const [state] = await h.admin`
          select command._casting_occupied_seats(${first.casting}::uuid) as seats,
            (select count(*)::int from public.model_busy_slots b join public.collaboration_agreements a on a.id=b.agreement_id
              where a.casting_id=${first.casting}::uuid and b.status='ACTIVE') as busy`;
        equal(state.seats, 1);
        equal(state.busy, 1);
      }
      console.log(`M6-10 casting seats: ${iterations} last-seat races passed`);
    } finally {
      await h.close();
    }
  },
});
