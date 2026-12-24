import { equal } from "node:assert/strict";
import fixture from "../../../../contracts/fixtures/admin.reviewRecovery.request.json" with {
  type: "json",
};
import { createOpsCommandHandler } from "../handler.ts";

Deno.test("ownership review enforces fresh MFA and the recovery grant", async () => {
  let allowed = false;
  let calls = 0;
  const handler = createOpsCommandHandler({
    authenticate: (r) =>
      Promise.resolve({
        kind: "authenticated",
        actorId: crypto.randomUUID(),
        aal: r.headers.get("authorization") === "aal1" ? "aal1" : "aal2",
        verifiedMfaTime: new Date(
          Date.now() -
            (r.headers.get("authorization") === "stale" ? 360_000 : 1_000),
        ).toISOString(),
      }),
    callCommand: (name, context, request) => {
      calls++;
      equal(name, "admin.reviewRecovery");
      equal(context.scope, name);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: crypto.randomUUID(),
        state: "PENDING_SECOND_REVIEW",
        version: 2,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, (_request, permission) => {
    equal(permission, "RECOVERY_REVIEW");
    return Promise.resolve(allowed);
  });
  const send = (authorization: string) =>
    handler(
      new Request("https://beauty.invalid/ops-command", {
        method: "POST",
        headers: { authorization, "content-type": "application/json" },
        body: JSON.stringify(fixture),
      }),
    );
  equal((await send("aal1")).status, 403);
  equal((await send("stale")).status, 403);
  equal((await send("aal2")).status, 403);
  allowed = true;
  equal((await send("aal2")).status, 200);
  equal(calls, 1);
});
