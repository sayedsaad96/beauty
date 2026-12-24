import { equal } from "node:assert/strict";
import { createCollabCommandHandler } from "../handler.ts";
import { createMediaCommandHandler } from "../../media-command/handler.ts";

Deno.test("model commands require authentication and validate payload and versions", async () => {
  let calls = 0;
  const actor = crypto.randomUUID();
  const deps = {
    authenticate: (r: Request) =>
      Promise.resolve(
        r.headers.has("authorization")
          ? {
            kind: "authenticated" as const,
            actorId: actor,
            aal: "aal1" as const,
          }
          : { kind: "anonymous" as const },
      ),
    callCommand: (
      _name: string,
      _context: unknown,
      request: { request_id: string },
    ) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: actor,
        state: "ACTIVE",
        version: 1,
        next_action: null,
        audit_event_id: crypto.randomUUID(),
      });
    },
    allowedOrigins: [],
    log: () => {},
  };
  const collab = createCollabCommandHandler(deps);
  const media = createMediaCommandHandler(deps);
  const submit = (handler: typeof collab, body: object, auth = true) =>
    handler(
      new Request("https://beauty.invalid/command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(auth ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(body),
      }),
    );
  const base = {
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: null,
    expected_version: null,
  };
  const open = {
    ...base,
    command: "model.setOpenCall",
    payload: { is_active: true },
  };
  equal((await submit(collab, open, false)).status, 401);
  equal(
    (await submit(collab, { ...open, payload: { is_active: "true" } })).status,
    400,
  );
  equal((await submit(collab, { ...open, aggregate_id: actor })).status, 400);
  equal((await submit(collab, open)).status, 200);
  const item = {
    ...base,
    command: "model.portfolioUpsert",
    payload: { media_asset_id: crypto.randomUUID() },
  };
  equal((await submit(media, { ...item, aggregate_id: actor })).status, 400);
  equal((await submit(media, { ...item, expected_version: 1 })).status, 400);
  equal(
    (await submit(media, {
      ...item,
      payload: { ...item.payload, is_hidden: "false" },
    })).status,
    400,
  );
  equal((await submit(media, item)).status, 200);
  equal(
    (await submit(media, { ...item, aggregate_id: actor, expected_version: 1 }))
      .status,
    200,
  );
  equal(calls, 3);
});
