import { deepEqual, equal, notEqual, ok } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createMediaCleanup } from "../cleanup.ts";
import { createMediaCommandCaller } from "../db.ts";
import { createMediaGateway } from "../gateway.ts";
import { createMediaCommandHandler } from "../handler.ts";
import { createStorageAdapter, type StorageAdapter } from "../storage.ts";

function env(name: string) {
  return Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
}

const databaseUrl = env("TEST_EDGE_COMMAND_DB_URL");
const storageUrl = env("TEST_MEDIA_SUPABASE_URL");
const rightsDocument = "20800000-0000-4000-8000-000000000051";
const firstActor = "20800000-0000-4000-8000-000000000001";
const secondActor = "20800000-0000-4000-8000-000000000002";
const firstBrand = "20800000-0000-4000-8000-000000000011";
const secondBrand = "20800000-0000-4000-8000-000000000012";
const jobToken = "a1".repeat(32);

function storageFixture() {
  const objects = new Map<string, Uint8Array>();
  const base = "https://storage.example.invalid";
  const path = (bucket: string, key: string) => `${bucket}/${key}`;
  const adapter: StorageAdapter = {
    createUploadUrl: (bucket, key) =>
      Promise.resolve(`${base}/${path(bucket, key)}`),
    createReadUrl: (bucket, key) =>
      Promise.resolve(`${base}/${path(bucket, key)}?download`),
    download: (bucket, key) => {
      const image = objects.get(path(bucket, key));
      return image
        ? Promise.resolve(image)
        : Promise.reject(new Error("Missing object"));
    },
    upload: (bucket, key, image) => {
      const object = path(bucket, key);
      if (objects.has(object)) {
        return Promise.reject(new Error("Object already exists"));
      }
      objects.set(object, image);
      return Promise.resolve();
    },
    remove: (bucket, keys) => {
      for (const key of keys) objects.delete(path(bucket, key));
      return Promise.resolve();
    },
  };
  return {
    adapter,
    put: (url: string, image: Uint8Array) => {
      objects.set(new URL(url).pathname.slice(1), image);
      return Promise.resolve();
    },
    readPublic: (key: string) =>
      Promise.resolve(objects.get(path("public-portfolio", key))),
  };
}

function localStorage(url: string) {
  const endpoint = new URL(url);
  if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
    throw new Error(
      "The media integration test requires an isolated local Storage URL",
    );
  }
  const key = env("TEST_MEDIA_STORAGE_API_KEY");
  if (!key) throw new Error("Missing local Storage fixture key");
  return {
    adapter: createStorageAdapter(endpoint.origin, key),
    async put(target: string, image: Uint8Array) {
      const signed = new URL(target);
      equal(signed.origin, endpoint.origin);
      const response = await fetch(signed, {
        method: "PUT",
        headers: { "content-type": "image/webp" },
        body: Uint8Array.from(image),
      });
      await response.body?.cancel();
      ok(response.ok, `Signed upload failed with ${response.status}`);
    },
    async readPublic(path: string) {
      const target = new URL(
        `/storage/v1/object/public/public-portfolio/${path}`,
        endpoint,
      );
      target.searchParams.set("cacheNonce", crypto.randomUUID());
      const response = await fetch(target);
      if (response.ok) return new Uint8Array(await response.arrayBuffer());
      await response.body?.cancel();
      ok(response.status === 400 || response.status === 404);
      return undefined;
    },
  };
}

