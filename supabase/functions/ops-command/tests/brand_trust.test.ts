import { equal } from "node:assert/strict";
import {
  createOpsCommandHandler,
  createStaffAccessReader,
} from "../handler.ts";

Deno.test("brand trust review requires recent MFA and live moderation permission", async () => {
  let permission = false;
  let calls = 0;
  const actorId = crypto.randomUUID();
  const target = crypto.randomUUID();
  const handle = createOpsCommandHandler({
    authenticate: (request) =>
      Promise.resolve(
        request.headers.get("authorization") === null
          ? { kind: "anonymous" }
          : {
            kind: "authenticated",
            actorId,
            aal: request.headers.get("authorization") === "aal1"
              ? "aal1"
              : "aal2",
            verifiedMfaTime: new Date(
              Date.now() - (request.headers.get("authorization") === "stale"
                ? 360_000
                : 1_000),
            ).toISOString(),
          },
      ),
    callCommand: (name, context, request) => {
      calls++;
      equal(name, "admin.reviewBrandTrust");
      equal(context.scope, name);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: target,
        state: "ACTIVE",
        version: 2,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, (_request, required) => {
    equal(required, "MODERATION_DECIDE");
    return Promise.resolve(permission);
  });
  const submit = (
    authorization: string | null,
    overrides: Record<string, unknown> = {},
  ) =>
    handle(
      new Request("https://beauty.invalid/ops-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(authorization ? { authorization } : {}),
        },
        body: JSON.stringify({
          command: "admin.reviewBrandTrust",
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          aggregate_id: target,
          expected_version: 1,
          payload: {
            decision: "APPROVE",
            reason_code: "REVIEW_COMPLETE",
            reason_text: "Checks passed",
          },
          ...overrides,
        }),
      }),
    );
  equal((await submit(null)).status, 401);
  equal((await submit("aal1")).status, 403);
  equal((await submit("stale")).status, 403);
  equal((await submit("aal2")).status, 403);
  permission = true;
  equal((await submit("aal2", { expected_version: 0 })).status, 400);
  equal((await submit("aal2", { aggregate_id: "invalid" })).status, 400);
  equal(
    (await submit("aal2", {
      payload: {
        decision: "APPROVE",
        reason_code: "REVIEW_COMPLETE",
        reason_text: "  ",
      },
    })).status,
    400,
  );
  equal(
    (await submit("aal2", {
      payload: {
        decision: "UNKNOWN",
        reason_code: "REVIEW_COMPLETE",
        reason_text: "Checks passed",
      },
    })).status,
    400,
  );
  equal((await submit("aal2")).status, 200);
  equal(calls, 1);
});

Deno.test("staff access reader checks requested permission", async () => {
  const reader = createStaffAccessReader(
    "https://beauty.invalid",
    "key",
    () =>
      Promise.resolve(Response.json([{ permissions: ["MODERATION_DECIDE"] }])),
  );
  const request = new Request("https://beauty.invalid", {
    headers: { authorization: "Bearer user" },
  });
  equal(await reader(request, "MODERATION_DECIDE"), true);
  equal(await reader(request), false);
});
