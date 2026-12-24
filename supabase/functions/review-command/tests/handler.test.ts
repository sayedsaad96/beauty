import { equal } from "node:assert/strict";
import { createReviewCommandHandler } from "../handler.ts";
import { CommandError } from "../../_shared/errors.ts";

Deno.test("collaboration review validates authentication and input", async () => {
  const id = crypto.randomUUID();
  let calls = 0;
  const handler = createReviewCommandHandler({
    authenticate: (request) => {
      if (request.headers.get("authorization") !== "Bearer valid") {
        throw new CommandError("UNAUTHENTICATED", "INVALID_ACCESS_TOKEN");
      }
      return Promise.resolve({
        kind: "authenticated",
        actorId: id,
        aal: "aal1",
      });
    },
    callCommand: (_name, _context, request) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: id,
        state: "SUBMITTED_HIDDEN",
        version: 2,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const body = {
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    command: "review.submitCollaboration",
    aggregate_id: id,
    expected_version: 1,
    payload: { rating: 5, comment: "Good" },
  };
  const send = (value: object, token = "valid") =>
    handler(
      new Request("https://example.test", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(value),
      }),
    );
  equal((await send(body, "invalid")).status, 401);
  for (
    const change of [
      { aggregate_id: null },
      { expected_version: null },
      { payload: { rating: 0 } },
      { payload: { rating: 5.5 } },
      { payload: { rating: 5, comment: "x".repeat(1001) } },
      { payload: { rating: 5, extra: true } },
    ]
  ) {
    equal((await send({ ...body, ...change })).status, 400);
  }
  equal((await send(body)).status, 200);
  equal(calls, 1);
});
