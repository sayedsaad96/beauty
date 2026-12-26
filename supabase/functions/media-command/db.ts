import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";
import type { TransactionSql } from "npm:postgres@4.2.0";
import { assetRoutes, executeAssetCommand } from "./assets.ts";
import { createMediaCleanup } from "./cleanup.ts";
import { type PublicationLease, publishPortfolio } from "./portfolio.ts";
import type { StorageAdapter } from "./storage.ts";

type EditStatement = (
  tx: TransactionSql,
  json: string,
) => Promise<{ response: unknown }[]>;
const editStatements = new Map<string, EditStatement>([
  [
    "model.portfolioUpsert",
    (tx, body) =>
      tx`select command.model_portfolio_upsert(${body}::text::jsonb) as response`,
  ],
  [
    "portfolio.upsertItem",
    (tx, body) =>
      tx`select command.portfolio_upsert_item(${body}::text::jsonb) as response`,
  ],
  [
    "portfolio.setServiceLinks",
    (tx, body) =>
      tx`select command.portfolio_set_service_links(${body}::text::jsonb) as response`,
  ],
  [
    "portfolio.hide",
    (tx, body) =>
      tx`select command.portfolio_hide(${body}::text::jsonb) as response`,
  ],
  [
    "portfolio.validateVideo",
    (tx, body) =>
      tx`select command.p1_validate_portfolio_video(${body}::text::jsonb) as response`,
  ],
]);

export function createMediaCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  storage: StorageAdapter,
): CallCommand {
  const cleanup = createMediaCleanup(sql, storage);
  return async (name, context, request) => {
    if (
      name !== context.scope || name !== request.command ||
      context.principal.kind !== "authenticated"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "MEDIA_COMMAND_NOT_ALLOWED");
    }
    const run = <T>(work: (tx: TransactionSql) => Promise<T>) =>
      runCommandTransaction(sql, context, work);
    if (assetRoutes.has(name)) {
      return validateResponse(
        await executeAssetCommand(name, { ...request }, run, storage),
      );
    }

    const body = JSON.stringify(request);
    if (name === "portfolio.publish") {
      const result = await publishPortfolio({
        prepare: () =>
          run(async (tx) => {
            const [row] = await tx<
              { response: PublicationLease | { result: unknown } }[]
            >`
            select command.portfolio_publish_prepare(${body}::text::jsonb) as response
          `;
            return row.response;
          }),
        commit: (id) =>
          run(async (tx) => {
            const [row] = await tx<{ response: unknown }[]>`
            select command.portfolio_publish_commit(${id}::uuid) as response
          `;
            return row.response;
          }),
        reconcile: async (id) => {
          await run((tx) =>
            tx`select command.portfolio_publish_reconcile(${id}::uuid)`
          );
        },
      }, storage);
      return validateResponse(result);
    }

    const statement = editStatements.get(name);
    if (!statement) {
      throw new CommandError("FORBIDDEN_SCOPE", "MEDIA_COMMAND_NOT_ALLOWED");
    }
    const [row] = await run((tx) => statement(tx, body));
    if (
      name !== "portfolio.hide" || !row?.response ||
      typeof row.response !== "object"
    ) return validateResponse(row?.response);

    const { cleanup_generation, ...response } = row.response as Record<
      string,
      unknown
    >;
    const result = validateResponse(response);
    if (typeof cleanup_generation === "string") {
      try {
        await cleanup(cleanup_generation);
      } catch {
        // The database already hid the item and queued this exact generation.
      }
    }
    return result;
  };
}
