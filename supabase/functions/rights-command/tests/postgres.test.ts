import { deepEqual, equal, ok } from "node:assert/strict";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createJobStore } from "../../jobs-dispatch/db.ts";
import { createMediaCleanup } from "../../media-command/cleanup.ts";
import { createMediaCommandCaller } from "../../media-command/db.ts";
import { createMediaCommandHandler } from "../../media-command/handler.ts";
import type { StorageAdapter } from "../../media-command/storage.ts";
import { createRightsCommandCaller } from "../db.ts";
import { createRightsCommandHandler } from "../handler.ts";

const variable = "TEST_COLLAB_RIGHTS_EDGE_DB_URL";
const url = Deno.permissions.querySync({ name: "env", variable }).state ===
    "granted"
  ? Deno.env.get(variable)
  : undefined;
const brand = "60300000-0000-4000-8000-000000000001";
const one = "60500000-0000-4000-8000-000000000001";
const two = "60500000-0000-4000-8000-000000000002";
const session = "61200000-0000-4000-8000-000000000021";
const agreement = "61200000-0000-4000-8000-000000000031";
const versions = [
  "61200000-0000-4000-8000-000000000051",
  "61500000-0000-4000-8000-000000000062",
];
const items = [
  "61500000-0000-4000-8000-000000000031",
  "61500000-0000-4000-8000-000000000032",
];

Deno.test({
  name:
    "AT-08 and AT-30 Edge publication and withdrawal during copy remove only public generations",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const webp = Uint8Array.from(
      atob("UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA"),
      (character) => character.charCodeAt(0),
    );
    const objects = new Map<string, Uint8Array>([
      ["private-media/rights-615/1/full", webp],
      ["private-media/rights-615/1/thumb", webp],
    ]);
    const uploaded: string[] = [];
    const removed: string[][] = [];
    let onFullUpload: (() => Promise<void>) | undefined;
    const storage: StorageAdapter = {
      createUploadUrl: () => Promise.reject(new Error("Unexpected upload URL")),
      createReadUrl: () => Promise.reject(new Error("Unexpected read URL")),
      download: (bucket, path) => {
        const value = objects.get(`${bucket}/${path}`);
        return value
          ? Promise.resolve(value)
          : Promise.reject(new Error("Missing input"));
      },
      async upload(bucket, path, bytes) {
        const key = `${bucket}/${path}`;
        ok(!objects.has(key));
        uploaded.push(path);
        objects.set(key, bytes);
        if (path.endsWith("/full") && onFullUpload) {
          const hook = onFullUpload;
          onFullUpload = undefined;
          await hook();
        }
      },
      remove(bucket, paths) {
        equal(bucket, "public-portfolio");
        removed.push(paths);
        for (const path of paths) objects.delete(`${bucket}/${path}`);
        return Promise.resolve();
      },
    };
    const authenticate: CommandDependencies["authenticate"] = (request) =>
      Promise.resolve({
        kind: "authenticated",
        actorId: request.headers.get("authorization")!.slice(7),
        aal: "aal1",
      });
    const base = { authenticate, allowedOrigins: [], log: () => {} };
    const cleanup = createMediaCleanup(sql, storage);
    const rights = createRightsCommandHandler({
      ...base,
      callCommand: createRightsCommandCaller(sql, cleanup),
    });
    const media = createMediaCommandHandler({
      ...base,
      callCommand: createMediaCommandCaller(sql, storage),
    });
    const send = async (
      actor: string,
      command: string,
      id: string,
      version: number,
      payload: object,
    ) => {
      const handler = command === "portfolio.publish" ? media : rights;
      const response = await handler(
        new Request("http://127.0.0.1/command", {
          method: "POST",
          headers: {
            authorization: `Bearer ${actor}`,
            "content-type": "application/json",
          },
          body: JSON.stringify({
            command,
            aggregate_id: id,
            expected_version: version,
            request_id: crypto.randomUUID(),
            idempotency_key: crypto.randomUUID(),
            payload,
          }),
        }),
      );
      return { status: response.status, body: await response.json() };
    };
    const declareSubjects = (item: string) =>
      send(brand, "rights.changeOrReport", item, 1, {
        action: "DECLARE_SUBJECTS",
        session_id: session,
        model_user_ids: [one, two],
      });
    const publish = (item: string, ids: string[]) =>
      send(brand, "portfolio.publish", item, 2, {
        source: "COLLABORATION",
        agreement_version_ids: ids,
        photographer_rights_declared: true,
      });
    try {
      for (const item of items) {
        const declared = await declareSubjects(item);
        equal(
          declared.body.state,
          "SUBJECTS_DECLARED",
          JSON.stringify(declared.body),
        );
      }
      const incomplete = await publish(items[0], [versions[0]]);
      equal(incomplete.body.error.code, "CONTENT_RIGHTS_DENIED");
      equal(uploaded.length, 0, "denied prepare should never copy any bytes");
      const first = await publish(items[0], versions);
      equal(first.body.state, "PUBLISHED", JSON.stringify(first.body));
      const oldGeneration = uploaded[0].split("/")[0];
      equal(objects.has(`public-portfolio/${oldGeneration}/full`), true);
      onFullUpload = async () => {
        const withdrawal = await send(
          one,
          "rights.changeOrReport",
          agreement,
          1,
          {
            action: "WITHDRAW",
            scope: "PORTFOLIO",
            reason_text: "Synthetic withdrawal",
          },
        );
        equal(
          withdrawal.body.state,
          "WITHDRAWN",
          JSON.stringify(withdrawal.body),
        );
        equal("cleanup_generations" in withdrawal.body, false);
        deepEqual(removed[0], [
          `${oldGeneration}/full`,
          `${oldGeneration}/thumb`,
        ]);
        equal(objects.has(`public-portfolio/${oldGeneration}/full`), false);
        equal(objects.has(`public-portfolio/${oldGeneration}/thumb`), false);
      };
      const racing = await publish(items[1], versions);
      equal(racing.body.error.code, "CONTENT_RIGHTS_DENIED");
      const newGeneration = uploaded[2].split("/")[0];
      ok(newGeneration !== oldGeneration);
      const sweep = await createJobStore(sql, cleanup).sweep();
      equal(sweep.media_cleaned, 1);
      deepEqual(removed[1], [
        `${newGeneration}/full`,
        `${newGeneration}/thumb`,
      ]);
      deepEqual([...objects.keys()].sort(), [
        "private-media/rights-615/1/full",
        "private-media/rights-615/1/thumb",
      ]);
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
