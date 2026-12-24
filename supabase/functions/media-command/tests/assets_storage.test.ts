import { createStorageAdapter, StorageObjectTooLarge } from "../storage.ts";
Deno.test("storage uses authenticated bounded requests and rejects traversal", async () => {
  let seen = "";
  const fetcher: typeof fetch = (input, init) => {
    seen = String(input);
    if (init?.redirect !== "error") throw new Error("redirect enabled");
    return Promise.resolve(new Response(new Uint8Array([1, 2, 3])));
  };
  const storage = createStorageAdapter(
    "https://storage.example",
    "secret",
    fetcher,
  );
  try {
    await storage.download("private-media", "a/../b", 10);
    throw new Error("accepted traversal");
  } catch (e) {
    if ((e as Error).message === "accepted traversal") throw e;
  }
  try {
    await storage.download("private-media", "a/full", 2);
    throw new Error("accepted oversized object");
  } catch (e) {
    if (!(e instanceof StorageObjectTooLarge)) throw e;
  }
  if (!seen.includes("/object/authenticated/private-media/a/full")) {
    throw new Error("wrong endpoint");
  }
});
