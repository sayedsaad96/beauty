import { deepEqual, equal, match } from "node:assert/strict";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createAccountCommandCaller } from "../../account-command/db.ts";
import { createAccountCommandHandler } from "../../account-command/handler.ts";
import { createPushTokenProtector } from "../../account-command/push_token.ts";
import { createMediaCommandCaller } from "../../media-command/db.ts";
import { createMediaCommandHandler } from "../../media-command/handler.ts";
import type { StorageAdapter } from "../../media-command/storage.ts";
import { createCollabCommandCaller } from "../db.ts";
import { createCollabCommandHandler } from "../handler.ts";

const variable = "TEST_MODEL_EDGE_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;
const model = "60220000-0000-4000-8000-000000000001";
const other = "60220000-0000-4000-8000-000000000002";
const picture = Uint8Array.from(
  atob("UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA"),
  (value) => value.charCodeAt(0),
);

Deno.test({
  name:
    "AT-07/AT-24: register through private media, update a model, and publish a private open call",
  ignore: !databaseUrl,
  async fn() {
    const target = new URL(databaseUrl!);
    if (
      target.hostname !== "127.0.0.1" && target.hostname !== "localhost" &&
      target.hostname !== "[::1]"
    ) {
      throw new Error("Expected an isolated local database");
    }
    const sql = connectCommandDatabase(target.href);
    const uploads = new Set<string>();
    const objectUrl = (bucket: string, key: string) => {
      equal(bucket, "model-media");
      return `https://storage.example.invalid/${bucket}/${key}`;
    };
    const storage: StorageAdapter = {
      createUploadUrl(bucket, key) {
        uploads.add(objectUrl(bucket, key));
        return Promise.resolve(objectUrl(bucket, key));
      },
      createReadUrl: (bucket, key) => Promise.resolve(objectUrl(bucket, key)),
      download(bucket, key) {
        equal(uploads.has(objectUrl(bucket, key)), true);
        return Promise.resolve(picture);
      },
      upload: () =>
        Promise.reject(new Error("Model media must never be copied")),
      remove: () =>
        Promise.reject(
          new Error("The successful path does not remove its source"),
        ),
    };
    const authenticate: CommandDependencies["authenticate"] = (request) =>
      Promise.resolve({
        kind: "authenticated",
        actorId: request.headers.get("authorization") === "Bearer owner"
          ? model
          : other,
        aal: "aal1",
      });
    const base = { authenticate, allowedOrigins: [], log: () => {} };
    const account = createAccountCommandHandler(
      { ...base, callCommand: createAccountCommandCaller(sql) },
      createPushTokenProtector(),
    );
    const collab = createCollabCommandHandler({
      ...base,
      callCommand: createCollabCommandCaller(sql),
    });
    const media = createMediaCommandHandler({
      ...base,
      callCommand: createMediaCommandCaller(sql, storage),
    });
    const body = (
      command: string,
      payload: object,
      aggregate_id: string | null = null,
      expected_version: number | null = null,
    ) => ({
      command,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id,
      expected_version,
      payload,
    });
    async function post(
      handler: (request: Request) => Promise<Response>,
      payload: ReturnType<typeof body>,
      actor = "owner",
    ) {
      const response = await handler(
        new Request("https://local.example.invalid/command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(payload),
        }),
      );
      return { status: response.status, data: await response.json() };
    }
    try {
      const slot = await post(
        media,
        body("media.requestUpload", {
          owner_type: "MODEL",
          owner_id: model,
          bytes: picture.byteLength,
          mime: "image/webp",
        }),
      );
      equal(slot.status, 200, slot.data.error?.message_key);
      equal(uploads.size, 2);
      const asset = slot.data.entity_id;
      const ready = await post(media, body("media.finalize", {}, asset));
      equal(ready.status, 200, ready.data.error?.message_key);
      equal(ready.data.state, "READY");
      const signed = await post(
        media,
        body("media.signedRead", { rendition: "thumb" }, asset),
      );
      equal(signed.status, 200, signed.data.error?.message_key);
      match(signed.data.next_action, /\/model-media\//);
      equal(
        (await post(
          media,
          body("media.signedRead", { rendition: "thumb" }, asset),
          "other",
        )).status,
        403,
      );

      const registration = body("model.register", {
        display_name: "Test Model",
        date_of_birth: "1990-05-01",
        adult_declared: true,
        terms_document_id: "60220000-0000-4000-8000-000000000010",
        profile_photo_media_id: asset,
      });
      const registered = await post(account, registration);
      equal(registered.status, 200, registered.data.error?.message_key);
      deepEqual(await post(account, registration), registered);
      const updated = await post(
        account,
        body(
          "model.updateProfile",
          { bio: "Editorial" },
          model,
          registered.data.version,
        ),
      );
      equal(updated.status, 200, updated.data.error?.message_key);
      const open = await post(
        collab,
        body("model.setOpenCall", {
          is_active: true,
          project_types: ["Editorial"],
        }),
      );
      equal(open.status, 200, open.data.error?.message_key);
      equal(open.data.state, "ACTIVE");
      const saved = await post(
        media,
        body("model.portfolioUpsert", { media_asset_id: asset }),
      );
      equal(saved.status, 200, saved.data.error?.message_key);
      equal(saved.data.state, "VISIBLE");
    } finally {
      await sql.end();
    }
  },
});
