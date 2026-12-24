import { deepEqual, equal } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createCollabCommandCaller } from "../db.ts";
import { createCollabCommandHandler } from "../handler.ts";

const variable = "TEST_PHONE_SHARE_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;
const model = "60500000-0000-4000-8000-000000000001";
const brand = "60300000-0000-4000-8000-000000000001";
const agreement = "61200000-0000-4000-8000-000000000031";

Deno.test({
  name:
    "AT-27: Edge reveals phone once authorized and rechecks identical requests after revocation",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const handler = createCollabCommandHandler({
      authenticate: (req) =>
        Promise.resolve({
          kind: "authenticated",
          actorId: req.headers.get("authorization") === "Bearer model"
            ? model
            : brand,
          aal: "aal1",
        }),
      callCommand: createCollabCommandCaller(sql),
      allowedOrigins: [],
      log: () => {},
    });
    const command = (name: string) => ({
      command: name,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: agreement,
      expected_version: 1,
      payload: {},
    });
    const post = (body: object, actor: string) =>
      handler(
        new Request("http://127.0.0.1/command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(body),
        }),
      );
    try {
      const grant = await post(command("collab.grantPhoneShare"), "model");
      equal(grant.status, 200);
      equal((await grant.json()).state, "GRANTED");
      const revealRequest = command("collab.revealContact");
      const reveal = await post(revealRequest, "brand");
      equal(reveal.status, 200);
      equal(reveal.headers.get("cache-control"), "no-store");
      deepEqual(JSON.parse((await reveal.json()).next_action), {
        phone_e164: "+12025550181",
        whatsapp_url: "https://wa.me/12025550181",
      });
      const revoke = await post(command("collab.revokePhoneShare"), "model");
      equal(revoke.status, 200);
      equal((await revoke.json()).state, "REVOKED");
      const denied = await post(revealRequest, "brand");
      equal(denied.ok, false);
      equal(denied.headers.get("cache-control"), "no-store");
      equal((await denied.text()).includes("+12025550181"), false);
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
