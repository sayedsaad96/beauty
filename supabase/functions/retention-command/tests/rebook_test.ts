import { equal } from "node:assert/strict";
import { createRetentionCommandHandler } from "../handler.ts";

Deno.test("rebook requires authentication and validates the source and dates", async () => {
  let calls = 0;
  const actor = crypto.randomUUID();
  const handler = createRetentionCommandHandler({
    authenticate: (r) =>
      Promise.resolve(
        r.headers.has("authorization")
          ? { kind: "authenticated", actorId: actor, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (_name, _context, request) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: crypto.randomUUID(),
        state: "DRAFT",
        version: 1,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const body = {
    command: "retention.rebookCollaboration",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: crypto.randomUUID(),
    expected_version: 1,
    payload: {
      starts_at: "2027-01-01T10:00:00Z",
      ends_at: "2027-01-01T11:00:00Z",
    },
  };
  const post = (value: object, auth = true) =>
    handler(
      new Request("https://beauty.invalid/retention-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(auth ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(value),
      }),
    );
  equal((await post(body, false)).status, 401);
  equal(
    (await post({ ...body, payload: { ...body.payload, rights: {} } })).status,
    400,
  );
  equal(
    (await post({
      ...body,
      payload: { ...body.payload, starts_at: "invalid" },
    })).status,
    400,
  );
  equal((await post({ ...body, aggregate_id: null })).status, 400);
  equal((await post(body)).status, 200);
  equal(calls, 1);
});
