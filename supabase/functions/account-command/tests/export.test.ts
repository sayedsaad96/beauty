import { equal } from "node:assert/strict";
import { createAccountCommandHandler } from "../handler.ts";

Deno.test("AT-42 account export validates and scopes the request before SQL", async () => {
  const user = crypto.randomUUID();
  let calls = 0;
  const handle = createAccountCommandHandler({
    authenticate: (request) =>
      Promise.resolve(
        request.headers.has("authorization")
          ? { kind: "authenticated", actorId: user, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (name, context, request) => {
      calls++;
      equal(name, "account.requestDataExport");
      equal(context.scope, name);
      equal(context.principal.kind, "authenticated");
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: crypto.randomUUID(),
        audit_event_id: crypto.randomUUID(),
        state: "REQUESTED",
        version: 1,
        next_action: null,
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, () => Promise.reject(new Error("Unexpected push token")));

  function submit(authenticated: boolean, payload: Record<string, unknown>) {
    return handle(
      new Request("https://beauty.invalid/account-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(authenticated ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify({
          command: "account.requestDataExport",
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          aggregate_id: null,
          expected_version: null,
          payload,
        }),
      }),
    );
  }

  equal((await submit(false, {})).status, 401);
  equal((await submit(true, { user_id: user })).status, 400);
  equal(calls, 0);
  const response = await submit(true, {});
  equal(response.status, 200);
  equal((await response.json()).state, "REQUESTED");
  equal(calls, 1);
});
