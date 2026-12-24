import { equal } from "node:assert/strict";
import draft from "../../../../contracts/fixtures/admin.upsertBenefitBundleDraft.request.json" with {
  type: "json",
};
import approval from "../../../../contracts/fixtures/admin.approveBenefitBundle.request.json" with {
  type: "json",
};
import retirement from "../../../../contracts/fixtures/admin.retireBenefitBundle.request.json" with {
  type: "json",
};
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const variable = "TEST_BUNDLE_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-10 PostgreSQL-backed Edge validates OD-11, revisions and the M9-09 grant lifecycle",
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
      const fresh = () => ({
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
      });
      const grant = () => ({
        ...fresh(),
        command: "admin.grantPromo",
        aggregate_id: "90900000-0000-4000-8000-000000000010",
        expected_version: null,
        payload: {
          benefit_bundle_id: approval.aggregate_id,
          bundle_version: 3,
          starts_at: "2101-01-01T00:00:00Z",
          expires_at: "2101-02-01T00:00:00Z",
          reason_text: "Synthetic M9-10 grant.",
        },
      });

      equal((await send(draft, "")).status, 401);
      equal((await send(approval, "stale")).status, 403);
      equal((await send(retirement, "moderator")).status, 403);
      equal((await send({ ...draft, expected_version: 1 })).status, 400);
      const created = await send(draft);
      equal(created.status, 200, JSON.stringify(created.data));
      equal(created.data.state, "DRAFT");
      equal((await send(draft)).data.entity_id, created.data.entity_id);

      const unapproved = await send(grant());
      equal(unapproved.status, 400);
      equal(unapproved.data.error.code, "VALIDATION_ERROR");
      const wrongRef = await send({
        ...approval,
        ...fresh(),
        payload: { ...approval.payload, approval_ref: "wrong-decision" },
      });
      equal(wrongRef.status, 409);
      equal(wrongRef.data.error.code, "ILLEGAL_TRANSITION");
      const approved = await send(approval);
      equal(approved.status, 200, JSON.stringify(approved.data));
      equal(approved.data.state, "APPROVED");
      equal((await send(grant())).data.state, "ACTIVE");

      const editApproved = await send({
        ...draft,
        ...fresh(),
        aggregate_id: approval.aggregate_id,
        expected_version: 2,
      });
      equal(editApproved.status, 409);
      const retired = await send(retirement);
      equal(retired.status, 200, JSON.stringify(retired.data));
      equal(retired.data.state, "RETIRED");
      equal((await send(grant())).status, 400);
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
