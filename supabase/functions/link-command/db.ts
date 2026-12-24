import type { TransactionSql } from "npm:postgres@4.2.0";
import { type createAttributionSigner } from "../_shared/attribution.ts";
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
) => Promise<{ result: unknown }[]>;
const statements = new Map<string, Statement>([
  [
    "share.createLink",
    (tx, body) =>
      tx`select command.share_create_link(${body}::text::jsonb) as result`,
  ],
  [
    "share.resolve",
    (tx, body) =>
      tx`select command.share_resolve(${body}::text::jsonb) as result`,
  ],
  [
    "attribution.touch",
    (tx, body) =>
      tx`select command.attribution_touch(${body}::text::jsonb) as result`,
  ],
]);

export function createLinkCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  linkDomain: string,
  signer: ReturnType<typeof createAttributionSigner>,
): CallCommand {
  const origin = new URL(linkDomain);
  if (
    origin.protocol !== "https:" || origin.username || origin.password ||
    origin.pathname !== "/" || origin.search || origin.hash
  ) throw new Error("Invalid LINK_DOMAIN");

  return async (name, context, request) => {
    const statement = statements.get(name);
    if (
      !statement || name !== context.scope || name !== request.command ||
      (context.principal.kind !== "authenticated" &&
        (context.principal.kind !== "anonymous" || name === "share.createLink"))
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "LINK_COMMAND_NOT_ALLOWED");
    }
    const [row] = await runCommandTransaction(
      sql,
      context,
      (tx) => statement(tx, JSON.stringify(request)),
    );
    if (name === "attribution.touch") {
      const source = row?.result as {
        response?: unknown;
        attribution?: unknown;
      } | undefined;
      const response = validateResponse(source?.response);
      if ("error" in response) return response;
      return validateResponse({
        ...response,
        next_action: await signer.issue(source?.attribution),
      });
    }

    const response = validateResponse(row?.result);
    if (name !== "share.createLink" || "error" in response) return response;
    if (
      typeof response.next_action !== "string" ||
      !/^\/(?:b|l|m|c)\/[0-9a-f]{48}$/.test(response.next_action)
    ) {
      throw new Error("Invalid share path");
    }
    return {
      ...response,
      next_action: new URL(response.next_action, origin).href,
    };
  };
}
