import { equal, ok } from "node:assert/strict";
import { createOpsCommandCaller } from "../../ops-command/db.ts";
import { createOpsCommandHandler } from "../../ops-command/handler.ts";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createFounderCommandCaller } from "../db.ts";
import { createFounderCommandHandler } from "../handler.ts";

const variable = "TEST_FOUNDER_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-08 PostgreSQL-backed Edge issues once, claims after OTP, and revokes",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    try {
      const actors = {
        owner: "90800000-0000-4000-8000-000000000001",
        moderator: "90800000-0000-4000-8000-000000000002",
        founder: "90800000-0000-4000-8000-000000000003",
        other: "90800000-0000-4000-8000-000000000004",
        unverified: "90800000-0000-4000-8000-000000000005",
      } as const;
      const authenticate: CommandDependencies["authenticate"] = (incoming) => {
        const identity = incoming.headers.get(
          "authorization",
        ) as keyof typeof actors;
        if (!actors[identity]) return Promise.resolve({ kind: "anonymous" });
        return Promise.resolve({
          kind: "authenticated",
          actorId: actors[identity],
          aal: identity === "owner" || identity === "moderator"
            ? "aal2"
            : "aal1",
          verifiedMfaTime: identity === "owner" || identity === "moderator"
            ? new Date(Date.now() - 1000).toISOString()
            : undefined,
        });
      };
      const logs: Record<string, unknown>[] = [];
      const shared = {
        authenticate,
        allowedOrigins: [],
        log: (entry: Record<string, unknown>) => {
          logs.push(entry);
        },
      };
      const ops = createOpsCommandHandler({
        ...shared,
        callCommand: createOpsCommandCaller(sql),
      }, (incoming, permission) =>
        Promise.resolve(
          incoming.headers.get("authorization") === "owner" &&
            permission === "INVITES_MANAGE",
        ));
      const founder = createFounderCommandHandler({
        ...shared,
        callCommand: createFounderCommandCaller(sql),
      });
      const request = (
        command: string,
        payload: object,
        aggregate_id: string | null = null,
        expected_version: number | null = null,
      ) => ({
        command,
        payload,
        aggregate_id,
        expected_version,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
      });
      const send = async (
        identity: string,
        body: ReturnType<typeof request>,
      ) => {
        const handler = body.command.startsWith("admin.") ? ops : founder;
        const response = await handler(
          new Request("http://localhost/founder", {
            method: "POST",
            headers: {
              "content-type": "application/json",
              ...(identity ? { authorization: identity } : {}),
            },
            body: JSON.stringify(body),
          }),
        );
        return {
          status: response.status,
          noStore: response.headers.get("cache-control"),
          data: await response.json(),
        };
      };

      const issue = request("admin.issueFounderInvite", {
        seat_limit: 2,
        expires_at: "2100-01-01T00:00:00Z",
        invitation_batch_id: crypto.randomUUID(),
        target_role: "MAKEUP_ARTIST",
      });
      equal((await send("moderator", issue)).status, 403);
      const issued = await send("owner", issue);
      equal(issued.status, 200);
      equal(issued.noStore, "no-store");
      const { code } = JSON.parse(issued.data.next_action) as { code: string };
      ok(/^[0-9A-F]{32}$/.test(code));
      const issuedAgain = await send("owner", issue);
      equal(issuedAgain.data.entity_id, issued.data.entity_id);
      equal(issuedAgain.data.next_action, null);

      const claim = () =>
        request("founder.claimInvite", { code, target_role: "MAKEUP_ARTIST" });
      equal((await send("", claim())).status, 401);
      equal((await send("unverified", claim())).status, 403);
      const claimed = await send("founder", claim());
      equal(claimed.status, 200);
      equal(claimed.data.state, "CLAIMED");
      const revoked = await send(
        "owner",
        request(
          "admin.revokeFounderInvite",
          { reason_text: "Pilot closed" },
          issued.data.entity_id,
          2,
        ),
      );
      equal(revoked.status, 200);
      equal(revoked.data.state, "REVOKED");
      equal(
        (await send("other", claim())).data.error.message_key,
        "FOUNDER_INVITE_REVOKED",
      );
      equal(
        (await send("founder", claim())).data.entity_id,
        claimed.data.entity_id,
      );
      ok(!JSON.stringify(logs).includes(code));
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
