import { doesNotMatch, equal, match } from "node:assert/strict";
import emergency from "../../../../contracts/fixtures/admin.emergencyWithdraw.request.json" with {
  type: "json",
};
import restrictedExport from "../../../../contracts/fixtures/admin.exportRestricted.request.json" with {
  type: "json",
};
import type { Authenticate } from "../../_shared/auth.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";
import { createRestrictedExportHandler } from "../restricted_export.ts";

const variable = "TEST_EMERGENCY_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-13 PostgreSQL-backed Edge scopes emergency actions and signed redacted downloads",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const authenticate: Authenticate = (request) => {
      const authorization = request.headers.get("authorization");
      if (!authorization) return Promise.resolve({ kind: "anonymous" });
      return Promise.resolve({
        kind: "authenticated",
        actorId: authorization === "moderator"
          ? "90900000-0000-4000-8000-000000000003"
          : authorization === "other-owner"
          ? "91300000-0000-4000-8000-000000000032"
          : "90900000-0000-4000-8000-000000000001",
        aal: "aal2",
        verifiedMfaTime: new Date(
          Date.now() - (authorization === "stale" ? 360_000 : 1000),
        ).toISOString(),
      });
    };
    try {
      const origin = "http://localhost:4173";
      const handler = createOpsCommandHandler(
        {
          authenticate,
          callCommand: createOpsCommandCaller(sql),
          allowedOrigins: [origin],
          log: () => {},
        },
        (_request, permission) =>
          Promise.resolve(
            ["FLAGS_MANAGE", "AUDIT_READ"].includes(permission ?? ""),
          ),
      );
      const download = createRestrictedExportHandler(sql, authenticate, [
        origin,
      ]);
      const post = async (body: object, authorization: string) => {
        const response = await handler(
          new Request("http://localhost/functions/v1/ops-command", {
            method: "POST",
            headers: { authorization, "content-type": "application/json" },
            body: JSON.stringify(body),
          }),
        );
        return { status: response.status, data: await response.json() };
      };
      const pause = {
        ...emergency,
        payload: { ...emergency.payload, action: "PAUSE_CMS_PLACEMENT" },
      };
      equal((await post(pause, "moderator")).status, 403);
      equal((await post(pause, "stale")).status, 403);
      const paused = await post(pause, "owner");
      equal(paused.status, 200, JSON.stringify(paused.data));
      equal(paused.data.state, "PAUSED");
      equal(
        (await post(pause, "owner")).data.audit_event_id,
        paused.data.audit_event_id,
      );
      equal((await post(restrictedExport, "moderator")).status, 403);
      const issued = await post(restrictedExport, "owner");
      equal(issued.status, 200, JSON.stringify(issued.data));
      const link = new URL(
        JSON.parse(issued.data.next_action).download_path,
        "http://localhost",
      );
      const read = (authorization?: string, url = link) =>
        download(
          new Request(url, {
            headers: { origin, ...(authorization ? { authorization } : {}) },
          }),
        );
      equal((await read()).status, 401);
      equal((await read("other-owner")).status, 403);
      equal((await read("stale")).status, 403);
      const tampered = new URL(link);
      tampered.searchParams.set("signature", "0".repeat(64));
      equal((await read("owner", tampered)).status, 403);
      const downloaded = await read("owner");
      equal(downloaded.status, 200);
      equal(downloaded.headers.get("cache-control"), "no-store");
      match(downloaded.headers.get("content-disposition") ?? "", /^attachment/);
      const body = await downloaded.text();
      match(body, /admin.reviewRecovery/);
      doesNotMatch(
        body,
        /12025559130|private-document|private-record|synthetic-private-notes|signature|90900000/,
      );
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
