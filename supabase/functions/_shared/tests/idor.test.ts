// AT-49, AT-22, AT-20, AT-27: Adversarial Edge gateway / IDOR / principal isolation tests.
import assert from "node:assert/strict";
import { requireMfa, type VerifiedPrincipal } from "../auth.ts";
import { type CommandRoute, createCommandHandler } from "../command.ts";
import { CommandError } from "../errors.ts";
import type { RequestBody } from "../validate.ts";

const UUID_1 = "11111111-1111-4111-8111-111111111111";
const UUID_2 = "22222222-2222-4222-8222-222222222222";
const BRAND_A = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const BRAND_B = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";

function envelope(command: string, aggregateId: string | null = null) {
  return {
    command,
    request_id: UUID_1,
    idempotency_key: UUID_2,
    aggregate_id: aggregateId,
    expected_version: aggregateId ? 1 : null,
    payload: {},
  };
}

function post(body: unknown, origin?: string): Request {
  const headers: Record<string, string> = {
    "content-type": "application/json",
  };
  if (origin) headers.origin = origin;
  return new Request("https://edge.test/command", {
    method: "POST",
    headers,
    body: JSON.stringify(body),
  });
}

function isEnvelope(value: unknown): value is RequestBody {
  return typeof value === "object" && value !== null && "command" in value &&
    "request_id" in value;
}

Deno.test("AT-49 rejects unauthenticated caller on authenticated route", async () => {
  const routes = new Map<string, CommandRoute>([
    [
      "brand.updateProfile",
      { principals: ["authenticated"], validate: isEnvelope },
    ],
  ]);
  const handler = createCommandHandler(routes, {
    authenticate: () => Promise.resolve({ kind: "anonymous" }),
    callCommand: () => {
      throw new Error("must not reach SQL layer");
    },
    allowedOrigins: [],
    log: () => {},
  });

  const res = await handler(post(envelope("brand.updateProfile", BRAND_A)));
  assert.equal(res.status, 401);
  const body = await res.json();
  assert.equal(body.error.code, "UNAUTHENTICATED");
});

Deno.test("AT-49 AT-57 rejects AAL1 and stale MFA on admin routes", async () => {
  const routes = new Map<string, CommandRoute>([
    [
      "admin.restrictAccount",
      {
        principals: ["authenticated"],
        validate: isEnvelope,
        mfa: { maxAgeSeconds: 300 },
      },
    ],
  ]);
  let current: VerifiedPrincipal = {
    kind: "authenticated",
    actorId: UUID_1,
    aal: "aal1",
  };
  const handler = createCommandHandler(routes, {
    authenticate: () => Promise.resolve(current),
    callCommand: () => {
      throw new Error("must not execute without fresh aal2");
    },
    allowedOrigins: [],
    log: () => {},
  });

  const aal1 = await handler(post(envelope("admin.restrictAccount", UUID_2)));
  assert.equal(aal1.status, 403);
  assert.equal((await aal1.json()).error.code, "MFA_REQUIRED");

  current = {
    kind: "authenticated",
    actorId: UUID_1,
    aal: "aal2",
    verifiedMfaTime: new Date(Date.now() - 600_000).toISOString(),
  };
  const stale = await handler(post(envelope("admin.restrictAccount", UUID_2)));
  assert.equal(stale.status, 403);
  assert.equal((await stale.json()).error.code, "MFA_REQUIRED");

  assert.throws(() => requireMfa({ kind: "anonymous" }), CommandError);
});

Deno.test("AT-49 AT-20 AT-22 AT-27 blocks cross-tenant IDOR and isolates sequential actors", async () => {
  const seenActors: string[] = [];
  const routes = new Map<string, CommandRoute>([
    [
      "crm.addNote",
      { principals: ["authenticated"], validate: isEnvelope },
    ],
  ]);
  const actors: VerifiedPrincipal[] = [
    { kind: "authenticated", actorId: UUID_1, aal: "aal1" },
    { kind: "authenticated", actorId: UUID_2, aal: "aal1" },
  ];
  let idx = 0;

  const handler = createCommandHandler(routes, {
    authenticate: () => Promise.resolve(actors[idx++]),
    callCommand: (_name, context, req) => {
      if (context.principal.kind !== "authenticated") {
        throw new CommandError("UNAUTHENTICATED", "UNAUTHENTICATED");
      }
      seenActors.push(context.principal.actorId);
      // Actor 1 owns BRAND_A only; requesting BRAND_B must return FORBIDDEN_SCOPE.
      if (
        context.principal.actorId === UUID_1 && req.aggregate_id === BRAND_B
      ) {
        return Promise.resolve({
          ok: false,
          error: {
            code: "FORBIDDEN_SCOPE",
            message_key: "BRAND_SCOPE_DENIED",
            retryable: false,
          },
        });
      }
      return Promise.resolve({
        ok: true,
        data: {
          request_id: req.request_id,
          entity_id: req.aggregate_id,
          state: "UPDATED",
          version: 2,
          next_action: null,
          audit_event_id: UUID_1,
        },
      });
    },
    allowedOrigins: [],
    log: () => {},
  });

  const denied = await handler(post(envelope("crm.addNote", BRAND_B)));
  assert.equal(denied.status, 403);
  assert.equal((await denied.json()).error.code, "FORBIDDEN_SCOPE");

  const allowed = await handler(post(envelope("crm.addNote", BRAND_B)));
  assert.equal(allowed.status, 200);
  assert.deepEqual(seenActors, [UUID_1, UUID_2]);
});

Deno.test("AT-49 rejects disallowed Origin header and non-POST methods", async () => {
  const routes = new Map<string, CommandRoute>([
    [
      "brand.updateProfile",
      { principals: ["authenticated"], validate: isEnvelope },
    ],
  ]);
  const handler = createCommandHandler(routes, {
    authenticate: () =>
      Promise.resolve({ kind: "authenticated", actorId: UUID_1, aal: "aal1" }),
    callCommand: () => {
      throw new Error("unreachable");
    },
    allowedOrigins: ["https://admin.beauty.example"],
    log: () => {},
  });

  const badOrigin = await handler(
    post(envelope("brand.updateProfile", BRAND_A), "https://evil.example"),
  );
  assert.equal(badOrigin.status, 403);

  const getRes = await handler(
    new Request("https://edge.test/command", { method: "GET" }),
  );
  assert.equal(getRes.status, 405);
});
