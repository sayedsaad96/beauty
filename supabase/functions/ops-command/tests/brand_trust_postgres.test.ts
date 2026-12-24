import { deepEqual, equal } from "node:assert/strict";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBrandCommandCaller } from "../../brand-command/db.ts";
import { createBrandCommandHandler } from "../../brand-command/handler.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const variable = "TEST_TRUST_EDGE_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;
const brand = "60300000-0000-4000-8000-000000000012";
const actors = {
  owner: "60300000-0000-4000-8000-000000000002",
  staff: "60300000-0000-4000-8000-000000000003",
  outsider: "60300000-0000-4000-8000-000000000004",
};

Deno.test({
  name:
    "AT-32: owner requests review and live staff authority governs the decision on PostgreSQL",
  ignore: !databaseUrl,
  async fn() {
    const target = new URL(databaseUrl!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(target.hostname)) {
      throw new Error("Expected an isolated local database");
    }
    const sql = connectCommandDatabase(target.href);
    const authenticate: CommandDependencies["authenticate"] = (request) => {
      const role = request.headers.get("authorization")?.slice(
        "Bearer ".length,
      );
      return Promise.resolve({
        kind: "authenticated",
        actorId: role === "owner"
          ? actors.owner
          : role === "staff"
          ? actors.staff
          : actors.outsider,
        aal: role === "owner" ? "aal1" : "aal2",
        verifiedMfaTime: role === "owner"
          ? undefined
          : new Date().toISOString(),
      });
    };
    const base = { authenticate, allowedOrigins: [], log: () => {} };
    const ownerHandler = createBrandCommandHandler({
      ...base,
      callCommand: createBrandCommandCaller(sql),
    });
    // Simulate the Auth/REST permission precheck passing. SQL must still deny an outsider.
    const staffHandler = createOpsCommandHandler(
      { ...base, callCommand: createOpsCommandCaller(sql) },
      (_request, permission) =>
        Promise.resolve(permission === "MODERATION_DECIDE"),
    );
    const request = (
      command: string,
      expected_version: number,
      payload: object = {},
    ) => ({
      command,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: brand,
      expected_version,
      payload,
    });
    async function post(
      handler: (input: Request) => Promise<Response>,
      body: ReturnType<typeof request>,
      actor: keyof typeof actors,
    ) {
      const reply = await handler(
        new Request("https://local.example.invalid/command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(body),
        }),
      );
      return { status: reply.status, data: await reply.json() };
    }
    try {
      const published = await post(
        ownerHandler,
        request("brand.publish", 1),
        "owner",
      );
      equal(published.status, 200, published.data.error?.message_key);
      const apply = request(
        "brand.requestProfessionalAccess",
        published.data.version,
      );
      equal((await post(ownerHandler, apply, "outsider")).status, 403);
      const [pending, replay] = await Promise.all([
        post(ownerHandler, apply, "owner"),
        post(ownerHandler, apply, "owner"),
      ]);
      equal(pending.status, 200, pending.data.error?.message_key);
      equal(pending.data.state, "PENDING_REVIEW");
      deepEqual(replay, pending);
      const decide = request("admin.reviewBrandTrust", pending.data.version, {
        decision: "APPROVE",
        reason_code: "LOCAL_TEST",
        reason_text: "Synthetic reviewer decision",
      });
      equal((await post(staffHandler, decide, "outsider")).status, 403);
      const approved = await post(staffHandler, decide, "staff");
      equal(approved.status, 200, approved.data.error?.message_key);
      equal(approved.data.state, "ACTIVE");
      deepEqual(await post(staffHandler, decide, "staff"), approved);
    } finally {
      await sql.end();
    }
  },
});
