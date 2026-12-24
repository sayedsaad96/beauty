import { equal, ok } from "node:assert/strict";
import { runCommandTransaction } from "../../functions/_shared/db.ts";
import { CommandError } from "../../functions/_shared/errors.ts";
import { createHarness, enabled, iterations, request } from "./_harness.ts";

Deno.test({
  name: "AT-60 M9-09 concurrent overlapping grants admit one issue per window",
  ignore: !enabled,
  async fn() {
    const h = await createHarness();
    try {
      const staff = crypto.randomUUID();
      const beneficiary = crypto.randomUUID();
      const brand = crypto.randomUUID();
      const bundle = crypto.randomUUID();
      await h.admin`insert into auth.users(id) values (${staff}::uuid),(${beneficiary}::uuid)`;
      await h.admin`insert into public.admin_staff_memberships(user_id,staff_role) values (${staff}::uuid,'OWNER_SUPERADMIN')`;
      await h.admin`insert into public.brands(id,brand_type,name,slug,brand_status)
        values (${brand}::uuid,'BEAUTY_CENTER','Concurrency test',${"grant-" + brand.slice(0, 8)},'PUBLISHED')`;
      await h.admin`insert into public.brand_memberships(brand_id,user_id,member_role,status)
        values (${brand}::uuid,${beneficiary}::uuid,'OWNER','ACTIVE')`;
      await h.admin`insert into public.benefit_bundles(id,code,version,status,limits,approved_at)
        values (${bundle}::uuid,'PRO',909,'APPROVED',
          '{"portfolio_published_max":60,"branches_max":5,"managers_max":5,"castings_published_per_month":10,"insights_level":"EXTENDED_90D"}',
          now())`;
      for (let i = 0; i < iterations; i++) {
        const starts = new Date(Date.UTC(2100, 0, 1 + i * 2)).toISOString();
        const expires = new Date(Date.UTC(2100, 0, 2 + i * 2)).toISOString();
        const gate = Promise.withResolvers<void>();
        const ready = [Promise.withResolvers<void>(), Promise.withResolvers<void>()];
        const attempts = ready.map((lane, index) => {
          const body = request("admin.grantPromo", brand, null, {
            benefit_bundle_id: bundle, bundle_version: 909, starts_at: starts, expires_at: expires,
            reason_text: "Synthetic concurrent approval",
          });
          return runCommandTransaction(h.edge[index], {
            principal: { kind: "authenticated", actorId: staff, aal: "aal2", verifiedMfaTime: new Date().toISOString() },
            scope: body.command,
          }, async (tx) => {
            lane.resolve();
            await gate.promise;
            const [row] = await tx<{ result: { state: string } }[]>`
              select command.admin_grant_promo(${JSON.stringify(body)}::text::jsonb) as result`;
            return row.result;
          }, 15000).catch((error) => {
            lane.reject(error);
            gate.resolve();
            throw error;
          });
        });
        const settled = Promise.allSettled(attempts);
        const readiness = await Promise.allSettled(ready.map((lane) => lane.promise));
        gate.resolve();
        const results = await settled;
        ok(readiness.every((result) => result.status === "fulfilled"));
        const winners = results.filter((result) => result.status === "fulfilled" && result.value.state === "ACTIVE");
        equal(winners.length, 1);
        const losing = results.find((result) => result.status === "rejected");
        ok(losing?.reason instanceof CommandError);
        equal(losing.reason.code, "GRANT_OVERLAP");
        const [count] = await h.admin<{ total: number }[]>`
          select count(*)::int as total from public.promotion_grants
          where target_id=${brand}::uuid and starts_at=${starts}::timestamptz and grant_status='ACTIVE'`;
        equal(count.total, 1);
      }
      console.log(`AT-60 Pro grants: ${iterations} overlapping-issue races passed`);
    } finally {
      await h.close();
    }
  },
});
