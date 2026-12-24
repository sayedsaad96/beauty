import { deepEqual, equal } from "node:assert/strict";
import assignCase from "../../../../contracts/fixtures/admin.assignCase.request.json" with {
  type: "json",
};
import decideCase from "../../../../contracts/fixtures/admin.decideCase.request.json" with {
  type: "json",
};
import moderateContent from "../../../../contracts/fixtures/admin.moderateContent.request.json" with {
  type: "json",
};
import { createOpsCommandHandler } from "../handler.ts";

Deno.test("moderation routes enforce permissions, fresh MFA and valid decisions", async () => {
  const permissions = new Set(["MODERATION_DECIDE"]);
  const calls: string[] = [];
  const handler = createOpsCommandHandler(
    {
      authenticate(request) {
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
      callCommand(name, context, request) {
        equal(context.scope, name);
        calls.push(name);
        return Promise.resolve({
          request_id: request.request_id,
          entity_id: request.aggregate_id!,
          state: name === "admin.assignCase" ? "IN_REVIEW" : "DECIDED",
          version: 2,
          next_action: null,
          audit_event_id: crypto.randomUUID(),
        });
      },
      allowedOrigins: [],
      log: () => {},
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
  const suspension = {
    ...decideCase,
    payload: { ...decideCase.payload, decision: "SUSPEND_ACCOUNT" },
  };
  const report = { ...assignCase, payload: { target_type: "REPORT" } };

  equal((await send(assignCase, "")).status, 401);
  equal((await send(decideCase, "aal1")).status, 403);
  equal((await send(moderateContent, "stale")).status, 403);
  equal((await send(report)).status, 400);
  equal((await send({ ...report, expected_version: null })).status, 200);
  equal((await send(suspension)).status, 403);
  permissions.add("ACCOUNT_RESTRICT");
  equal((await send(suspension)).status, 200);
  equal(
    (await send({
      ...suspension,
      payload: {
        ...suspension.payload,
        decision: "RESTRICT_SCOPE",
        scope: "ACCOUNT",
      },
    })).status,
    400,
  );
  const response = await send(moderateContent);
  equal(response.status, 200);
  equal(response.headers.get("Cache-Control"), "no-store");
  permissions.delete("MODERATION_DECIDE");
  equal((await send(assignCase)).status, 403);
  deepEqual(calls, [
    "admin.assignCase",
    "admin.decideCase",
    "admin.moderateContent",
  ]);
});
