import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";

export function createReviewCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
): CallCommand {
  return async (name, context, request) => {
    if (
      !["review.submitCollaboration", "review.submitService", "review.report"]
        .includes(name) ||
      context.scope !== name ||
      request.command !== name || context.principal.kind !== "authenticated"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "REVIEW_COMMAND_NOT_ALLOWED");
    }
    return await runCommandTransaction(sql, context, async (tx) => {
      const body = JSON.stringify(request);
      const [row] = await (name === "review.submitCollaboration"
        ? tx<
          { response: unknown }[]
        >`select command.review_submit_collaboration(${body}::text::jsonb) as response`
        : tx<
          { response: unknown }[]
        >`select command.service_review_command(${body}::text::jsonb) as response`);
      return validateResponse(row?.response);
    });
  };
}
