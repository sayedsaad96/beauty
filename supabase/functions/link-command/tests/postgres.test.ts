import { deepEqual, equal, notEqual, ok } from "node:assert/strict";
import { createAttributionSigner } from "../../_shared/attribution.ts";
import type { Authenticate } from "../../_shared/auth.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBrandCommandCaller } from "../../brand-command/db.ts";
import { createBrandCommandHandler } from "../../brand-command/handler.ts";
import { createLinkCommandCaller } from "../db.ts";
import { createLinkCommandHandler } from "../handler.ts";

const dbEnv = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable: dbEnv }).state ===
      "granted"
    ? Deno.env.get(dbEnv)
    : undefined;
const ownerId = "21000000-0000-4000-8000-000000000001";
const brandId = "21000000-0000-4000-8000-000000000011";

Deno.test({
  name:
    "AT-03/AT-41: guests resolve active links and receive verified attribution through PostgreSQL",
  ignore: !databaseUrl,
  async fn() {
    const sql = connectCommandDatabase(databaseUrl!);
    const signer = createAttributionSigner("f3".repeat(32));
    const authenticate: Authenticate = (request) =>
      Promise.resolve(
        request.headers.get("authorization") === "Bearer owner"
          ? { kind: "authenticated", actorId: ownerId, aal: "aal1" }
          : { kind: "anonymous" },
      );
    const common = { authenticate, allowedOrigins: [], log: () => {} };
    const link = createLinkCommandHandler({
      ...common,
      callCommand: createLinkCommandCaller(
        sql,
        "https://beauty-test.invalid",
        signer,
      ),
    });
    const brand = createBrandCommandHandler({
      ...common,
      callCommand: createBrandCommandCaller(sql),
    });
    const server = Deno.serve(
      { hostname: "127.0.0.1", port: 0, onListen: () => {} },
      (request) =>
        new URL(request.url).pathname.endsWith("/brand-command")
          ? brand(request)
          : link(request),
    );

    function call(
      command: string,
      payload: object,
      aggregate_id: string | null = null,
    ) {
      return {
        command,
        payload,
        aggregate_id,
        expected_version: null,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
      };
    }
    async function post(
      body: ReturnType<typeof call>,
      owner = false,
      endpoint = "link-command",
    ) {
      const response = await fetch(
        `http://127.0.0.1:${server.addr.port}/${endpoint}`,
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            ...(owner ? { authorization: "Bearer owner" } : {}),
          },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(5000),
        },
      );
      return { status: response.status, body: await response.json() };
    }

    async function rotate() {
      const request = call("share.createLink", {
        target_type: "BRAND",
        target_id: brandId,
      });
      equal((await post(request)).status, 401);
      const result = await post(request, true);
      equal(result.status, 200, result.body.error?.message_key);
      deepEqual(
        await post({ ...request, request_id: crypto.randomUUID() }, true),
        result,
      );
      const url = new URL(result.body.next_action);
      equal(url.origin, "https://beauty-test.invalid");
      equal(url.pathname.slice(0, 3), "/b/");
      return url.pathname.slice(3);
    }

    try {
      const first = await rotate();
      const resolved = await post(call("share.resolve", { token: first }));
      equal(resolved.status, 200);
      equal(resolved.body.state, "PUBLIC");
      equal(resolved.body.entity_id, brandId);
      equal(JSON.parse(resolved.body.next_action).target_type, "BRAND");

      const issued = await post(
        call("attribution.touch", { kind: "SHARE_LINK", token: first }),
      );
      equal(issued.status, 200, issued.body.error?.message_key);
      const claims = await signer.verify(issued.body.next_action, brandId);
      ok(claims?.kind === "SHARE_LINK");
      equal(claims.expires_at - claims.issued_at, 7 * 86400);
      equal(await signer.verify(issued.body.next_action, ownerId), null);

      const second = await rotate();
      notEqual(first, second);
      equal((await post(call("share.resolve", { token: first }))).status, 404);
      equal((await post(call("share.resolve", { token: second }))).status, 200);
      equal(
        (await post(
          call("attribution.touch", { kind: "SHARE_LINK", token: first }),
        )).status,
        404,
      );

      const discovery = await post(
        call("attribution.touch", { kind: "DISCOVERY", brand_id: brandId }),
      );
      equal(discovery.status, 200);
      equal(
        (await signer.verify(discovery.body.next_action, brandId))?.kind,
        "DISCOVERY",
      );
      equal(
        (await post(call("brand.pause", {}, brandId), true, "brand-command"))
          .status,
        200,
      );
      const paused = await post(call("share.resolve", { token: second }));
      equal(paused.status, 404);
      equal(paused.body.entity_id, undefined);
    } finally {
      await server.shutdown();
      await sql.end();
    }
  },
});
