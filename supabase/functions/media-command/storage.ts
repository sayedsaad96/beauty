/** Server-only storage interface. Never pass its credential to a client. */
export interface StorageAdapter {
  createUploadUrl(bucket: string, path: string): Promise<string>;
  createReadUrl(
    bucket: string,
    path: string,
    expiresIn: number,
  ): Promise<string>;
  download(bucket: string, path: string, maxBytes: number): Promise<Uint8Array>;
  upload(
    bucket: string,
    path: string,
    bytes: Uint8Array,
    mime: string,
  ): Promise<void>;
  remove(bucket: string, paths: string[]): Promise<void>;
}
export class StorageObjectTooLarge extends Error {}

export function createStorageAdapter(
  baseUrl: string,
  secret: string,
  fetcher = fetch,
): StorageAdapter {
  const base = new URL(baseUrl);
  if (
    (base.protocol !== "https:" &&
      !(base.protocol === "http:" &&
        ["localhost", "127.0.0.1", "[::1]"].includes(base.hostname))) ||
    base.username || base.password || !secret
  ) throw new Error("Invalid storage configuration");
  const objectPath = (bucket: string, path: string) => {
    if (
      !bucket || bucket.includes("/") || [".", ".."].includes(bucket) ||
      path.split("/").some((part) => !part || part === "." || part === "..")
    ) throw new Error("Invalid storage path");
    return `${encodeURIComponent(bucket)}/${
      path.split("/").map(encodeURIComponent).join("/")
    }`;
  };
  const headers = { apikey: secret, authorization: `Bearer ${secret}` };
  async function request(
    path: string,
    init: RequestInit = {},
  ): Promise<Response> {
    const result = await fetcher(new URL(`/storage/v1/${path}`, base), {
      ...init,
      redirect: "error",
      signal: AbortSignal.timeout(15000),
      headers: { ...headers, ...init.headers },
    });
    if (!result.ok) {
      await result.body?.cancel();
      throw new Error(`Storage request failed (${result.status})`);
    }
    return result;
  }
  function absolute(value: unknown): string {
    if (typeof value !== "string") throw new Error("Invalid storage URL");
    const url = new URL(
      value.startsWith("/storage/v1/")
        ? value
        : `/storage/v1${value.startsWith("/") ? "" : "/"}${value}`,
      base,
    );
    if (url.origin !== base.origin) throw new Error("Invalid storage URL");
    return url.toString();
  }
  return {
    async createUploadUrl(bucket, path) {
      const response = await request(
        `object/upload/sign/${objectPath(bucket, path)}`,
        { method: "POST" },
      );
      const json = await response.json();
      return absolute(json.url ?? json.signedURL);
    },
    async createReadUrl(bucket, path, expiresIn) {
      if (!Number.isInteger(expiresIn) || expiresIn < 1 || expiresIn > 300) {
        throw new Error("Invalid signed URL expiry");
      }
      const response = await request(
        `object/sign/${objectPath(bucket, path)}`,
        {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ expiresIn }),
        },
      );
      const json = await response.json();
      return absolute(json.signedURL ?? json.signedUrl);
    },
    async download(bucket, path, maxBytes) {
      if (!Number.isSafeInteger(maxBytes) || maxBytes < 1) {
        throw new Error("Invalid download limit");
      }
      const response = await request(
        `object/authenticated/${objectPath(bucket, path)}`,
      );
      const declared = response.headers.get("content-length");
      if (declared && Number(declared) > maxBytes) {
        await response.body?.cancel();
        throw new StorageObjectTooLarge("Object too large");
      }
      if (!response.body) throw new Error("Missing storage body");
      const reader = response.body.getReader();
      const chunks: Uint8Array[] = [];
      let size = 0;
      try {
        while (true) {
          const part = await reader.read();
          if (part.done) break;
          size += part.value.length;
          if (size > maxBytes) {
            throw new StorageObjectTooLarge("Object too large");
          }
          chunks.push(part.value);
        }
      } finally {
        await reader.cancel();
      }
      const result = new Uint8Array(size);
      let offset = 0;
      for (const chunk of chunks) {
        result.set(chunk, offset);
        offset += chunk.length;
      }
      return result;
    },
    async upload(bucket, path, bytes, mime) {
      await request(`object/${objectPath(bucket, path)}`, {
        method: "POST",
        headers: {
          "content-type": mime,
          "x-upsert": "false",
          "cache-control": "max-age=30",
        },
        body: Uint8Array.from(bytes).buffer,
      });
    },
    async remove(bucket, paths) {
      if (paths.length) {
        for (const path of paths) objectPath(bucket, path);
        await request(`object/${encodeURIComponent(bucket)}`, {
          method: "DELETE",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ prefixes: paths }),
        });
      }
    },
  };
}
