import { equal } from "node:assert/strict";
import { createOpsCommandHandler } from "../handler.ts";

Deno.test("dispute resolution requires fresh MFA and moderation permission", async () => {
  const id = crypto.randomUUID();
  let allowed = false;
  let calls = 0;
  const handler = createOpsCommandHandler({
    authenticate: (r) =>
      Promise.resolve({
        kind: "authenticated",
        actorId: id,
        aal: r.headers.get("authorization") === "aal1" ? "aal1" : "aal2",
        verifiedMfaTime: new Date(
          Date.now() -
            (r.headers.get("authorization") === "stale" ? 360000 : 1000),
        ).toISOString(),
      }),
    callCommand: (_name, _context, request) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: id,
        state: "RESOLVED",
        version: 2,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, (_request, permission) => {
    equal(permission, "MODERATION_DECIDE");
    return Promise.resolve(allowed);
  });
  const send = (auth: string, payload: object) =>
    handler(
      new Request("https://example.test", {
        method: "POST",
        headers: { "content-type": "application/json", authorization: auth },
        body: JSON.stringify({
          command: "admin.resolveDispute",
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          aggregate_id: id,
          expected_version: 1,
          payload,
        }),
      }),
    );
  const payload = {
    dispute_id: id,
    action: "RESOLVE",
    resolution_code: "MUTUAL",
    reason_text: "Agreed",
  };
  equal((await send("aal1", payload)).status, 403);
  equal((await send("stale", payload)).status, 403);
  equal((await send("aal2", payload)).status, 403);
  allowed = true;
  equal(
    (await send("aal2", { dispute_id: id, action: "RESOLVE" })).status,
    400,
  );
  equal((await send("aal2", payload)).status, 200);
  equal(calls, 1);
});
