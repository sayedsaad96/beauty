import { equal } from "node:assert/strict";
import { fail } from "../../_shared/envelope.ts";
import { createCollabCommandHandler } from "../handler.ts";

const id = crypto.randomUUID();
const terms = {
  model_window: {
    starts_at: "2031-05-01T10:00:00Z",
    ends_at: "2031-05-01T12:00:00Z",
  },
  venue: { type: "STUDIO", name: "Studio", address_text: "Cairo" },
  compensation: {
    type: "PAID",
    payer: "BRAND",
    payee: "MODEL",
    amount: 500,
    currency: "EGP",
    due_at: "2031-05-02T10:00:00Z",
  },
  deliverables: [],
  responsibilities: { brand: ["Venue"], model: ["Attend"] },
  rights: [{ scope: "PORTFOLIO", allowed: true, limits: {} }],
};

Deno.test("application and agreement routes validate canonical M6 payloads", async () => {
  const routes: string[] = [];
  const handler = createCollabCommandHandler({
    authenticate: () =>
      Promise.resolve({ kind: "authenticated", actorId: id, aal: "aal1" }),
    callCommand: (name, context, request) => {
      routes.push(name);
      equal(name, context.scope);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: id,
        state: "DRAFT",
        version: 1,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const send = (body: object) =>
    handler(
      new Request("https://beauty.invalid/command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          authorization: "Bearer test",
        },
        body: JSON.stringify(body),
      }),
    );
  const envelope = {
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: null,
    expected_version: null,
  };

  equal(
    (await send({
      ...envelope,
      command: "casting.apply",
      payload: { casting_id: id, note: null },
    })).status,
    200,
  );
  equal(
    (await send({
      ...envelope,
      command: "casting.inviteModel",
      payload: { casting_id: id, model_user_id: crypto.randomUUID(), terms },
    })).status,
    200,
  );
  equal(
    (await send({
      ...envelope,
      command: "casting.respondToApplication",
      aggregate_id: id,
      expected_version: 1,
      payload: { action: "SHORTLIST" },
    })).status,
    200,
  );
  equal(
    (await send({
      ...envelope,
      command: "collaboration.offerOrCounter",
      aggregate_id: id,
      expected_version: 1,
      payload: { terms },
    })).status,
    200,
  );
  equal(
    (await send({
      ...envelope,
      command: "collaboration.approveTerms",
      aggregate_id: id,
      expected_version: 1,
      payload: { agreement_version_id: crypto.randomUUID() },
    })).status,
    200,
  );
  equal(
    (await send({
      ...envelope,
      command: "collaboration.confirmAgreement",
      aggregate_id: id,
      expected_version: 1,
      payload: { agreement_version_id: crypto.randomUUID() },
    })).status,
    200,
  );
  equal(
    (await send({
      ...envelope,
      command: "collaboration.offerOrCounter",
      aggregate_id: id,
      expected_version: 1,
      payload: { terms: { ...terms, extra: true } },
    })).status,
    400,
  );
  equal(
    (await send({
      ...envelope,
      command: "collaboration.approveTerms",
      aggregate_id: id,
      expected_version: 1,
      payload: {},
    })).status,
    400,
  );
  equal(
    (await send({
      ...envelope,
      command: "collaboration.confirmAgreement",
      aggregate_id: id,
      expected_version: 1,
      payload: {},
    })).status,
    400,
  );
  equal(routes.length, 6);
});

Deno.test("verification blockers keep the confirmation next action", async () => {
  const handler = createCollabCommandHandler({
    authenticate: () =>
      Promise.resolve({ kind: "authenticated", actorId: id, aal: "aal1" }),
    callCommand: () =>
      Promise.resolve(
        fail(
          "CONFIRMATION_BLOCKED",
          "VERIFICATION_REQUIRED",
          "START_VERIFICATION",
        ),
      ),
    allowedOrigins: [],
    log: () => {},
  });
  const response = await handler(
    new Request("https://beauty.invalid/command", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        authorization: "Bearer test",
      },
      body: JSON.stringify({
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
        command: "collaboration.confirmAgreement",
        aggregate_id: id,
        expected_version: 1,
        payload: { agreement_version_id: crypto.randomUUID() },
      }),
    }),
  );
  equal(response.status, 422);
  equal((await response.json()).next_action, "START_VERIFICATION");
});
