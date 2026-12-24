import { deepEqual, equal } from "node:assert/strict";
import { createCollabCommandHandler } from "../handler.ts";

const agreementId = "61200000-0000-4000-8000-000000000031";
const actorId = "60300000-0000-4000-8000-000000000001";

Deno.test("M6-12 phone-share commands require an agreement version and do not log revealed contact", async () => {
  const calls: string[] = [];
  const logs: Record<string, unknown>[] = [];
  const handler = createCollabCommandHandler({
    authenticate: () =>
      Promise.resolve({ kind: "authenticated", actorId, aal: "aal1" }),
    callCommand: (name, context, request) => {
      calls.push(name);
      equal(name, context.scope);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: agreementId,
        state: name === "collab.revealContact"
          ? "REVEALED"
          : name === "collab.revokePhoneShare"
          ? "REVOKED"
          : "GRANTED",
        version: 2,
        next_action: name === "collab.revealContact"
          ? JSON.stringify({
            phone_e164: "+12025550181",
            whatsapp_url: "https://wa.me/12025550181",
          })
          : null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: (entry) => logs.push(entry),
  });
  const send = (command: string, body: Record<string, unknown> = {}) =>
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
          aggregate_id: agreementId,
          expected_version: 1,
          payload: body,
        }),
      }),
    );

  const grant = await send("collab.grantPhoneShare");
  equal(grant.status, 200);
  equal(grant.headers.get("cache-control"), "no-store");
  equal((await send("collab.revokePhoneShare")).status, 200);
  const reveal = await send("collab.revealContact");
  equal(reveal.status, 200);
  deepEqual(JSON.parse((await reveal.json()).next_action), {
    phone_e164: "+12025550181",
    whatsapp_url: "https://wa.me/12025550181",
  });
  equal((await send("collab.revealContact", { extra: true })).status, 400);
  equal(
    (await send("collab.revealContact", {})).headers.get("cache-control"),
    "no-store",
  );
  deepEqual(calls, [
    "collab.grantPhoneShare",
    "collab.revokePhoneShare",
    "collab.revealContact",
    "collab.revealContact",
  ]);
  equal(
    logs.some((entry) => JSON.stringify(entry).includes("+12025550181")),
    false,
  );
});
