// Gateway doubles implement the async production interfaces.
// deno-lint-ignore-file require-await
import { deepStrictEqual, equal, match } from "node:assert/strict";
import { createSystemCommandHandler } from "../handler.ts";
import { type CommandSuccess, fail } from "../../_shared/envelope.ts";

const actorId = "10300000-0000-4000-8000-000000000001";
const requestId = "10300000-0000-4000-8000-000000000101";
const key = "10300000-0000-4000-8000-000000000201";
const principal = { kind: "authenticated", actorId, aal: "aal1" } as const;
const envelope = {
  command: "system.ping",
  request_id: requestId,
  idempotency_key: key,
  aggregate_id: null,
  expected_version: null,
  payload: {},
};
const success: CommandSuccess = {
  request_id: requestId,
  entity_id: actorId,
  state: "OK",
  version: 1,
  next_action: null,
  audit_event_id: "10300000-0000-4000-8000-000000000301",
};

function post(
  body: unknown = envelope,
  token = true,
  origin?: string,
): Request {
  const headers = new Headers({ "content-type": "application/json" });
  if (token) headers.set("authorization", "Bearer verified-token");
  if (origin) headers.set("origin", origin);
  return new Request("http://localhost/system-command", {
    method: "POST",
    headers,
    body: JSON.stringify(body),
  });
}

Deno.test("valid ping forwards verified principal and scope to command", async () => {
  let calls = 0;
  const handler = createSystemCommandHandler({
    allowedOrigins: [],
    authenticate: async () => principal,
    callCommand: async (name, context, request) => {
      calls++;
      equal(name, "system.ping");
      deepStrictEqual(context, { principal, scope: "system.ping" });
      deepStrictEqual(request, envelope);
      return success;
    },
  });
  const response = await handler(post());
  equal(response.status, 200);
  deepStrictEqual(await response.json(), success);
  equal(calls, 1);
});

Deno.test("missing JWT is unauthenticated and never reaches SQL", async () => {
  let calls = 0;
  const handler = createSystemCommandHandler({
    allowedOrigins: [],
    authenticate: async () => ({ kind: "anonymous" as const }),
    callCommand: async () => {
      calls++;
      return success;
    },
  });
  const response = await handler(post(envelope, false));
  equal(response.status, 401);
  equal((await response.json()).error.code, "UNAUTHENTICATED");
  equal(calls, 0);
});

Deno.test("malformed JSON and invalid envelope never reach SQL", async () => {
  let calls = 0;
  const handler = createSystemCommandHandler({
    allowedOrigins: [],
    authenticate: async () => principal,
    callCommand: async () => {
      calls++;
      return success;
    },
  });
  const malformed = new Request("http://localhost/system-command", {
    method: "POST",
    headers: {
      authorization: "Bearer verified-token",
      "content-type": "application/json",
    },
    body: "{",
  });
  for (
    const request of [malformed, post({ ...envelope, idempotency_key: "bad" })]
  ) {
    const response = await handler(request);
    equal(response.status, 400);
    equal((await response.json()).error.code, "VALIDATION_ERROR");
  }
  equal(calls, 0);
});

Deno.test("body identity injection cannot impersonate a verified actor", async () => {
  let calls = 0;
  const handler = createSystemCommandHandler({
    allowedOrigins: [],
    authenticate: async () => principal,
    callCommand: async (_name, context) => {
      calls++;
      deepStrictEqual(context, { principal, scope: "system.ping" });
      return success;
    },
  });
  const response = await handler(
    post({ ...envelope, actor_id: "attacker-selected", role: "admin" }),
  );
  equal(response.status, 400);
  equal((await response.json()).error.code, "VALIDATION_ERROR");
  equal(calls, 0);
});

Deno.test("preflight CORS and unsupported methods do not call authentication or SQL", async () => {
  let authCalls = 0, sqlCalls = 0;
  const handler = createSystemCommandHandler({
    allowedOrigins: ["https://admin.example"],
    authenticate: async () => {
      authCalls++;
      return principal;
    },
    callCommand: async () => {
      sqlCalls++;
      return success;
    },
  });
  const preflight = await handler(
    new Request("http://localhost/system-command", {
      method: "OPTIONS",
      headers: {
        origin: "https://admin.example",
        "access-control-request-method": "POST",
      },
    }),
  );
  equal(preflight.ok, true);
  equal(
    preflight.headers.get("access-control-allow-origin"),
    "https://admin.example",
  );
  match(preflight.headers.get("access-control-allow-methods") ?? "", /POST/i);
  const forbiddenOrigin = await handler(
    new Request("http://localhost/system-command", {
      method: "OPTIONS",
      headers: { origin: "https://admin.example.evil" },
    }),
  );
  equal(forbiddenOrigin.headers.get("access-control-allow-origin"), null);
  const wrongMethod = await handler(
    new Request("http://localhost/system-command", { method: "GET" }),
  );
  equal(wrongMethod.status, 405);
  equal(authCalls, 0);
  equal(sqlCalls, 0);
});

Deno.test("AT-50: retry after a lost response returns original request and audit IDs", async () => {
  let stored: CommandSuccess | undefined;
  let effects = 0;
  const handler = createSystemCommandHandler({
    allowedOrigins: [],
    authenticate: async () => principal,
    callCommand: async (_name, _context, request) => {
      if (!stored) {
        effects++;
        stored = { ...success, request_id: request.request_id };
      }
      return stored;
    },
  });
  await handler(post()); // Simulate the client losing the first response.
  const retry = await handler(
    post({ ...envelope, request_id: "10300000-0000-4000-8000-000000000102" }),
  );
  equal(retry.status, 200);
  deepStrictEqual(await retry.json(), success);
  equal(effects, 1);
});

Deno.test("canonical command failures use the corresponding HTTP status", async () => {
  for (
    const [code, status] of [
      ["FORBIDDEN_SCOPE", 403],
      ["VERSION_CONFLICT", 409],
      ["RATE_LIMITED", 429],
      ["CONFLICT_RETRY", 422],
    ] as const
  ) {
    const failure = fail(code, "command.failed");
    const handler = createSystemCommandHandler({
      allowedOrigins: [],
      authenticate: async () => principal,
      callCommand: async () => failure,
    });
    const response = await handler(post());
    equal(response.status, status);
    deepStrictEqual(await response.json(), failure);
  }
});

Deno.test("AT-57: a backend error never exposes the database credential in the response or logs", async () => {
  const credential =
    "postgres://edge_command:fixture@database.example:6543/postgres";
  const logs: Record<string, unknown>[] = [];
  const handler = createSystemCommandHandler({
    allowedOrigins: [],
    authenticate: async () => principal,
    callCommand: async () => {
      throw new Error(credential);
    },
    log: (fields) => {
      logs.push(fields);
    },
  });
  const response = await handler(post());
  equal(response.status, 503);
  deepStrictEqual(
    await response.json(),
    fail("CONFLICT_RETRY", "COMMAND_TEMPORARILY_UNAVAILABLE"),
  );
  equal(logs.length, 1);
  equal(JSON.stringify(logs).includes(credential), false);
});
