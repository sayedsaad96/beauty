import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";

const supported = new Set([
  "safety.report",
  "safety.block",
  "safety.unblock",
  "safety.appeal",
]);

export function createSafetyCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
): CallCommand {
  return async (name, context, request) => {
    if (
      !supported.has(name) || request.command !== name ||
      context.scope !== name ||
      context.principal.kind !== "authenticated"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "SAFETY_COMMAND_NOT_ALLOWED");
    }
    const [row] = await runCommandTransaction(
      sql,
      context,
      (tx) =>
        tx<{ response: unknown }[]>`select command.safety_command(${
          JSON.stringify(request)
        }::text::jsonb) as response`,
    );
    return validateResponse(row?.response);
  };
}
