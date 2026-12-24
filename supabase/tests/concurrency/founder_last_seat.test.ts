import { equal, ok } from "node:assert/strict";
import { runCommandTransaction } from "../../functions/_shared/db.ts";
import { createHarness, enabled, iterations, race, request, run } from "./_harness.ts";

Deno.test({
  name: "AT-59 M9-08: exactly one verified claimant gets the last seat",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    try {
      const owner = crypto.randomUUID();
      const first = crypto.randomUUID();
      const second = crypto.randomUUID();
      const batch = crypto.randomUUID();
      await h.admin`insert into auth.users(id,phone,phone_confirmed_at) values
        (${owner}::uuid,'+12025559901',now()),(${first}::uuid,'+12025559902',now()),(${second}::uuid,'+12025559903',now())`;
      await h.admin`insert into public.admin_staff_memberships(user_id,staff_role) values (${owner}::uuid,'OWNER_SUPERADMIN')`;
      for (let i = 0; i < iterations; i++) {
        const issueRequest = request("admin.issueFounderInvite", null, null, {
          seat_limit: 1,
          expires_at: "2100-01-01T00:00:00Z",
          invitation_batch_id: batch,
          target_role: "MODEL",
        });
        const issued = await runCommandTransaction(h.edge[2], {
          principal: { kind: "authenticated", actorId: owner, aal: "aal2", verifiedMfaTime: new Date().toISOString() },
          scope: issueRequest.command,
        }, async (tx) => {
          const [row] = await tx<{ result: { entity_id: string; next_action: string } }[]>`
            select command.admin_issue_founder_invite(${JSON.stringify(issueRequest)}::text::jsonb) as result`;
          return row.result;
        });
        const { code } = JSON.parse(issued.next_action) as { code: string };
        const claimRequest = () => request("founder.claimInvite", null, null, { code, target_role: "MODEL" });
        const entrants = [first, second].map((actor) => ({ actor, scope: "founder.claimInvite", request: claimRequest() }));
        const results = await race(h, entrants);
        const receipts = results.map((result) => {
          if (result.status === "rejected") throw result.reason;
          return result.value;
        });
        const winner = receipts.findIndex((receipt) => receipt.state === "CLAIMED");
        ok(winner >= 0);
        equal((receipts[1 - winner].error as { code: string }).code, "SLOT_UNAVAILABLE");
        const replay = await run(h, winner, entrants[winner].actor, "founder.claimInvite", claimRequest());
        equal(replay.entity_id, receipts[winner].entity_id);
        const [counter] = await h.admin<{ seats: number; rows: number; status: string }[]>`
          select i.seats_claimed as seats,i.invite_status::text as status,
            (select count(*)::int from public.campaign_invite_claims c where c.invite_id=i.id) as rows
          from public.campaign_invites i where i.id=${issued.entity_id}::uuid`;
        equal(counter.seats, 1);
        equal(counter.rows, 1);
        equal(counter.status, "EXHAUSTED");
      }
      console.log(`AT-59 founder invitations: ${iterations} last-seat races and claimant replays passed`);
    } finally {
      await h.close();
    }
  },
});
