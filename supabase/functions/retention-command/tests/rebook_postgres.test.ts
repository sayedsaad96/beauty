import { deepEqual, equal } from "node:assert/strict";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createCollabCommandCaller } from "../../collab-command/db.ts";
import { createCollabCommandHandler } from "../../collab-command/handler.ts";
import { createOpsCommandCaller } from "../../ops-command/db.ts";
import { createOpsCommandHandler } from "../../ops-command/handler.ts";
import { createRetentionCommandCaller } from "../db.ts";
import { createRetentionCommandHandler } from "../handler.ts";

const variable = "TEST_REBOOK_EDGE_DB_URL";
const url = Deno.permissions.querySync({ name: "env", variable }).state ===
    "granted"
  ? Deno.env.get(variable)
  : undefined;
const oldAgreement = "61600000-0000-4000-8000-000000000031";
const ids = {
  brand: "60300000-0000-4000-8000-000000000001",
  model: "60500000-0000-4000-8000-000000000001",
  outsider: "60500000-0000-4000-8000-000000000002",
  staff: "60300000-0000-4000-8000-000000000003",
} as const;
type Actor = keyof typeof ids;

Deno.test({
  name:
    "AT-52 rebook Edge creates a new agreement and requires brand publication",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const authenticate: CommandDependencies["authenticate"] = (request) => {
      const actor = request.headers.get("authorization")?.slice(7) as Actor;
      return Promise.resolve({
        kind: "authenticated",
        actorId: ids[actor],
        aal: actor === "staff" ? "aal2" : "aal1",
        verifiedMfaTime: actor === "staff"
          ? new Date(Date.now() - 1000).toISOString()
          : undefined,
      });
    };
    const shared = { authenticate, allowedOrigins: [], log: () => {} };
    const retention = createRetentionCommandHandler({
      ...shared,
      callCommand: createRetentionCommandCaller(sql),
    });
    const collab = createCollabCommandHandler({
      ...shared,
      callCommand: createCollabCommandCaller(sql),
    });
    const ops = createOpsCommandHandler({
      ...shared,
      callCommand: createOpsCommandCaller(sql),
    }, (request, permission) =>
      Promise.resolve(
        request.headers.get("authorization") === "Bearer staff" &&
          permission === "CASTING_REVIEW",
      ));
    const make = (
      command: string,
      aggregateId: string,
      version: number,
      payload: object,
    ) => ({
      command,
      aggregate_id: aggregateId,
      expected_version: version,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      payload,
    });
    const send = async (
      handler: typeof retention,
      actor: Actor,
      body: ReturnType<typeof make>,
    ) => {
      const response = await handler(
        new Request("http://127.0.0.1/command", {
          method: "POST",
          headers: {
            authorization: `Bearer ${actor}`,
            "content-type": "application/json",
          },
          body: JSON.stringify(body),
        }),
      );
      return { status: response.status, data: await response.json() };
    };
    const from = Date.now() + 10 * 86_400_000;
    const request = make("retention.rebookCollaboration", oldAgreement, 2, {
      starts_at: new Date(from).toISOString(),
      ends_at: new Date(from + 3_600_000).toISOString(),
    });
    try {
      equal((await send(retention, "outsider", request)).status, 403);
      const draft = await send(retention, "model", request);
      equal(draft.data.state, "DRAFT", JSON.stringify(draft.data));
      equal(draft.data.entity_id === oldAgreement, false);
      deepEqual(await send(retention, "model", request), draft);
      const refs = JSON.parse(draft.data.next_action);
      equal(typeof refs.session_id, "string");
      const publish = make("casting.publish", refs.casting_id, 1, {});
      equal((await send(collab, "model", publish)).status, 403);
      let result = await send(collab, "brand", publish);
      if (result.data.state === "DRAFT") {
        result = await send(
          ops,
          "staff",
          make("admin.reviewCasting", refs.casting_id, result.data.version, {
            decision: "APPROVE",
            reason_code: "SYNTHETIC_REVIEW",
            reason_text: "Synthetic approval",
          }),
        );
      }
      equal(result.data.state, "PUBLISHED", JSON.stringify(result.data));
      const approveDraft = make(
        "collaboration.approveTerms",
        draft.data.entity_id,
        draft.data.version,
        { agreement_version_id: refs.agreement_version_id },
      );
      const approval = await send(collab, "model", approveDraft);
      equal(approval.data.error.code, "FORBIDDEN_SCOPE");
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
