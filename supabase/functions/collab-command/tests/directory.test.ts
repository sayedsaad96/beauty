import { deepEqual, equal, rejects } from "node:assert/strict";
import { createCollabCommandHandler } from "../handler.ts";
import { signDirectoryProfile } from "../db.ts";

Deno.test("directory routes validate authentication, bounds and envelope", async () => {
  const id = crypto.randomUUID();
  let calls = 0;
  const handler = createCollabCommandHandler({
    authenticate: (r) =>
      Promise.resolve(
        r.headers.has("authorization")
          ? { kind: "authenticated", actorId: id, aal: "aal1" }
          : { kind: "anonymous" },
      ),
    callCommand: (_name, _ctx, request) => {
      calls++;
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: id,
        state: "RESULTS",
        version: 1,
        next_action: "{}",
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  });
  const base = {
    request_id: id,
    idempotency_key: id,
    aggregate_id: null,
    expected_version: null,
  };
  const submit = (body: object, auth = true) =>
    handler(
      new Request("https://example.test", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(auth ? { authorization: "Bearer test" } : {}),
        },
        body: JSON.stringify(body),
      }),
    );
  const search = {
    ...base,
    command: "directory.search",
    payload: { brand_id: id, limit: 20, offset: 200 },
  };
  const guest = await submit(search, false);
  equal(guest.status, 403);
  equal((await guest.json()).error.code, "FORBIDDEN_SCOPE");
  equal((await submit(search)).status, 200);
  equal(
    (await submit({ ...search, payload: { brand_id: id, limit: 21 } })).status,
    400,
  );
  equal(
    (await submit({ ...search, payload: { brand_id: id, offset: 201 } }))
      .status,
    400,
  );
  equal((await submit({ ...search, aggregate_id: id })).status, 400);
  const profile = {
    ...base,
    command: "directory.profile",
    payload: { brand_id: id, model_user_id: id, portfolio_offset: 200 },
  };
  equal((await submit(profile)).status, 200);
  equal(
    (await submit({
      ...profile,
      payload: { brand_id: id, model_user_id: id, portfolio_offset: 201 },
    })).status,
    400,
  );
  equal(calls, 2);
});

Deno.test("directory profile signs private paths and fails closed", async () => {
  const calls: unknown[] = [];
  const storage = {
    createReadUrl: (bucket: string, path: string, ttl: number) => {
      calls.push([bucket, path, ttl]);
      return Promise.resolve(`https://example.test/${path}`);
    },
  };
  const result = {
    request_id: crypto.randomUUID(),
    entity_id: crypto.randomUUID(),
    state: "AVAILABLE",
    version: 1,
    audit_event_id: crypto.randomUUID(),
    next_action: JSON.stringify({
      profile: {
        name: "Model",
        profile_photo_path: "photo",
        portfolio: [{ id: "one", thumbnail_path: "thumb", caption: "Work" }],
      },
    }),
  };
  const signed = await signDirectoryProfile(result, storage);
  deepEqual(JSON.parse(signed.next_action!), {
    profile: {
      name: "Model",
      profile_photo_url: "https://example.test/photo",
      portfolio: [{
        id: "one",
        caption: "Work",
        thumbnail_url: "https://example.test/thumb",
      }],
    },
  });
  deepEqual(calls, [["model-media", "thumb", 60], [
    "model-media",
    "photo",
    60,
  ]]);
  await rejects(() =>
    signDirectoryProfile(result, {
      createReadUrl: () => Promise.reject(new Error("storage failed")),
    })
  );
  await rejects(() =>
    signDirectoryProfile({
      ...result,
      next_action: JSON.stringify({
        profile: { portfolio: [{ thumbnail_path: "thumb" }] },
      }),
    }, storage)
  );
});
