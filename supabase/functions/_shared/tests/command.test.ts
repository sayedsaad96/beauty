// Gateway doubles implement the async production interfaces.
// deno-lint-ignore-file require-await
import { deepEqual, equal } from "node:assert/strict";
import type { VerifiedPrincipal } from "../auth.ts";
import { type CommandRoute, createCommandHandler } from "../command.ts";
import { anonymousRateLimit } from "../ratelimit.ts";
import { compileRequest } from "../validate.ts";

const qualifyRequest = compileRequest({
  $ref: "https://beauty.invalid/contracts/envelope.request.json",
});
const actorId = "10400000-0000-4000-8000-000000000001";

function submission(command: string, payload = {}) {
  return new Request("http://127.0.0.1/command", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      command,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: null,
      expected_version: null,
      payload,
    }),
  });
}

Deno.test("anonymous access is scoped to an allowlisted command and limited before SQL", async () => {
  let time = 100;
  let calls = 0;
  const routes = new Map<string, CommandRoute>([
    ["test.guest", {
      principals: ["anonymous"],
      validate: qualifyRequest,
      limitAnonymous: anonymousRateLimit(1, 1000, () => time),
    }],
    ["test.user", { principals: ["authenticated"], validate: qualifyRequest }],
  ]);
  const handle = createCommandHandler(routes, {
    authenticate: async () => ({ kind: "anonymous" }),
    callCommand: async (name, context, request) => {
      calls++;
      equal(name, "test.guest");
      deepEqual(context, {
        principal: { kind: "anonymous" },
        scope: "test.guest",
      });
      return {
        request_id: request.request_id,
        entity_id: actorId,
        audit_event_id: crypto.randomUUID(),
        state: "OK",
        version: 1,
        next_action: null,
      };
    },
    allowedOrigins: [],
    log: () => {},
  });
  equal((await handle(submission("test.user"))).status, 401);
  equal(
    (await handle(submission("test.guest", { actorId, aal: "aal2" }))).status,
    200,
  );
  equal((await handle(submission("test.guest"))).status, 429);
  time += 1000;
  equal((await handle(submission("test.guest"))).status, 200);
  equal(calls, 2);
});

Deno.test("provider and system principals cannot authorize user commands or each other's routes", async () => {
  const routes = new Map<string, CommandRoute>([
    ["test.provider", { principals: ["provider"], validate: qualifyRequest }],
    ["test.system", { principals: ["system_job"], validate: qualifyRequest }],
    ["test.user", { principals: ["authenticated"], validate: qualifyRequest }],
  ]);
  for (
    const principal of [
      { kind: "provider", provider: "fixture" },
      { kind: "system_job", job: "fixture" },
    ] satisfies VerifiedPrincipal[]
  ) {
    let calls = 0;
    const handle = createCommandHandler(routes, {
      authenticate: async () => principal,
      callCommand: async () => {
        calls++;
        throw new Error("Unexpected call");
      },
      allowedOrigins: [],
      log: () => {},
    });
    const wrongRoute = principal.kind === "provider"
      ? "test.system"
      : "test.provider";
    equal((await handle(submission(wrongRoute))).status, 403);
    equal(
      (await handle(
        submission("test.user", {
          principal_kind: "authenticated",
          actor_id: actorId,
        }),
      )).status,
      403,
    );
    equal(calls, 0);
  }
});

Deno.test("command size bounds and disabled flags stop requests before SQL", async () => {
  let calls = 0;
  const routes = new Map<string, CommandRoute>([
    ["test.feature", {
      principals: ["authenticated"],
      validate: qualifyRequest,
      readFeatureEnabled: async () => false,
    }],
  ]);
  const handle = createCommandHandler(routes, {
    authenticate: async () => ({ kind: "authenticated", actorId, aal: "aal1" }),
    callCommand: async () => {
      calls++;
      throw new Error("Unexpected call");
    },
    allowedOrigins: [],
    log: () => {},
  });
  const disabled = await handle(submission("test.feature"));
  equal((await disabled.json()).error.code, "FEATURE_DISABLED");
  equal(
    (await handle(submission("test.feature", { data: "a".repeat(65_536) })))
      .status,
    413,
  );
  equal(calls, 0);
});

Deno.test("a command requiring recent MFA stops missing or stale evidence before SQL", async () => {
  let principal: VerifiedPrincipal = {
    kind: "authenticated",
    actorId,
    aal: "aal1",
  };
  let calls = 0;
  const routes = new Map<string, CommandRoute>([
    ["test.mfa", {
      principals: ["authenticated"],
      validate: qualifyRequest,
      mfa: { maxAgeSeconds: 60 },
    }],
  ]);
  const handle = createCommandHandler(routes, {
    authenticate: async () => principal,
    callCommand: async () => {
      calls++;
      return {
        request_id: crypto.randomUUID(),
        entity_id: actorId,
        audit_event_id: crypto.randomUUID(),
        state: "OK",
        version: 1,
        next_action: null,
      };
    },
    allowedOrigins: [],
    log: () => {},
  });
  for (
    const evidence of [
      { kind: "authenticated", actorId, aal: "aal1" },
      { kind: "authenticated", actorId, aal: "aal2" },
      {
        kind: "authenticated",
        actorId,
        aal: "aal2",
        verifiedMfaTime: new Date(Date.now() - 120_000).toISOString(),
      },
    ] satisfies VerifiedPrincipal[]
  ) {
    principal = evidence;
    const response = await handle(submission("test.mfa"));
    equal(response.status, 403);
    equal((await response.json()).error.code, "MFA_REQUIRED");
  }
  equal(calls, 0);
  principal = {
    kind: "authenticated",
    actorId,
    aal: "aal2",
    verifiedMfaTime: new Date().toISOString(),
  };
  equal((await handle(submission("test.mfa"))).status, 200);
  equal(calls, 1);
});
