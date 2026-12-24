import { inspectImage, sha256Hex } from "./image.ts";

/** Storage operations are restricted to the generation returned by a trusted SQL lease. */
export interface PortfolioStorage {
  download(bucket: string, path: string, maxBytes: number): Promise<Uint8Array>;
  upload(
    bucket: string,
    path: string,
    bytes: Uint8Array,
    mime: string,
  ): Promise<void>;
  remove(bucket: string, paths: string[]): Promise<void>;
}

export interface PublicationLease {
  operationId: string;
  publicationKey: string;
  bucket: string;
  fullPath: string;
  thumbPath: string;
  mime: "image/jpeg" | "image/webp";
  maxBytes: number;
  contentHash?: string | null;
}

/** All methods execute trusted SQL transactions. prepare authenticates the actor,
 * checks rights, quota and expected version, and persists an idempotent lease.
 * commit repeats these checks and exposes the key atomically. reconcile never
 * enqueues a key that committed successfully, including after a lost response. */
export interface PortfolioPublicationRepository<T> {
  prepare(): Promise<PublicationLease | { result: T }>;
  commit(operationId: string): Promise<T>;
  reconcile(operationId: string): Promise<void>;
}

const uuidV4 =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

export async function publishPortfolio<T>(
  repository: PortfolioPublicationRepository<T>,
  storage: PortfolioStorage,
): Promise<T> {
  const lease = await repository.prepare();
  if ("result" in lease) return lease.result;
  if (
    !uuidV4.test(lease.publicationKey) || !uuidV4.test(lease.operationId) ||
    lease.bucket !== "private-media" || !Number.isSafeInteger(lease.maxBytes) ||
    lease.maxBytes <= 0 || !["image/jpeg", "image/webp"].includes(lease.mime)
  ) {
    throw new Error("Invalid publication lease");
  }
  const prefix = lease.publicationKey;
  try {
    const full = await storage.download(
      lease.bucket,
      lease.fullPath,
      lease.maxBytes,
    );
    const thumb = await storage.download(
      lease.bucket,
      lease.thumbPath,
      lease.maxBytes,
    );
    inspectImage(full, lease.mime);
    inspectImage(thumb, lease.mime, 480);
    if (lease.contentHash && await sha256Hex(full) !== lease.contentHash) {
      throw new Error("MEDIA_HASH_MISMATCH");
    }
    await storage.upload(
      "public-portfolio",
      prefix + "/full",
      full,
      lease.mime,
    );
    await storage.upload(
      "public-portfolio",
      `${prefix}/thumb`,
      thumb,
      lease.mime,
    );
    return await repository.commit(lease.operationId);
  } catch (error) {
    // If commit succeeded but its reply was lost, SQL detects the committed
    // operation and leaves the live generation untouched.
    await repository.reconcile(lease.operationId);
    throw error;
  }
}

/** The repository returns only captured queue entries; callers cannot name paths. */
export interface PortfolioCleanupRepository {
  pending(limit: number): Promise<readonly string[]>;
  complete(publicationKey: string): Promise<void>;
}
export async function cleanupPortfolio(
  repository: PortfolioCleanupRepository,
  storage: PortfolioStorage,
  limit = 50,
): Promise<number> {
  if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
    throw new Error("Invalid cleanup limit");
  }
  let completed = 0;
  for (const key of await repository.pending(limit)) {
    if (!uuidV4.test(key)) throw new Error("Invalid cleanup generation");
    await storage.remove("public-portfolio", [`${key}/full`, `${key}/thumb`]);
    await repository.complete(key);
    completed++;
  }
  return completed;
}
