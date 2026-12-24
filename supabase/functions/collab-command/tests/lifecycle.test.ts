import { equal } from "node:assert/strict";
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

Deno.test("M6-11 lifecycle routes validate every amendment and terminal command", async () => {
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
        state: "SCHEDULED",
        version: 2,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const send = (command: string, payload: object) =>
    handler(
      new Request("https://beauty.invalid/command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          authorization: "Bearer test",
        },
        body: JSON.stringify({
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          command,
          aggregate_id: id,
          expected_version: 1,
          payload,
        }),
      }),
    );
  const cancellation = {
    reason_code: "MODEL_UNAVAILABLE",
    reason_text: "Model cannot attend",
  };

  for (
    const [command, payload] of [
      ["collaboration.cancelAgreement", cancellation],
      ["collaboration.cancelSession", cancellation],
      ["collaboration.completeSession", {}],
      ["collaboration.amendAgreement", { terms }],
      ["collaboration.amendAgreement", {
        agreement_version_id: crypto.randomUUID(),
      }],
      ["collaboration.amendSession", {
        starts_at: "2031-05-03T10:00:00Z",
        ends_at: "2031-05-03T12:00:00Z",
        agreement_ids: [crypto.randomUUID()],
      }],
      ["collaboration.amendSession", {
        amendment_id: crypto.randomUUID(),
        agreement_id: crypto.randomUUID(),
        agreement_version_id: crypto.randomUUID(),
      }],
    ] as const
  ) {
    equal((await send(command, payload)).status, 200);
  }

  equal(
    (await send("collaboration.cancelAgreement", {
      reason_code: "MODEL_UNAVAILABLE",
      reason_text: "   ",
    })).status,
    400,
  );
  equal(
    (await send("collaboration.completeSession", { unexpected: true })).status,
    400,
  );
  equal(
    (await send("collaboration.amendAgreement", {
      agreement_version_id: crypto.randomUUID(),
      terms,
    })).status,
    400,
  );
  equal(
    (await send("collaboration.amendSession", {
      starts_at: "not-a-date",
      ends_at: "2031-05-03T12:00:00Z",
      agreement_ids: [crypto.randomUUID()],
    })).status,
    400,
  );
  equal(routes.length, 7);
});
