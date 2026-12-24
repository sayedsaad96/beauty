import { equal } from "node:assert/strict";
import { createBrandCommandHandler } from "../handler.ts";
import request from "../../../../contracts/fixtures/crm.upsertCustomer.request.json" with {
  type: "json",
};

Deno.test("CRM gateway authenticates owner actions and rejects caller-provided account links", async () => {
  let calls = 0;
  const handler = createBrandCommandHandler({
    authenticate: (req) =>
      Promise.resolve(
        req.headers.has("authorization")
          ? { kind: "authenticated", actorId: crypto.randomUUID(), aal: "aal1" }
          : { kind: "anonymous" },
      ),
    allowedOrigins: [],
    log: () => {},
    callCommand: (name, context, incoming) => {
      calls++;
      equal(name, "crm.upsertCustomer");
      equal(context.scope, name);
      return Promise.resolve({
        request_id: incoming.request_id,
        entity_id: crypto.randomUUID(),
        version: 1,
        state: "SAVED",
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
  });
  const send = (body: object, authorized = true) =>
    handler(
      new Request("https://beauty.invalid/brand-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(authorized ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(body),
      }),
    );
  equal((await send(request, false)).status, 401);
  equal(
    (await send({
      ...request,
      payload: { ...request.payload, linked_user_id: crypto.randomUUID() },
    })).status,
    400,
  );
  equal((await send(request)).status, 200);
  equal(calls, 1);
});
