import { equal } from "node:assert/strict";
import { createSafetyCommandHandler } from "../handler.ts";
import fixture from "../../../../contracts/fixtures/safety.report.request.json" with {
  type: "json",
};

Deno.test("home visit reports require an authenticated booking target before dispatch", async () => {
  let calls = 0;
  const handle = createSafetyCommandHandler({
    authenticate: (request) =>
      Promise.resolve(
        request.headers.has("authorization")
          ? { kind: "authenticated", actorId: crypto.randomUUID(), aal: "aal1" }
          : { kind: "anonymous" },
      ),
    allowedOrigins: [],
    log: () => {},
    callCommand: (command, context, request) => {
      calls++;
      equal(command, "safety.report");
      equal(context.scope, command);
      equal(request.payload.target_type, "BOOKING");
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: crypto.randomUUID(),
        version: 1,
        state: "LINKED_TO_CASE",
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
  });
  const send = (body: object, signedIn = true) =>
    handle(
      new Request("https://beauty.invalid/safety-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(signedIn ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(body),
      }),
    );
  equal((await send(fixture, false)).status, 401);
  equal(
    (await send({
      ...fixture,
      payload: { ...fixture.payload, target_type: "CASTING" },
    })).status,
    400,
  );
  equal((await send(fixture)).status, 200);
  equal(calls, 1);
});
