import { equal } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const variable = "TEST_PROMO_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-09 PostgreSQL-backed Edge issues, extends and revokes with fresh MFA",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    try {
      const handler = createOpsCommandHandler({
        authenticate(request) {
          const auth = request.headers.get("authorization");
          if (!auth) return Promise.resolve({ kind: "anonymous" });
          return Promise.resolve({
            kind: "authenticated",
            actorId: "90900000-0000-4000-8000-000000000001",
            aal: "aal2",
            verifiedMfaTime: new Date(
              Date.now() - (auth === "stale" ? 360_000 : 1000),
            ).toISOString(),
          });
        },
        callCommand: createOpsCommandCaller(sql),
        allowedOrigins: [],
        log: () => {},
      }, (request, permission) =>
        Promise.resolve(
          permission === "GRANTS_MANAGE" &&
            request.headers.get("authorization") !== "moderator",
        ));
      const make = (
        command: string,
        aggregate_id: string,
        expected_version: number | null,
        payload: object,
      ) => ({
        command,
        aggregate_id,
        expected_version,
        payload,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
      });
      const send = async (body: object, auth = "owner") => {
        const response = await handler(
          new Request("http://localhost/ops-command", {
            method: "POST",
            headers: {
              "content-type": "application/json",
              ...(auth ? { authorization: auth } : {}),
            },
            body: JSON.stringify(body),
          }),
        );
        return { status: response.status, data: await response.json() };
      };
      const issue = () =>
        make("admin.grantPromo", "90900000-0000-4000-8000-000000000010", null, {
          benefit_bundle_id: "90900000-0000-4000-8000-000000000020",
          bundle_version: 2,
          starts_at: "2100-01-01T00:00:00Z",
          expires_at: "2100-02-01T00:00:00Z",
          reason_text: "Synthetic pilot",
        });
      const issueRequest = issue();
      equal((await send(issueRequest, "")).status, 401);
      equal((await send(issueRequest, "stale")).status, 403);
      equal((await send(issueRequest, "moderator")).status, 403);
      const issued = await send(issueRequest);
      equal(issued.status, 200);
      equal((await send(issueRequest)).data.entity_id, issued.data.entity_id);
      const overlap = await send(issue());
      equal(overlap.status, 409);
      equal(overlap.data.error.code, "GRANT_OVERLAP");
      const extended = await send(
        make("admin.extendPromo", issued.data.entity_id, 1, {
          expires_at: "2100-03-01T00:00:00Z",
          reason_text: "Extend synthetic pilot",
        }),
      );
      equal(extended.status, 200);
      equal(extended.data.version, 2);
      const revoked = await send(
        make("admin.revokePromo", issued.data.entity_id, 2, {
          reason_text: "Close synthetic pilot",
        }),
      );
      equal(revoked.status, 200);
      equal(revoked.data.state, "REVOKED");
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
