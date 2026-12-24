import { equal } from "node:assert/strict";
import flag from "../../../../contracts/fixtures/admin.setFlag.request.json" with {
  type: "json",
};
import config from "../../../../contracts/fixtures/admin.setConfig.request.json" with {
  type: "json",
};
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

const variable = "TEST_SETTINGS_EDGE_DB_URL";
const url =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;

Deno.test({
  name:
    "M9-11 PostgreSQL-backed Edge enforces scoped, versioned settings and the billing lock",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    try {
      const handler = createOpsCommandHandler(
        {
          authenticate(request) {
            const auth = request.headers.get("authorization");
            if (!auth) return Promise.resolve({ kind: "anonymous" });
            return Promise.resolve({
              kind: "authenticated",
              actorId: auth === "moderator"
                ? "90900000-0000-4000-8000-000000000003"
                : "90900000-0000-4000-8000-000000000001",
              aal: "aal2",
              verifiedMfaTime: new Date(
                Date.now() - (auth === "stale" ? 360_000 : 1000),
              ).toISOString(),
            });
          },
          callCommand: createOpsCommandCaller(sql),
          allowedOrigins: [],
          log: () => {},
        },
        (_request, permission) =>
          Promise.resolve(permission === "FLAGS_MANAGE"),
      );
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

      equal((await send(flag, "")).status, 401);
      equal((await send(config, "stale")).status, 403);
      equal((await send(flag, "moderator")).status, 403);
      equal(
        (await send({
          ...flag,
          payload: { ...flag.payload, environment: "staging" },
        })).status,
        400,
      );
      const otherEnvironment = await send({
        ...flag,
        ...fresh(),
        aggregate_id: "91100000-0000-4000-8000-000000000122",
      });
      equal(otherEnvironment.status, 403);
      const locked = await send({
        ...flag,
        ...fresh(),
        aggregate_id: "91100000-0000-4000-8000-000000000121",
        payload: { ...flag.payload, enabled: true },
      });
      equal(locked.status, 409);

      const changedFlag = await send(flag);
      equal(changedFlag.status, 200, JSON.stringify(changedFlag.data));
      equal(changedFlag.data.version, 2);
      equal(
        (await send(flag)).data.audit_event_id,
        changedFlag.data.audit_event_id,
      );
      equal(
        (await send({ ...flag, ...fresh() })).data.error.code,
        "VERSION_CONFLICT",
      );

      for (const key of ["billing_approved", "trial_duration_days"]) {
        const change = await send({
          ...config,
          ...fresh(),
          payload: { ...config.payload, key },
        });
        equal(change.status, 409);
      }
      equal(
        (await send({
          ...config,
          ...fresh(),
          payload: { ...config.payload, value: "48" },
        })).status,
        400,
      );
      equal(
        (await send({
          ...config,
          ...fresh(),
          payload: { ...config.payload, value: 169 },
        })).status,
        400,
      );
      const changedConfig = await send(config);
      equal(changedConfig.status, 200, JSON.stringify(changedConfig.data));
      equal(changedConfig.data.version, 2);
      equal(
        (await send(config)).data.audit_event_id,
        changedConfig.data.audit_event_id,
      );
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