Deno.test({
  name:
    `AT-07: publication copies, withdrawal and republish through PostgreSQL with ${
      storageUrl ? "local Supabase Storage" : "a Storage fixture"
    }`,
  ignore: !databaseUrl,
  async fn() {
    const supplied = storageUrl ? localStorage(storageUrl) : storageFixture();
    const uploadedPublic: string[] = [];
    let failRemoval = false;
    const storage: StorageAdapter = {
      ...supplied.adapter,
      async upload(bucket, path, bytes, mime) {
        await supplied.adapter.upload(bucket, path, bytes, mime);
        if (bucket === "public-portfolio" && path.endsWith("/full")) {
          uploadedPublic.push(path);
        }
      },
      remove(bucket, paths) {
        if (bucket === "public-portfolio" && failRemoval) {
          failRemoval = false;
          return Promise.reject(new Error("Simulated lost Storage removal"));
        }
        return supplied.adapter.remove(bucket, paths);
      },
    };
    const sql = connectCommandDatabase(databaseUrl!);
    const handler = createMediaCommandHandler({
      authenticate: (request) => {
        const bearer = request.headers.get("authorization");
        if (!bearer) return Promise.resolve({ kind: "anonymous" });
        return Promise.resolve({
          kind: "authenticated",
          actorId: bearer === "Bearer first" ? firstActor : secondActor,
          aal: "aal1",
        });
      },
      callCommand: createMediaCommandCaller(sql, storage),
      allowedOrigins: [],
      log: () => {},
    });
    const server = Deno.serve({
      hostname: "127.0.0.1",
      port: 0,
      onListen: () => {},
    }, createMediaGateway(handler, createMediaCleanup(sql, storage), jobToken));
    const endpoint = `http://127.0.0.1:${server.addr.port}/media-command`;
    const webp = Uint8Array.from(
      atob("UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA"),
      (character) => character.charCodeAt(0),
    );
    function request(
      command: string,
      payload: object,
      aggregate_id: string | null = null,
      expected_version: number | null = null,
    ) {
      return {
        command,
        payload,
        aggregate_id,
        expected_version,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
      };
    }
    async function post(body: ReturnType<typeof request>, actor: string) {
      const response = await fetch(endpoint, {
        method: "POST",
        headers: {
          authorization: `Bearer ${actor}`,
          "content-type": "application/json",
        },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(20_000),
      });
      return { status: response.status, body: await response.json() };
    }
    async function draft(brandId: string, actor: string) {
      const allocate = request("media.requestUpload", {
        owner_id: brandId,
        owner_type: "BRAND",
        bytes: webp.length,
        mime: "image/webp",
      });
      const upload = await post(allocate, actor);
      equal(upload.status, 200, upload.body.error?.message_key);
      const { full, thumb } = JSON.parse(upload.body.next_action);
      await Promise.all([supplied.put(full, webp), supplied.put(thumb, webp)]);
      const asset = upload.body.entity_id;
      equal(
        (await post(
          request("media.signedRead", { rendition: "full" }, asset),
          actor === "first" ? "second" : "first",
        )).status,
        403,
      );
      const finalized = await post(request("media.finalize", {}, asset), actor);
      equal(finalized.status, 200, finalized.body.error?.message_key);
      equal(finalized.body.state, "READY");
      const item = await post(
        request("portfolio.upsertItem", {
          brand_id: brandId,
          media_asset_id: asset,
          title: "Local identical look",
          caption: null,
          category_id: null,
          sort: 0,
        }),
        actor,
      );
      equal(item.status, 200, item.body.error?.message_key);
      return item.body.entity_id as string;
    }
    const rights = {
      legal_document_id: rightsDocument,
      all_subjects_consented: true,
      photographer_rights_declared: true,
    };

    try {
      const first = await draft(firstBrand, "first");
      const second = await draft(secondBrand, "second");
      const firstPublish = request("portfolio.publish", rights, first, 1);
      const published = await post(firstPublish, "first");
      equal(published.status, 200, published.body.error?.message_key);
      deepEqual(
        await post(
          { ...firstPublish, request_id: crypto.randomUUID() },
          "first",
        ),
        published,
      );
      const other = await post(
        request("portfolio.publish", rights, second, 1),
        "second",
      );
      equal(other.status, 200, other.body.error?.message_key);
      const [firstGeneration, secondGeneration] = uploadedPublic;
      equal(uploadedPublic.length, 2);
      notEqual(firstGeneration, secondGeneration);
      deepEqual(await supplied.readPublic(firstGeneration), webp);
      deepEqual(await supplied.readPublic(secondGeneration), webp);

      failRemoval = true;
      const hidden = await post(
        request("portfolio.hide", {}, first, published.body.version),
        "first",
      );
      equal(hidden.status, 200, hidden.body.error?.message_key);
      equal(hidden.body.state, "HIDDEN");
      const republished = await post(
        request("portfolio.publish", rights, first, hidden.body.version),
        "first",
      );
      equal(republished.status, 200, republished.body.error?.message_key);
      const currentGeneration = uploadedPublic[2];
      notEqual(currentGeneration, firstGeneration);

      const cleanup = () =>
        fetch(`${endpoint}/cleanup`, {
          method: "POST",
          headers: { authorization: `Bearer ${jobToken}` },
        });
      const removed = await cleanup();
      equal(removed.status, 200);
      equal((await removed.json()).completed, 1);
      equal((await (await cleanup()).json()).completed, 0);
      equal(await supplied.readPublic(firstGeneration), undefined);
      deepEqual(await supplied.readPublic(secondGeneration), webp);
      deepEqual(await supplied.readPublic(currentGeneration), webp);
    } finally {
      await server.shutdown();
      await sql.end();
    }
  },
});
