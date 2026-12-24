import { executeAssetCommand } from "../assets.ts";
import type { StorageAdapter } from "../storage.ts";
import type { TransactionSql } from "npm:postgres@4.2.0";
const jpeg = new Uint8Array([
  0xff,
  0xd8,
  0xff,
  0xc0,
  0,
  8,
  8,
  0,
  2,
  0,
  3,
  1,
  0xff,
  0xda,
  0,
  2,
  1,
  2,
  0xff,
  0xd9,
]);
Deno.test("finalize rejects metadata and deletes only allocated originals after commit", async () => {
  const asset = {
    id: "a",
    bucket: "private-media",
    path_full: "a/full",
    path_thumb: "a/thumb",
    mime: "image/jpeg",
    bytes: jpeg.length,
    max_bytes: 100,
    status: "UPLOADING",
  };
  let transactions = 0, verified = "", removed = "";
  const tx = ((parts: TemplateStringsArray, ...args: unknown[]) => {
    const sql = parts.join("?");
    if (sql.includes("media_asset_context")) {
      return Promise.resolve([{ response: asset }]);
    }
    if (sql.includes("media_finalize")) {
      verified = String(args[1]);
      return Promise.resolve([{ response: { state: "REJECTED" } }]);
    }
    throw new Error("unexpected SQL");
  }) as unknown as TransactionSql;
  const run = async <T>(
    work: (tx: TransactionSql) => Promise<T>,
  ): Promise<T> => {
    transactions++;
    return await work(tx);
  };
  const storage: StorageAdapter = {
    createUploadUrl: () => Promise.resolve(""),
    createReadUrl: () => Promise.resolve(""),
    upload: () => Promise.resolve(),
    download: (_b, p) =>
      Promise.resolve(p.endsWith("full") ? new Uint8Array(jpeg.length) : jpeg),
    remove: (b, p) => {
      if (transactions !== 2) throw new Error("uncommitted");
      removed = `${b}:${p.join(",")}`;
      return Promise.resolve();
    },
  };
  await executeAssetCommand(
    "media.finalize",
    { aggregate_id: "a" },
    run,
    storage,
  );
  if (
    verified !== '{"valid":false}' || removed !== "private-media:a/full,a/thumb"
  ) throw new Error("Wrong rejection");
});
Deno.test("missing objects leave asset uploading", async () => {
  let transactions = 0;
  const tx = (() =>
    Promise.resolve([{
      response: {
        id: "a",
        bucket: "private-media",
        path_full: "a/full",
        path_thumb: "a/thumb",
        mime: "image/jpeg",
        bytes: 10,
        max_bytes: 100,
        status: "UPLOADING",
      },
    }])) as unknown as TransactionSql;
  const run = async <T>(
    work: (tx: TransactionSql) => Promise<T>,
  ): Promise<T> => {
    transactions++;
    return await work(tx);
  };
  const storage: StorageAdapter = {
    createUploadUrl: () => Promise.resolve(""),
    createReadUrl: () => Promise.resolve(""),
    upload: () => Promise.resolve(),
    download: () => Promise.reject(new Error("404")),
    remove: () => Promise.reject(new Error("should not remove")),
  };
  try {
    await executeAssetCommand("media.finalize", {}, run, storage);
    throw new Error("unexpected success");
  } catch (e) {
    if ((e as Error).message !== "404") throw e;
  }
  if (transactions !== 1) throw new Error("finalized missing object");
});
