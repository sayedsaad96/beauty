import { deepEqual, equal, rejects } from "node:assert/strict";
import { sha256Hex } from "../image.ts";
import { publishPlatformMedia } from "../platform.ts";

const webp = Uint8Array.from(
  atob("UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA"),
  (v) => v.charCodeAt(0),
);
const hash = await sha256Hex(webp);

Deno.test("platform publication copies verified bytes then commits", async () => {
  const writes: string[] = [];
  const result = await publishPlatformMedia(
    () =>
      Promise.resolve({
        operation_id: "11111111-1111-4111-8111-111111111111",
        bucket: "private-media",
        path_full: "PLATFORM/x/full",
        mime: "image/webp",
        bytes: webp.length,
        max_bytes: webp.length,
        content_hash: hash,
        public_path: `cms/${hash}.webp`,
      }),
    (id) => Promise.resolve(`committed:${id}`),
    {
      createUploadUrl: () => Promise.resolve(""),
      createReadUrl: () => Promise.resolve(""),
      remove: () => Promise.resolve(),
      download: (bucket) =>
        Promise.resolve(bucket === "private-media" ? webp : new Uint8Array()),
      upload: (_bucket, path) => {
        writes.push(path);
        return Promise.resolve();
      },
    },
  );
  equal(result, "committed:11111111-1111-4111-8111-111111111111");
  deepEqual(writes, [`cms/${hash}.webp`]);
});

Deno.test("platform publication rejects switched bytes before public copy", async () => {
  await rejects(() =>
    publishPlatformMedia(
      () =>
        Promise.resolve({
          operation_id: "11111111-1111-4111-8111-111111111111",
          bucket: "private-media",
          path_full: "PLATFORM/x/full",
          mime: "image/webp",
          bytes: webp.length,
          max_bytes: webp.length,
          content_hash: hash,
          public_path: `cms/${hash}.webp`,
        }),
      () => Promise.resolve("unexpected"),
      {
        createUploadUrl: () => Promise.resolve(""),
        createReadUrl: () => Promise.resolve(""),
        remove: () => Promise.resolve(),
        upload: () => Promise.resolve(),
        download: () =>
          Promise.resolve(Uint8Array.from(webp, (x, i) => i === 0 ? x ^ 1 : x)),
      },
    ), /PLATFORM_MEDIA_CHANGED/);
});
