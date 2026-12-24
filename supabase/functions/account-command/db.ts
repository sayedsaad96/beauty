import type { TransactionSql } from "npm:postgres@4.2.0";
import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";

type Statement = (
  tx: TransactionSql,
  body: string,
) => Promise<{ response: unknown }[]>;

const statements = new Map<string, Statement>([
  [
    "model.register",
    (tx, body) =>
      tx`select command.model_register(${body}::text::jsonb) as response`,
  ],
  [
    "model.updateProfile",
    (tx, body) =>
      tx`select command.model_update_profile(${body}::text::jsonb) as response`,
  ],
  [
    "account.updateProfile",
    (tx, body) =>
      tx`select command.account_update_profile(${body}::text::jsonb) as response`,
  ],
  [
    "account.acceptConsents",
    (tx, body) =>
      tx`select command.account_accept_consents(${body}::text::jsonb) as response`,
  ],
  [
    "account.requestDeletion",
    (tx, body) =>
      tx`select command.account_request_deletion(${body}::text::jsonb) as response`,
  ],
  [
    "account.requestDataExport",
    (tx, body) =>
      tx`select command.account_request_data_export(${body}::text::jsonb) as response`,
  ],
  [
    "account.registerPushDevice",
    (tx, body) =>
      tx`select command.account_register_push_device(${body}::text::jsonb) as response`,
  ],
  [
    "account.unregisterPushDevice",
    (tx, body) =>
      tx`select command.account_unregister_push_device(${body}::text::jsonb) as response`,
  ],
]);

export function createAccountCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
): CallCommand {
  return async (name, context, request) => {
    const statement = statements.get(name);
    if (
      !statement || name !== context.scope || name !== request.command ||
      context.principal.kind !== "authenticated"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "ACCOUNT_COMMAND_NOT_ALLOWED");
    }
    return await runCommandTransaction(sql, context, async (tx) => {
      const [row] = await statement(tx, JSON.stringify(request));
      return validateResponse(row?.response);
    });
  };
}
