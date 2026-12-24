import { deepEqual, equal } from "node:assert/strict";
import { createBrandCommandHandler } from "../handler.ts";
Deno.test("brand routes validate authentication, payload, and checklist response", async () => {
  const actor = crypto.randomUUID();
  let calls = 0;
  const handle = createBrandCommandHandler({
    authenticate: (r) =>
      Promise.resolve(
        r.headers.has("authorization")
          ? { kind: "authenticated", actorId: actor, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (_name, _context, _request) => {
      calls++;
      return Promise.resolve({
        error: {
          code: "VALIDATION_ERROR",
          message_key: "BRAND_PUBLISH_INCOMPLETE",
          retryable: false,
          missing: ["ACTIVE_BRANCH_SERVICE"],
        },
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const body = {
    command: "brand.publish",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: crypto.randomUUID(),
    expected_version: null,
    payload: {},
  };
  const submit = (value: object, auth: boolean) =>
    handle(
      new Request("https://beauty.invalid/brand-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(auth ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(value),
      }),
    );
  equal((await submit(body, false)).status, 401);
  equal(
    (await submit({ ...body, payload: { owner_id: actor } }, true)).status,
    400,
  );
  const response = await submit(body, true);
  equal(response.status, 400);
  deepEqual((await response.json()).error.missing, ["ACTIVE_BRANCH_SERVICE"]);
  equal(calls, 1);
});
Deno.test("branch upsert validates the request before calling the gateway", async () => {
  let calls = 0;
  const handle = createBrandCommandHandler({
    authenticate: () =>
      Promise.resolve({
        kind: "authenticated",
        actorId: crypto.randomUUID(),
        aal: "aal1",
      }),
    callCommand: (_name, _context, request) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: crypto.randomUUID(),
        state: "ACTIVE",
        version: 1,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const body = {
    command: "branch.upsert",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: crypto.randomUUID(),
    expected_version: null,
    payload: { name: "Main" },
  };
  const submit = (value: object) =>
    handle(
      new Request("https://beauty.invalid/brand-command", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(value),
      }),
    );
  equal(
    (await submit({
      ...body,
      payload: { ...body.payload, owner_id: crypto.randomUUID() },
    })).status,
    400,
  );
  equal((await submit(body)).status, 200);
  equal(calls, 1);
});
Deno.test("resource conflicts pass response validation and expose IDs only", async () => {
  const { validateResponse } = await import("../../_shared/validate.ts");
  const conflictId = crypto.randomUUID();
  const response = {
    error: {
      code: "VALIDATION_ERROR",
      message_key: "RESOURCE_CAPACITY_CONFLICT",
      retryable: false,
      conflicts: [conflictId],
    },
  };
  deepEqual(validateResponse(response), response);
  let rejected = false;
  try {
    validateResponse({
      error: { ...response.error, conflicts: ["customer details"] },
    });
  } catch {
    rejected = true;
  }
  equal(rejected, true);
});
Deno.test("catalog routes reject unexpected payload fields and accept their contracts", async () => {
  const id = crypto.randomUUID();
  let calls = 0;
  const handle = createBrandCommandHandler({
    authenticate: () =>
      Promise.resolve({ kind: "authenticated", actorId: id, aal: "aal1" }),
    callCommand: (_name, _context, request) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: id,
        state: "ACTIVE",
        version: 1,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const inputs: Record<string, Record<string, unknown>> = {
    "branch.upsert": { name: "Main" },
    "branch.setHours": {
      branch_id: id,
      intervals: [{ weekday: 1, opens_at: "09:00", closes_at: "12:00" }],
    },
    "branch.setCoverage": {
      branch_id: id,
      zones: [{ area_id: id, travel_fee: 20, travel_buffer_min: 10 }],
    },
    "service.upsert": { name: "Makeup", category_id: id },
    "branchService.upsert": {
      branch_id: id,
      service_id: id,
      price_amount: 100,
      duration_min: 30,
      location_modes: ["IN_BRANCH"],
    },
    "policy.publishVersion": {
      cancellation_rules: {},
      reschedule_rules: {},
      refund_rules: {},
    },
    "resource.upsert": {
      branch_id: id,
      name: "Chair",
      resource_type: "CHAIR",
      capacity_units: 1,
    },
    "resource.setCapacityRules": {
      branch_id: id,
      branch_service_id: id,
      rules: [{ resource_type: "CHAIR", units_per_quantity: 1 }],
    },
    "timeBlock.upsert": {
      branch_id: id,
      start_at: "2026-12-12T10:00:00Z",
      end_at: "2026-12-12T11:00:00Z",
      reason_code: "BREAK",
    },
    "timeBlock.remove": { branch_id: id, time_block_id: id },
  };
  for (const [command, payload] of Object.entries(inputs)) {
    const base = {
      command,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: id,
      expected_version: null,
    };
    const submit = (p: object) =>
      handle(
        new Request("https://beauty.invalid/brand-command", {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ ...base, payload: p }),
        }),
      );
    equal(
      (await submit({ ...payload, injected: true })).status,
      400,
      `${command} rejects extra fields`,
    );
    equal(
      (await submit(payload)).status,
      200,
      `${command} accepts its contract`,
    );
  }
  equal(calls, Object.keys(inputs).length);
});

Deno.test("professional access requires an authenticated, versioned empty request", async () => {
  const brandId = crypto.randomUUID();
  let calls = 0;
  const handle = createBrandCommandHandler({
    authenticate: (request) =>
      Promise.resolve(
        request.headers.has("authorization")
          ? { kind: "authenticated", actorId: crypto.randomUUID(), aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (name, context, request) => {
      calls++;
      equal(name, "brand.requestProfessionalAccess");
      equal(context.scope, name);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: brandId,
        state: "PENDING_REVIEW",
        version: 2,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const body = {
    command: "brand.requestProfessionalAccess",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: brandId,
    expected_version: 1,
    payload: {},
  };
  const submit = (value: object, auth = true) =>
    handle(
      new Request("https://beauty.invalid/brand-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(auth ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(value),
      }),
    );
  equal((await submit(body, false)).status, 401);
  for (
    const invalid of [
      { ...body, aggregate_id: null },
      { ...body, aggregate_id: "invalid" },
      { ...body, expected_version: null },
      { ...body, expected_version: 0 },
      { ...body, expected_version: 1.5 },
      { ...body, payload: { state: "ACTIVE" } },
    ]
  ) equal((await submit(invalid)).status, 400);
  equal(calls, 0);
  const response = await submit(body);
  equal(response.status, 200);
  equal((await response.json()).entity_id, brandId);
  equal(calls, 1);
});
