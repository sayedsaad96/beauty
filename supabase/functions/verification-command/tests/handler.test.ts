import { equal } from "node:assert/strict";
import { createVerificationCommandHandler } from "../handler.ts";

const actor = "90000000-0000-4000-8000-000000000010";

function request(body: object, authorized = true) {
  return new Request("http://localhost/verification-command", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      ...(authorized ? { authorization: "Bearer test" } : {}),
    },
    body: JSON.stringify(body),
  });
}

function envelope(payload: object = {}) {
  return {
    command: "verification.start",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: null,
    expected_version: null,
    payload,
  };
}

Deno.test("verification start accepts an authenticated model with an empty payload", async () => {
  let calls = 0;
  const handler = createVerificationCommandHandler({
    authenticate: (request) =>
      Promise.resolve(
        request.headers.has("authorization")
          ? { kind: "authenticated", actorId: actor, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (name, context, submitted) => {
      calls++;
      equal(name, "verification.start");
      equal(context.principal.kind, "authenticated");
      return Promise.resolve({
        request_id: submitted.request_id,
        entity_id: actor,
        state: "PENDING",
        version: 1,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  equal((await handler(request(envelope()))).status, 200);
  equal((await handler(request(envelope({ result: "PASSED" })))).status, 400);
  equal((await handler(request(envelope(), false))).status, 401);
  equal(calls, 1);
});
