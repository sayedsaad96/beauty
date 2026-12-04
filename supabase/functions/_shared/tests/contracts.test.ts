import { deepStrictEqual, equal, match, notEqual } from "node:assert/strict";
import { fail, ok } from "../envelope.ts";
import { errorStatus, isRetryable } from "../errors.ts";
import { requestId } from "../request_id.ts";
import { corsHeaders } from "../cors.ts";

Deno.test("command envelopes retain canonical fields", () => {
  const result = {
    request_id: "id",
    entity_id: "entity",
    state: "OPEN",
    version: 1,
    next_action: null,
    audit_event_id: "audit",
  };
  deepStrictEqual(ok(result), result);
  const internal = { ...result, private_note: "not for clients" };
  deepStrictEqual(ok(internal), result);
  deepStrictEqual(fail("HOLD_EXPIRED", "hold.expired", "REBOOK_OR_REFUND"), {
    error: {
      code: "HOLD_EXPIRED",
      message_key: "hold.expired",
      retryable: false,
    },
    next_action: "REBOOK_OR_REFUND",
  });
  deepStrictEqual(fail("CONFLICT_RETRY", "retry"), {
    error: { code: "CONFLICT_RETRY", message_key: "retry", retryable: true },
  });
});
Deno.test("error statuses follow ADR-33", () => {
  for (
    const [code, status] of Object.entries(
      {
        VALIDATION_ERROR: 400,
        UNAUTHENTICATED: 401,
        FORBIDDEN_SCOPE: 403,
        MFA_REQUIRED: 403,
        NOT_TRUSTED: 403,
        NOT_FOUND: 404,
        VERSION_CONFLICT: 409,
        ILLEGAL_TRANSITION: 409,
        SLOT_UNAVAILABLE: 409,
        CASTING_FULL: 409,
        RATE_LIMITED: 429,
        CONFLICT_RETRY: 422,
        HOLD_EXPIRED: 422,
      } as const,
    )
  ) equal(errorStatus(code as Parameters<typeof errorStatus>[0]), status);
  equal(isRetryable("CONFLICT_RETRY"), true);
  equal(isRetryable("VALIDATION_ERROR"), false);
});
Deno.test("request IDs only preserve UUID inputs", () => {
  const id = "550e8400-e29b-41d4-a716-446655440000";
  equal(requestId(id), id);
  notEqual(requestId(id + "\n"), id + "\n");
  const replacement = requestId("forged\nheader");
  notEqual(replacement, "forged\nheader");
  match(
    replacement,
    /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i,
  );
});
Deno.test("CORS grants only exact explicit allowed origins", () => {
  const allowed = ["https://admin.example"];
  equal(
    corsHeaders("https://admin.example", allowed).get(
      "access-control-allow-origin",
    ),
    allowed[0],
  );
  equal(
    corsHeaders("https://evil.example", allowed).get(
      "access-control-allow-origin",
    ),
    null,
  );
  equal(
    corsHeaders("https://admin.example.evil", allowed).get(
      "access-control-allow-origin",
    ),
    null,
  );
  equal(
    corsHeaders("https://admin.example", []).get("access-control-allow-origin"),
    null,
  );
  equal(corsHeaders("https://admin.example", allowed).get("vary"), "Origin");
  match(
    corsHeaders("https://admin.example", allowed).get(
      "access-control-allow-headers",
    )!,
    /x-request-id/,
  );
});
