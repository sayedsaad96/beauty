import { equal } from "node:assert/strict";
import { createAccountCommandHandler } from "../handler.ts";

Deno.test("model commands validate and require an authenticated principal", async () => {
  const actor = crypto.randomUUID();
  let calls = 0;
  const handle = createAccountCommandHandler({
    authenticate: (request) =>
      Promise.resolve(
        request.headers.has("authorization")
          ? { kind: "authenticated", actorId: actor, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (name, context, request) => {
      calls++;
      equal(context.scope, name);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: actor,
        audit_event_id: crypto.randomUUID(),
        state: "ACTIVE",
        version: 1,
        next_action: null,
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, () => Promise.reject(new Error("Unexpected push token")));
  const register = {
    command: "model.register",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: null,
    expected_version: null,
    payload: {
      display_name: "Jane Doe",
      date_of_birth: "1990-01-01",
      adult_declared: true,
      terms_document_id: crypto.randomUUID(),
      profile_photo_media_id: crypto.randomUUID(),
    },
  };
  const update = {
    ...register,
    command: "model.updateProfile",
    aggregate_id: actor,
    expected_version: 1,
    payload: {
      bio: null,
      area_id: null,
      compensation_preference: null,
      work_types: ["EDITORIAL"],
      directory_visible: false,
    },
  };
  const submit = (body: unknown, auth = true) =>
    handle(
      new Request("https://beauty.invalid/account-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(auth ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(body),
      }),
    );
  equal((await submit(register, false)).status, 401);
  for (
    const invalid of [
      { ...register, aggregate_id: actor },
      { ...register, payload: { ...register.payload, adult_declared: false } },
      {
        ...register,
        payload: { ...register.payload, date_of_birth: "1990/01/01" },
      },
      { ...update, expected_version: null },
      { ...update, payload: {} },
      { ...update, payload: { date_of_birth: "1990-01-01" } },
      { ...update, payload: { eligibility_state: "ELIGIBLE" } },
      { ...update, payload: { profile_photo_media_id: null } },
    ]
  ) equal((await submit(invalid)).status, 400);
  equal(calls, 0);
  equal((await submit(register)).status, 200);
  equal((await submit(update)).status, 200);
  equal(calls, 2);
});
