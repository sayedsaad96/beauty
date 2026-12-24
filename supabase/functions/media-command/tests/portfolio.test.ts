import {
  deepEqual as assertEquals,
  rejects as assertRejects,
} from "node:assert/strict";
import {
  cleanupPortfolio,
  type PortfolioStorage,
  publishPortfolio,
} from "../portfolio.ts";

const jpeg = new Uint8Array([
  0xff,
  0xd8,
  0xff,
  0xc0,
  0,
  8,
  8,
  0,
  1,
  0,
  1,
  1,
  0xff,
  0xda,
  0,
  2,
  0xff,
  0xd9,
]);
const key = "50000000-0000-4000-8000-000000000001";
const operationId = "60000000-0000-4000-8000-000000000001";
const lease = {
  operationId,
  publicationKey: key,
  bucket: "private-media",
  fullPath: "private/full",
  thumbPath: "private/thumb",
  mime: "image/jpeg" as const,
  maxBytes: 100,
};

Deno.test("publication copies only after lease and commits the captured operation", async () => {
  const calls: string[] = [];
  const storage: PortfolioStorage = {
    download(_bucket, path) {
      calls.push(`read:${path}`);
      return Promise.resolve(jpeg);
    },
    upload(bucket, path, _bytes, mime) {
      calls.push(`write:${bucket}/${path}:${mime}`);
      return Promise.resolve();
    },
    remove() {
      throw new Error("unexpected remove");
    },
  };
  const result = await publishPortfolio({
    prepare() {
      calls.push("prepare");
      return Promise.resolve(lease);
    },
    commit(id) {
      calls.push(`commit:${id}`);
      return Promise.resolve("ok");
    },
    reconcile() {
      throw new Error("unexpected reconcile");
    },
  }, storage);
  assertEquals(result, "ok");
  assertEquals(calls, [
    "prepare",
    "read:private/full",
    "read:private/thumb",
    `write:public-portfolio/${key}/full:image/jpeg`,
    `write:public-portfolio/${key}/thumb:image/jpeg`,
    `commit:${operationId}`,
  ]);
});

Deno.test("failed or uncertain publication reconciles the operation id", async () => {
  const reconciled: string[] = [];
  const storage: PortfolioStorage = {
    download() {
      return Promise.resolve(jpeg);
    },
    upload() {
      return Promise.resolve();
    },
    remove() {
      throw new Error("unexpected remove");
    },
  };
  await assertRejects(() =>
    publishPortfolio({
      prepare: () => Promise.resolve(lease),
      commit: () => Promise.reject(new Error("lost reply")),
      reconcile(id) {
        reconciled.push(id);
        return Promise.resolve();
      },
    }, storage)
  );
  assertEquals(reconciled, [operationId]);
});

Deno.test("cleanup removes exact queued generation and marks it only after deletion", async () => {
  const calls: unknown[] = [];
  const storage: PortfolioStorage = {
    download() {
      throw new Error("unexpected read");
    },
    upload() {
      throw new Error("unexpected upload");
    },
    remove(bucket, paths) {
      calls.push([bucket, paths]);
      return Promise.resolve();
    },
  };
  assertEquals(
    await cleanupPortfolio({
      pending: () => Promise.resolve([key]),
      complete(id) {
        calls.push(id);
        return Promise.resolve();
      },
    }, storage),
    1,
  );
  assertEquals(calls, [
    ["public-portfolio", [`${key}/full`, `${key}/thumb`]],
    key,
  ]);
});

Deno.test("replayed completed publish does not touch storage", async () => {
  const storage: PortfolioStorage = {
    download() {
      throw new Error("unexpected read");
    },
    upload() {
      throw new Error("unexpected upload");
    },
    remove() {
      throw new Error("unexpected remove");
    },
  };
  assertEquals(
    await publishPortfolio({
      prepare: () => Promise.resolve({ result: "already published" }),
      commit() {
        throw new Error("unexpected commit");
      },
      reconcile() {
        throw new Error("unexpected reconcile");
      },
    }, storage),
    "already published",
  );
});

Deno.test("failed cleanup stays queued for a retry", async () => {
  let marked = false;
  const storage: PortfolioStorage = {
    download() {
      throw new Error("unexpected read");
    },
    upload() {
      throw new Error("unexpected upload");
    },
    remove() {
      return Promise.reject(new Error("storage unavailable"));
    },
  };
  await assertRejects(() =>
    cleanupPortfolio({
      pending: () => Promise.resolve([key]),
      complete() {
        marked = true;
        return Promise.resolve();
      },
    }, storage)
  );
  assertEquals(marked, false);
});

Deno.test("invalid media and mismatched asset hashes never reach public storage", async () => {
  let uploads = 0;
  let reconciled = 0;
  const storage: PortfolioStorage = {
    download: () => Promise.resolve(jpeg),
    upload() {
      uploads++;
      return Promise.resolve();
    },
    remove() {
      throw new Error("unexpected remove");
    },
  };
  await assertRejects(() =>
    publishPortfolio({
      prepare: () => Promise.resolve({ ...lease, contentHash: "0".repeat(64) }),
      commit() {
        throw new Error("unexpected commit");
      },
      reconcile() {
        reconciled++;
        return Promise.resolve();
      },
    }, storage)
  );
  assertEquals(uploads, 0);
  assertEquals(reconciled, 1);
});
