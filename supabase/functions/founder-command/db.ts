import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";
import { founderClaim } from "./handler.ts";

export function createFounderCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
): CallCommand {
  return async (name, context, request) => {
    if (
      name !== founderClaim || context.scope !== founderClaim ||
      request.command !== founderClaim ||
      context.principal.kind !== "authenticated"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "FOUNDER_COMMAND_NOT_ALLOWED");
    }
    const [row] = await runCommandTransaction(
      sql,
      context,
      (tx) =>
        tx<{ response: unknown }[]>`select command.founder_claim_invite(${
          JSON.stringify(request)
        }::text::jsonb) as response`,
    );
    return validateResponse(row?.response);
  };
}
