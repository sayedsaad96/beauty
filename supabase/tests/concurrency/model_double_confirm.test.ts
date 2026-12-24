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
  name: "AT-26 M6-10: a model cannot confirm two overlapping agreements",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    try {
      const f = await createCollaborationFixture(h, { signers: 2, models: 1 });
      for (let i = 0; i < iterations; i++) {
        // Separate castings avoid a shared casting lock; the active busy-slot
        // exclusion is the contested resource in this race.
        const first = await createReadyAgreement(h, f, {
          iteration: i,
          model: f.models[0],
          signer: f.signers[0],
          modelSlots: 2,
        });
        const second = await createReadyAgreement(h, f, {
          iteration: i,
          model: f.models[0],
          signer: f.signers[1],
          modelSlots: 2,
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
          equal(result.reason.code, "SLOT_UNAVAILABLE");
          return -1;
        }).filter((lane) => lane >= 0);
        equal(won.length, 1);
        await assertAgreementAtomicity(h, first, won[0] === 0);
        await assertAgreementAtomicity(h, second, won[0] === 1);
        const [state] = await h.admin`
          select count(*)::int as active from public.model_busy_slots
          where model_user_id=${f.models[0]}::uuid and status='ACTIVE'
            and period && tstzrange(${
          new Date(Date.UTC(2100, 0, 1 + i, 10)).toISOString()
        }::timestamptz,
              ${
          new Date(Date.UTC(2100, 0, 1 + i, 12)).toISOString()
        }::timestamptz,'[)')`;
        equal(state.active, 1);
      }
      console.log(
        `M6-10 model availability: ${iterations} double-confirm races passed`,
      );
    } finally {
      await h.close();
    }
  },
});
