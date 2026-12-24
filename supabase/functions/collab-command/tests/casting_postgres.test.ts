import { deepEqual, equal, notEqual } from "node:assert/strict";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../../ops-command/db.ts";
import { createOpsCommandHandler } from "../../ops-command/handler.ts";
import { createCollabCommandCaller } from "../db.ts";
import { createCollabCommandHandler } from "../handler.ts";

const variable = "TEST_CASTING_EDGE_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;
const owner = "60300000-0000-4000-8000-000000000001";
const reviewer = "60300000-0000-4000-8000-000000000003";

Deno.test({
  name:
    "AT-23: concurrent first publications wait for review and later ordinary casting publishes",
  ignore: !databaseUrl,
  async fn() {
    const endpoint = new URL(databaseUrl!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    // Two independent pools exercise the transaction lock used between concurrent requests.
    const connections = [
      connectCommandDatabase(endpoint.href),
      connectCommandDatabase(endpoint.href),
    ];
    const authenticate: CommandDependencies["authenticate"] = (request) => {
      const admin = request.headers.get("authorization") === "Bearer reviewer";
      return Promise.resolve({
        kind: "authenticated",
        actorId: admin ? reviewer : owner,
        aal: admin ? "aal2" : "aal1",
        verifiedMfaTime: admin ? new Date().toISOString() : undefined,
      });
    };
    const deps = { authenticate, allowedOrigins: [], log: () => {} };
    const handlers = connections.map((sql) =>
      createCollabCommandHandler({
        ...deps,
        callCommand: createCollabCommandCaller(sql),
      })
    );
    const ops = createOpsCommandHandler(
      { ...deps, callCommand: createOpsCommandCaller(connections[0]) },
      (_request, permission) =>
        Promise.resolve(permission === "CASTING_REVIEW"),
    );
    const request = (
      command: string,
      payload: object,
      aggregate_id: string | null = null,
      expected_version: number | null = null,
    ) => ({
      command,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id,
      expected_version,
      payload,
    });
    async function post(
      handler: (request: Request) => Promise<Response>,
      body: ReturnType<typeof request>,
      actor = "owner",
    ) {
      const response = await handler(
        new Request("https://local.example.invalid/command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(body),
        }),
      );
      return { status: response.status, data: await response.json() };
    }
    const starts = Date.now() + 3 * 86400_000;
    const payload = {
      brand_id: "60300000-0000-4000-8000-000000000011",
      branch_id: "60300000-0000-4000-8000-000000000021",
      area_id: "60300000-0000-4000-8000-000000000005",
      title: "Local casting",
      description: "Editorial photography",
      work_type: "EDITORIAL",
      venue_type: "STUDIO",
      venue_name: "Test studio",
      venue_address_text: "Test venue address",
      starts_at: new Date(starts).toISOString(),
      ends_at: new Date(starts + 3600_000).toISOString(),
      model_slots: 2,
      compensation_type: "PAID",
      compensation_summary: "Fixed fee",
      visibility: "PUBLIC_PROFESSIONAL",
      resources: [{
        resource_id: "60500000-0000-4000-8000-000000000020",
        units: 1,
      }],
    };
    try {
      const first = request("casting.publish", payload);
      const second = request("casting.publish", {
        ...payload,
        title: "Concurrent casting",
      });
      const results = await Promise.all([
        post(handlers[0], first),
        post(handlers[1], second),
      ]);
      for (const result of results) {
        equal(result.status, 200, result.data.error?.message_key);
        equal(result.data.state, "DRAFT");
        equal(
          JSON.parse(result.data.next_action).casting_review_state,
          "PENDING",
        );
      }
      notEqual(results[0].data.entity_id, results[1].data.entity_id);
      deepEqual(await post(handlers[1], first), results[0]);
      const approved = await post(
        ops,
        request(
          "admin.reviewCasting",
          {
            decision: "APPROVE",
            reason_code: "LOCAL_TEST",
            reason_text: "Synthetic review decision",
          },
          results[0].data.entity_id,
          results[0].data.version,
        ),
        "reviewer",
      );
      equal(approved.status, 200, approved.data.error?.message_key);
      equal(approved.data.state, "PUBLISHED");
      const next = await post(
        handlers[1],
        request("casting.publish", { ...payload, title: "Later casting" }),
      );
      equal(next.status, 200, next.data.error?.message_key);
      equal(next.data.state, "PUBLISHED");
      const limited = await post(
        handlers[0],
        request("casting.publish", payload),
      );
      equal(limited.data.error.code, "QUOTA_EXCEEDED");
    } finally {
      await Promise.all(connections.map((sql) => sql.end()));
    }
  },
});
