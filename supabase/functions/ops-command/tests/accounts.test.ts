import { equal, ok } from "node:assert/strict";
import restrict from "../../../../contracts/fixtures/admin.restrictAccount.request.json" with {
  type: "json",
};
import unrestrict from "../../../../contracts/fixtures/admin.unrestrictAccount.request.json" with {
  type: "json",
};
import reveal from "../../../../contracts/fixtures/admin.revealSensitive.request.json" with {
  type: "json",
};
import { createOpsCommandHandler } from "../handler.ts";

Deno.test("AT-57 account operations enforce their own grants and fresh MFA", async () => {
  const permissions = new Set(["ACCOUNT_RESTRICT"]);
  const calls: string[] = [];
  const logs: Record<string, unknown>[] = [];
  const phone = "+12025550109";
  const handler = createOpsCommandHandler(
    {
      authenticate: (request) => {
        const auth = request.headers.get("authorization");
        if (!auth) return Promise.resolve({ kind: "anonymous" });
        return Promise.resolve({
          kind: "authenticated",
          actorId: crypto.randomUUID(),
          aal: auth === "aal1" ? "aal1" : "aal2",
          verifiedMfaTime: new Date(
            Date.now() - (auth === "stale" ? 360_000 : 1_000),
          )
            .toISOString(),
        });
      },
      callCommand: (name, context, request) => {
        equal(context.scope, name);
        calls.push(name);
        return Promise.resolve({
          request_id: request.request_id,
          entity_id: request.aggregate_id!,
          state: name === reveal.command ? "REVEALED" : "RESTRICTED",
          version: 1,
          next_action: name === reveal.command
            ? JSON.stringify({
              kind: "ACCOUNT_PHONE",
              value: phone,
              expires_at: new Date(Date.now() + 60_000),
            })
            : null,
          audit_event_id: crypto.randomUUID(),
        });
      },
      allowedOrigins: [],
      log: (event) => {
        logs.push(event);
      },
    },
    (_request, permission) =>
      Promise.resolve(permissions.has(permission ?? "")),
  );

  const send = (body: object, authorization = "aal2") =>
    handler(
      new Request("https://beauty.invalid/ops-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(authorization ? { authorization } : {}),
        },
        body: JSON.stringify(body),
      }),
    );

  equal((await send(restrict, "")).status, 401);
  equal((await send(restrict, "aal1")).status, 403);
  equal((await send(unrestrict, "stale")).status, 403);
  equal((await send(restrict)).status, 200);
  equal((await send(unrestrict)).status, 200);
  equal((await send(reveal)).status, 403);
  permissions.add("SENSITIVE_REVEAL");
  equal(
    (await send({ ...reveal, payload: { ...reveal.payload, reason_text: "" } }))
      .status,
    400,
  );
  const response = await send(reveal);
  equal(response.status, 200);
  equal(response.headers.get("Cache-Control"), "no-store");
  equal(JSON.parse((await response.json()).next_action).value, phone);
  equal(calls.length, 3);
  ok(!JSON.stringify(logs).includes(phone));
});
