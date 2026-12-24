import { deepEqual, equal } from "node:assert/strict";
import { CommandError } from "../../_shared/errors.ts";
import { createLinkCommandHandler } from "../handler.ts";

Deno.test("guest links are view-only, validated and rate-limited before SQL", async () => {
  const entity = crypto.randomUUID();
  const rateCalls: string[] = [];
  const callScopes: string[] = [];
  const handler = createLinkCommandHandler({
    authenticate: () => Promise.resolve({ kind: "anonymous" }),
    callCommand: (name, context, request) => {
      equal(context.principal.kind, "anonymous");
      equal(context.scope, name);
      callScopes.push(name);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: entity,
        state: "PUBLIC",
        version: 1,
        next_action: null,
        audit_event_id: "",
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, {
    resolve: () => {
      rateCalls.push("resolve");
    },
    touch: () => {
      rateCalls.push("touch");
      throw new CommandError("RATE_LIMITED", "RATE_LIMITED");
    },
  });

  const post = (command: string, payload: object) =>
    handler(
      new Request("https://example.invalid/link-command", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({
          command,
          payload,
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          aggregate_id: null,
          expected_version: null,
        }),
      }),
    );
  equal(
    (await post("share.createLink", {
      target_type: "BRAND",
      target_id: entity,
    })).status,
    401,
  );
  equal((await post("share.resolve", { token: "invalid" })).status, 400);
  equal((await post("share.resolve", { token: "9f".repeat(24) })).status, 200);
  equal(
    (await post("attribution.touch", {
      kind: "DISCOVERY",
      brand_id: entity,
      campaign: "external",
    })).status,
    400,
  );
  equal(
    (await post("attribution.touch", { kind: "DISCOVERY", brand_id: entity }))
      .status,
    429,
  );
  deepEqual(rateCalls, ["resolve", "touch"]);
  deepEqual(callScopes, ["share.resolve"]);
});

Deno.test("model link requests accept model targets and optional brand context", async () => {
  const actor = crypto.randomUUID();
  const calls: string[] = [];
  const handler = createLinkCommandHandler({
    authenticate: () =>
      Promise.resolve({ kind: "authenticated", actorId: actor, aal: "aal1" }),
    callCommand: (name, _context, request) => {
      calls.push(name);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: actor,
        state: "ACTIVE",
        version: 1,
        next_action: null,
        audit_event_id: "",
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const post = (command: string, payload: object) =>
    handler(
      new Request("https://example.invalid/link-command", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({
          command,
          payload,
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          aggregate_id: null,
          expected_version: null,
        }),
      }),
    );
  equal(
    (await post("share.createLink", {
      target_type: "MODEL_PROFILE",
      target_id: actor,
    })).status,
    200,
  );
  equal(
    (await post("share.createLink", {
      target_type: "CASTING",
      target_id: actor,
    })).status,
    200,
  );
  equal(
    (await post("share.resolve", { token: "ab".repeat(24), brand_id: actor }))
      .status,
    200,
  );
  equal(
    (await post("share.resolve", { token: "ab".repeat(24), brand_id: "bad" }))
      .status,
    400,
  );
  deepEqual(calls, ["share.createLink", "share.createLink", "share.resolve"]);
});
