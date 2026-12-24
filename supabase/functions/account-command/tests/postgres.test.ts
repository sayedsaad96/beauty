import { deepEqual, equal } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createAccountCommandCaller } from "../db.ts";
import { createAccountCommandHandler } from "../handler.ts";
import { createPushTokenProtector } from "../push_token.ts";

const dbEnv = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable: dbEnv }).state ===
      "granted"
    ? Deno.env.get(dbEnv)
    : undefined;
const firstActor = "10700000-0000-4000-8000-000000000041";
const secondActor = "10700000-0000-4000-8000-000000000042";

Deno.test({
  name:
    "AT-40/AT-42: authenticated account HTTP commands protect devices and replay export and deletion",
  ignore: !databaseUrl,
  async fn() {
    const sql = connectCommandDatabase(databaseUrl!);
    const handler = createAccountCommandHandler({
      authenticate: (request) => {
        const header = request.headers.get("authorization");
        if (!header) return Promise.resolve({ kind: "anonymous" });
        return Promise.resolve({
          kind: "authenticated",
          actorId: header === "Bearer first" ? firstActor : secondActor,
          aal: "aal1",
        });
      },
      callCommand: createAccountCommandCaller(sql),
      allowedOrigins: [],
      log: () => {},
    }, createPushTokenProtector("16".repeat(32)));
    const server = Deno.serve({
      hostname: "127.0.0.1",
      port: 0,
      onListen: () => {},
    }, handler);
    function request(
      command: string,
      payload: Record<string, unknown>,
      version: number | null = null,
    ) {
      return {
        command,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
        aggregate_id: null,
        expected_version: version,
        payload,
      };
    }
    async function post(
      body: ReturnType<typeof request>,
      bearer: string | null = "first",
    ) {
      const response = await fetch(`http://127.0.0.1:${server.addr.port}`, {
        method: "POST",
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(6000),
        headers: {
          "content-type": "application/json",
          ...(bearer ? { authorization: `Bearer ${bearer}` } : {}),
        },
      });
      return { status: response.status, result: await response.json() };
    }
    try {
      const update = request("account.updateProfile", {
        display_name: "  اسم تجريبي  ",
      }, 1);
      equal((await post(update, null)).status, 401);
      const profile = await post(update);
      equal(profile.status, 200);
      equal(profile.result.version, 2);
      equal(
        (await post(
          request("account.updateProfile", { display_name: "اسم آخر" }, 1),
        )).status,
        409,
      );

      const oldTerms = "10700000-0000-4000-8000-000000000051";
      const latestTerms = "10700000-0000-4000-8000-000000000052";
      const consent = (id: string) =>
        request("account.acceptConsents", {
          consents: [{ consent_type: "TERMS", legal_document_id: id }],
        });
      const outdated = await post(consent(oldTerms));
      equal(outdated.status, 400);
      equal(
        outdated.result.error.message_key,
        "LEGAL_DOCUMENT_VERSION_OUTDATED",
      );
      equal((await post(consent(latestTerms))).result.state, "ACCEPTED");

      const token = `synthetic-fcm-${crypto.randomUUID()}`;
      const registration = request("account.registerPushDevice", {
        token,
        platform: "android",
      });
      const registered = await post(registration);
      equal(registered.status, 200);
      deepEqual(
        await post({ ...registration, request_id: crypto.randomUUID() }),
        registered,
      );
      equal(JSON.stringify(registered).includes(token), false);
      const unregister = request("account.unregisterPushDevice", {
        device_id: registered.result.entity_id,
      });
      equal((await post(unregister, "second")).status, 404);
      equal((await post(unregister)).result.state, "REVOKED");

      const exportRequest = request("account.requestDataExport", {});
      const exported = await post(exportRequest);
      equal(exported.status, 200);
      equal(exported.result.state, "REQUESTED");
      deepEqual(
        await post({ ...exportRequest, request_id: crypto.randomUUID() }),
        exported,
      );

      const deletion = request("account.requestDeletion", {});
      const pending = await post(deletion);
      equal(pending.result.state, "DELETION_PENDING");
      deepEqual(
        await post({ ...deletion, request_id: crypto.randomUUID() }),
        pending,
      );
      equal(
        (await post(
          request("account.updateProfile", { display_name: "اسم آخر" }),
        )).status,
        403,
      );
    } finally {
      await server.shutdown();
      await sql.end({ timeout: 2 });
    }
  },
});
