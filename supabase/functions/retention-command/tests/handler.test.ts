import { deepEqual, equal } from "node:assert/strict";
import { createRetentionCommandHandler } from "../handler.ts";

Deno.test("save requires authentication and validates desired state before SQL", async () => {
  const actor = crypto.randomUUID();
  const target = crypto.randomUUID();
  const calls: unknown[] = [];
  const handler = createRetentionCommandHandler({
    authenticate: (r) =>
      Promise.resolve(
        r.headers.has("authorization")
          ? { kind: "authenticated", actorId: actor, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (name, context, request) => {
      calls.push({ name, context, payload: request.payload });
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: target,
        state: request.payload.saved ? "SAVED" : "UNSAVED",
        version: 1,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const body = {
    command: "portfolio.save",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: null,
    expected_version: null,
    payload: { target_type: "LOOK", target_id: target, saved: true },
  };
  const post = (value: object, authenticated = true) =>
    handler(
      new Request(
        "https://beauty.invalid/retention-command",
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            ...(authenticated ? { authorization: "Bearer test" } : {}),
          },
          body: JSON.stringify(value),
        },
      ),
    );
  equal((await post(body, false)).status, 401);
  for (
    const payload of [
      { target_type: "PORTFOLIO_ITEM", target_id: target, saved: true },
      { target_type: "LOOK", target_id: target, saved: "true" },
      { target_type: "BRAND", target_id: "invalid", saved: true },
      { target_type: "LOOK", target_id: target },
      { ...body.payload, actor_id: actor },
    ]
  ) equal((await post({ ...body, payload })).status, 400);
  equal((await post({ ...body, aggregate_id: target })).status, 400);
  equal((await post({ ...body, command: "share.createLink" })).status, 400);
  const save = await post(body);
  equal(save.status, 200);
  equal((await save.json()).state, "SAVED");
  const unsave = await post({
    ...body,
    payload: { ...body.payload, target_type: "BRAND", saved: false },
  });
  equal(unsave.status, 200);
  equal((await unsave.json()).state, "UNSAVED");
  equal(calls.length, 2);
  deepEqual(calls[0], {
    name: "portfolio.save",
    context: {
      principal: { kind: "authenticated", actorId: actor, aal: "aal1" },
      scope: "portfolio.save",
    },
    payload: body.payload,
  });
});
