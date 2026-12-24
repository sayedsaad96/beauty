import { equal } from "node:assert/strict";
import { createCollabCommandHandler } from "../handler.ts";
import fixture from "../../../../contracts/fixtures/casting.publish.request.json" with {
  type: "json",
};

Deno.test("casting routes enforce draft and existing aggregate shapes", async () => {
  const id = crypto.randomUUID();
  let calls = 0;
  const handler = createCollabCommandHandler({
    authenticate: (r) =>
      Promise.resolve(
        r.headers.has("authorization")
          ? { kind: "authenticated", actorId: id, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (name, context, req) => {
      calls++;
      equal(name, context.scope);
      return Promise.resolve({
        request_id: req.request_id,
        entity_id: id,
        state: "DRAFT",
        version: 1,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const send = (body: object, auth = true) =>
    handler(
      new Request("https://example.test", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(auth ? { authorization: "token" } : {}),
        },
        body: JSON.stringify(body),
      }),
    );
  equal((await send(fixture, false)).status, 401);
  equal((await send(fixture)).status, 200);
  equal(
    (await send({
      ...fixture,
      aggregate_id: id,
      expected_version: 1,
      payload: {},
    })).status,
    200,
  );
  equal(
    (await send({ ...fixture, aggregate_id: id, expected_version: null }))
      .status,
    400,
  );
  equal((await send({ ...fixture, payload: {} })).status, 400);
  equal(
    (await send({
      ...fixture,
      payload: { ...fixture.payload, venue_type: "HOME" },
    })).status,
    400,
  );
  equal(
    (await send({
      ...fixture,
      payload: { ...fixture.payload, visibility: "PRIVATE" },
    })).status,
    400,
  );
  for (
    const command of [
      "casting.submitForReview",
      "casting.close",
      "casting.cancel",
    ]
  ) {
    equal(
      (await send({
        ...fixture,
        command,
        aggregate_id: id,
        expected_version: 1,
        payload: {},
      })).status,
      200,
    );
    equal(
      (await send({
        ...fixture,
        command,
        aggregate_id: id,
        expected_version: 1,
        payload: { extra: true },
      })).status,
      400,
    );
  }
  equal(calls, 5);
});

