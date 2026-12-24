import type { CommandContext } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { cleanupPortfolio } from "./portfolio.ts";
import type { StorageAdapter } from "./storage.ts";

export function createMediaCleanup(
  sql: ReturnType<typeof connectCommandDatabase>,
  storage: StorageAdapter,
): (generation?: string) => Promise<number> {
  const context: CommandContext = {
    scope: "portfolio.cleanup",
    principal: { kind: "system_job", job: "portfolio.cleanup" },
  };
  return async (generation) => {
    let completed = await cleanupPortfolio({
      pending: (limit) =>
        generation === undefined
          ? runCommandTransaction(sql, context, async (tx) => {
            const [row] = await tx<{ keys: unknown }[]>`
            select command.portfolio_cleanup_pending(${limit}::integer) as keys
          `;
            if (
              !Array.isArray(row?.keys) ||
              row.keys.some((key) => typeof key !== "string")
            ) {
              throw new Error("Invalid portfolio cleanup response");
            }
            return row.keys;
          })
          : Promise.resolve([generation]),
      complete: async (key) => {
        await runCommandTransaction(sql, context, (tx) =>
          tx`
          select command.portfolio_cleanup_complete(${key}::uuid)
        `);
      },
    }, storage);
    if (generation !== undefined) return completed;

    const rejected = await runCommandTransaction(sql, context, async (tx) => {
      const [row] = await tx<{ assets: unknown }[]>`
        select command.media_rejected_cleanup_pending(20) as assets
      `;
      if (!Array.isArray(row?.assets)) {
        throw new Error("Invalid media cleanup response");
      }
      return row.assets;
    });
    for (const asset of rejected) {
      if (
        !asset ||
        (asset.bucket !== "private-media" && asset.bucket !== "model-media") ||
        typeof asset.id !== "string" || typeof asset.fullPath !== "string" ||
        typeof asset.thumbPath !== "string"
      ) {
        throw new Error("Invalid rejected asset for cleanup");
      }
      await storage.remove(asset.bucket, [asset.fullPath, asset.thumbPath]);
      await runCommandTransaction(sql, context, (tx) =>
        tx`
        select command.media_rejected_cleanup_complete(${asset.id}::uuid)
      `);
      completed++;
    }
    return completed;
  };
}
