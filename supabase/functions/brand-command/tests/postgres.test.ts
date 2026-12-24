import { deepEqual, equal } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBrandCommandCaller } from "../db.ts";
import { createBrandCommandHandler } from "../handler.ts";

const dbEnv = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl = Deno.permissions.querySync({ name: "env", variable: dbEnv })
    .state === "granted"
  ? Deno.env.get(dbEnv)
  : undefined;
const ownerId = "20500000-0000-4000-8000-000000000001";
const otherId = "20500000-0000-4000-8000-000000000002";
const categoryId = "20500000-0000-4000-8000-000000000020";

Deno.test({
  name:
    "AT-05/AT-06: brand, team and catalog HTTP commands preserve scope and replay through PostgreSQL",
  ignore: !databaseUrl,
  async fn() {
    const sql = connectCommandDatabase(databaseUrl!);
    const handle = createBrandCommandHandler({
      authenticate: (request) => {
        const bearer = request.headers.get("authorization");
        if (!bearer) return Promise.resolve({ kind: "anonymous" });
        return Promise.resolve({
          kind: "authenticated",
          actorId: bearer === "Bearer owner" ? ownerId : otherId,
          aal: "aal1",
        });
      },
      callCommand: createBrandCommandCaller(sql, "https://beauty-test.invalid"),
      allowedOrigins: [],
      log: () => {},
    });
    const server = Deno.serve({
      hostname: "127.0.0.1",
      port: 0,
      onListen: () => {},
    }, handle);

    function command(
      name: string,
      payload: Record<string, unknown>,
      id: string | null = null,
      version: number | null = null,
    ) {
      return {
        command: name,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
        aggregate_id: id,
        expected_version: version,
        payload,
      };
    }

    async function post(body: ReturnType<typeof command>, bearer = "owner") {
      const response = await fetch(`http://127.0.0.1:${server.addr.port}`, {
        method: "POST",
        headers: {
          "content-type": "application/json",
          authorization: `Bearer ${bearer}`,
        },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(6000),
      });
      return { status: response.status, body: await response.json() };
    }

    try {
      const create = command("brand.create", {
        brand_type: "BEAUTY_CENTER",
        name: "Local Brand",
        slug: "local-brand-http",
      });
      const created = await post(create);
      equal(created.status, 200);
      equal(created.body.state, "DRAFT");
      const brandId = created.body.entity_id;
      deepEqual(
        await post({ ...create, request_id: crypto.randomUUID() }),
        created,
      );

      const publish = command(
        "brand.publish",
        {},
        brandId,
        created.body.version,
      );
      const forbidden = await post(publish, "other");
      equal(forbidden.status, 403);
      equal(forbidden.body.error.code, "FORBIDDEN_SCOPE");
      const incomplete = await post(publish);
      equal(incomplete.status, 400);
      equal(incomplete.body.error.message_key, "BRAND_PUBLISH_INCOMPLETE");
      equal(
        incomplete.body.error.missing.includes("ACTIVE_BRANCH_SERVICE"),
        true,
      );
      deepEqual(
        await post({ ...publish, request_id: crypto.randomUUID() }),
        incomplete,
      );

      const updated = await post(command(
        "brand.update",
        {
          name: "Updated Local Brand",
        },
        brandId,
        created.body.version,
      ));
      equal(updated.status, 200);
      equal(updated.body.version, created.body.version + 1);

      const branch = await post(command("branch.upsert", {
        name: "Local Branch",
        status: "ACTIVE",
      }, brandId));
      equal(branch.status, 200);
      const branchId = branch.body.entity_id;
      const service = await post(command("service.upsert", {
        name: "Local Service",
        category_id: categoryId,
      }, brandId));
      equal(service.status, 200);
      const serviceId = service.body.entity_id;
      const offering = await post(command("branchService.upsert", {
        branch_id: branchId,
        service_id: serviceId,
        price_amount: 500,
        duration_min: 45,
        location_modes: ["IN_BRANCH"],
        is_active: false,
      }, brandId));
      equal(offering.status, 200);
      equal(offering.body.state, "INACTIVE");
      const offeringId = offering.body.entity_id;
      const resource = await post(command("resource.upsert", {
        branch_id: branchId,
        name: "Local Station",
        resource_type: "STATION",
        capacity_units: 1,
      }, brandId));
      equal(resource.status, 200);
      const rules = await post(command("resource.setCapacityRules", {
        branch_id: branchId,
        branch_service_id: offeringId,
        rules: [{
          resource_type: "STATION",
          resource_id: resource.body.entity_id,
          units_per_quantity: 1,
        }],
      }, brandId));
      equal(rules.status, 200);
      equal(rules.body.state, "INACTIVE");

      const invite = command("brand.inviteMember", {}, brandId);
      const invited = await post(invite);
      equal(invited.status, 200);
      equal(invited.body.state, "INVITED");
      deepEqual(
        await post({ ...invite, request_id: crypto.randomUUID() }),
        invited,
      );
      const link = new URL(invited.body.next_action);
      equal(link.origin, "https://beauty-test.invalid");
      const token = link.pathname.split("/").pop();
      const accept = command("brand.acceptInvite", { token });
      const accepted = await post(accept, "other");
      equal(accepted.status, 200);
      equal(accepted.body.state, "ACTIVE");
      equal(accepted.body.entity_id, invited.body.entity_id);

      const identity = {
        branch_service_id: offeringId,
        service_id: serviceId,
        branch_id: branchId,
      };
      const enable = command("branchService.upsert", {
        ...identity,
        is_active: true,
      }, brandId);
      equal((await post(enable, "other")).status, 403);
      const grant = await post(command("brand.setMemberAccess", {
        branch_id: branchId,
        membership_id: accepted.body.entity_id,
        permissions: ["SERVICES_MANAGE"],
      }, brandId));
      equal(grant.status, 200);
      const enabled = await post(enable, "other");
      equal(enabled.status, 200);
      equal(enabled.body.state, "ACTIVE");
      const priceEdit = await post(
        command("branchService.upsert", {
          ...identity,
          price_amount: 550,
        }, brandId),
        "other",
      );
      equal(priceEdit.status, 403);
      equal(priceEdit.body.error.message_key, "PRICING_MANAGE_REQUIRED");

      const revoke = command("brand.revokeMember", {
        membership_id: accepted.body.entity_id,
      }, brandId);
      equal((await post(revoke, "other")).status, 403);
      const revoked = await post(revoke);
      equal(revoked.status, 200);
      equal(revoked.body.state, "REVOKED");
      equal((await post(accept, "other")).status, 403);
      equal((await post(enable, "other")).status, 403);
    } finally {
      await server.shutdown();
      await sql.end();
    }
  },
});
