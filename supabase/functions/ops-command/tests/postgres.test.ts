import { deepEqual, equal, rejects } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const dbEnv = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl = Deno.permissions.querySync({ name: "env", variable: dbEnv })
    .state === "granted"
  ? Deno.env.get(dbEnv)
  : undefined;
const ownerA = "11400000-0000-4000-8000-000000000041";
const ownerB = "11400000-0000-4000-8000-000000000042";
const safety = "11400000-0000-4000-8000-000000000043";

// Requires a disposable database with these synthetic users, active profiles,
// two effective owners (and no others), and one active trust-safety member.
Deno.test({
  name:
    "AT-57 staff commands recheck SQL authority, replay and serialize the last owners",
  ignore: !databaseUrl,
  async fn() {
    const sqlA = connectCommandDatabase(databaseUrl!);
    const sqlB = connectCommandDatabase(databaseUrl!);
    const makeHandler = (sql: typeof sqlA) =>
      createOpsCommandHandler({
        authenticate: (request) => {
          const bearer = request.headers.get("authorization");
          if (!bearer) return Promise.resolve({ kind: "anonymous" });
          const actorId = bearer === "owner-b"
            ? ownerB
            : bearer === "safety"
            ? safety
            : ownerA;
          return Promise.resolve({
            kind: "authenticated",
            actorId,
            aal: bearer === "aal1" ? "aal1" : "aal2",
            verifiedMfaTime: new Date(
              Date.now() -
                (bearer === "stale" ? 360_000 : 2_000),
            ).toISOString(),
          });
        },
        callCommand: createOpsCommandCaller(sql),
        allowedOrigins: [],
        log: () => {},
      }, () => Promise.resolve(true)); // SQL still rechecks live authority.
    const handlerA = makeHandler(sqlA);
    const handlerB = makeHandler(sqlB);
    const envelope = (target: string, payload: Record<string, unknown>) => ({
      command: "admin.manageStaff",
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: target,
      expected_version: null,
      payload,
    });
    const post = async (
      handler: typeof handlerA,
      body: ReturnType<typeof envelope>,
      bearer: string,
    ) => {
      const response = await handler(
        new Request("https://beauty.invalid/ops-command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: bearer,
          },
          body: JSON.stringify(body),
        }),
      );
      return { status: response.status, result: await response.json() };
    };
    try {
      const grant = envelope(safety, {
        action: "grantPermission",
        reason_code: "STAFF_REVIEW",
        permission: "SENSITIVE_REVEAL",
      });
      equal((await post(handlerA, grant, "aal1")).status, 403);
      equal((await post(handlerA, grant, "stale")).status, 403);
      equal((await post(handlerA, grant, "safety")).status, 403);
      // The SQL denial rolled back; the pooled connection must not retain the
      // rejected actor context for a later direct statement.
      await rejects(
        async () => {
          await sqlA`select command.admin_manage_staff(${
            JSON.stringify(grant)
          }::text::jsonb)`;
        },
        (error: unknown) =>
          error instanceof Error &&
          error.message === "COMMAND_CONTEXT_REQUIRED",
      );
      const granted = await post(handlerA, grant, "owner-a");
      equal(granted.status, 200);
      equal(granted.result.entity_id, safety);
      equal(granted.result.state, "ACTIVE");
      deepEqual(
        await post(
          handlerA,
          { ...grant, request_id: crypto.randomUUID() },
          "owner-a",
        ),
        granted,
      );
      const suspended = await post(
        handlerA,
        envelope(safety, {
          action: "suspend",
          reason_code: "STAFF_REVIEW",
        }),
        "owner-a",
      );
      equal(suspended.status, 200);
      equal(suspended.result.state, "SUSPENDED");
      equal(
        (await post(
          handlerA,
          envelope(safety, {
            action: "suspend",
            reason_code: "STAFF_REVIEW",
          }),
          "safety",
        )).status,
        403,
      );

      // The same pooled connection no longer has the previous transaction's
      // verified context after COMMIT, even if a caller invokes SQL directly.
      await rejects(
        async () => {
          await sqlA`select command.admin_manage_staff(${
            JSON.stringify(grant)
          }::text::jsonb)`;
        },
        (error: unknown) =>
          error instanceof Error &&
          error.message === "COMMAND_CONTEXT_REQUIRED",
      );
      const demote = (owner: string) =>
        envelope(owner, {
          action: "setRole",
          reason_code: "OWNER_ROTATION",
          staff_role: "TRUST_SAFETY",
        });
      const race = await Promise.all([
        post(handlerA, demote(ownerA), "owner-a"),
        post(handlerB, demote(ownerB), "owner-b"),
      ]);
      deepEqual(race.map((entry) => entry.status).sort(), [200, 403]);
      equal(
        race.find((entry) => entry.status === 403)?.result.error.message_key,
        "LAST_OWNER_REQUIRED",
      );
    } finally {
      await sqlA.end({ timeout: 2 });
      await sqlB.end({ timeout: 2 });
    }
  },
});
