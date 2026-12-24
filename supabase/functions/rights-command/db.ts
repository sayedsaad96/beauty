import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";

export function createRightsCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  cleanup: (generation: string) => Promise<number>,
): CallCommand {
  return async (name, context, request) => {
    if (
      name !== "rights.changeOrReport" || context.scope !== name ||
      request.command !== name || context.principal.kind !== "authenticated"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "RIGHTS_COMMAND_NOT_ALLOWED");
    }
    const raw = await runCommandTransaction(sql, context, async (tx) => {
      const [row] = await tx<
        { response: unknown }[]
      >`select command.rights_change_or_report(${
        JSON.stringify(request)
      }::text::jsonb) as response`;
      return row?.response;
    });
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
      throw new Error("Invalid rights response");
    }
    const { cleanup_generations, ...response } = raw as Record<string, unknown>;
    if (cleanup_generations !== undefined) {
      if (
        !Array.isArray(cleanup_generations) ||
        cleanup_generations.some((id) =>
          typeof id !== "string" || !/^[0-9a-f-]{36}$/i.test(id)
        )
      ) throw new Error("Invalid cleanup generations");
      for (const id of cleanup_generations) {
        try {
          await cleanup(id);
        } catch { /* Durable cleanup queue retries failures. */ }
      }
    }
    return validateResponse(response);
  };
}
