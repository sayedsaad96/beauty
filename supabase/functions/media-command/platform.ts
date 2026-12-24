import { inspectImage, sha256Hex } from "./image.ts";
import type { StorageAdapter } from "./storage.ts";

export interface PlatformPublicationLease {
  operation_id: string;
  bucket: string;
  path_full: string;
  mime: string;
  bytes: number;
  max_bytes: number;
  content_hash: string;
  public_path: string;
}

/** Copies only bytes revalidated immediately before the public write. */
export async function publishPlatformMedia<T>(
  prepare: () => Promise<PlatformPublicationLease | { result: T }>,
  commit: (operationId: string) => Promise<T>,
  storage: StorageAdapter,
): Promise<T> {
  const lease = await prepare();
  if ("result" in lease) return lease.result;
  if (
    !/^[0-9a-f-]{36}$/i.test(lease.operation_id) ||
    lease.bucket !== "private-media" || lease.mime !== "image/webp" ||
    !Number.isSafeInteger(lease.bytes) || lease.bytes < 1 ||
    !Number.isSafeInteger(lease.max_bytes) || lease.max_bytes < lease.bytes ||
    !/^[0-9a-f]{64}$/.test(lease.content_hash) ||
    lease.public_path !== `cms/${lease.content_hash}.webp`
  ) throw new Error("Invalid platform publication lease");
  const bytes = await storage.download(
    lease.bucket,
    lease.path_full,
    lease.bytes,
  );
  if (
    bytes.length !== lease.bytes ||
    await sha256Hex(bytes) !== lease.content_hash
  ) {
    throw new Error("PLATFORM_MEDIA_CHANGED");
  }
  inspectImage(bytes, lease.mime);
  try {
    await storage.upload(
      "public-platform",
      lease.public_path,
      bytes,
      "image/webp",
    );
  } catch (error) {
    // A lost response after a successful content-addressed upload is safe to retry
    // only when the existing public bytes are exactly the verified source bytes.
    const existing = await storage.download(
      "public-platform",
      lease.public_path,
      lease.bytes,
    );
    if (
      existing.length !== bytes.length ||
      await sha256Hex(existing) !== lease.content_hash
    ) throw error;
  }
  return await commit(lease.operation_id);
}
