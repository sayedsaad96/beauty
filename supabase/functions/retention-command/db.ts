import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";

export function createRetentionCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
): CallCommand {
  return async (name, context, request) => {
    if (
      ![
        "portfolio.save",
        "retention.rebookCollaboration",
        "retention.updatePreferences",
        "retention.rebookService",
        "loyalty.redeemOffer",
        "follow.toggleBrand",
        "referral.claim",
      ].includes(name) ||
      context.scope !== name ||
      request.command !== name || context.principal.kind !== "authenticated"
    ) {
      throw new CommandError(
        "FORBIDDEN_SCOPE",
        "RETENTION_COMMAND_NOT_ALLOWED",
      );
    }
    return await runCommandTransaction(sql, context, async (tx) => {
      if (name === "retention.rebookService") {
        const [row] = await tx<
          { response: unknown }[]
        >`select command.retention_rebook_service(${
          JSON.stringify(request)
        }::text::jsonb) as response`;
        return validateResponse(row?.response);
      }
      if (name === "loyalty.redeemOffer") {
        const [row] = await tx<
          { response: unknown }[]
        >`select command.p1_redeem_loyalty_offer(${
          JSON.stringify(request)
        }::text::jsonb) as response`;
        return validateResponse(row?.response);
      }
      if (name === "follow.toggleBrand") {
        const [row] = await tx<
          { response: unknown }[]
        >`select command.p1_toggle_brand_follow(${
          JSON.stringify(request)
        }::text::jsonb) as response`;
        return validateResponse(row?.response);
      }
      if (name === "referral.claim") {
        const [row] = await tx<
          { response: unknown }[]
        >`select command.p1_claim_referral(${
          JSON.stringify(request)
        }::text::jsonb) as response`;
        return validateResponse(row?.response);
      }
      if (name === "retention.updatePreferences") {
        const [row] = await tx<
          { response: unknown }[]
        >`select command.retention_update_preferences(${
          JSON.stringify(request)
        }::text::jsonb) as response`;
        return validateResponse(row?.response);
      }
      if (name === "retention.rebookCollaboration") {
        const [row] = await tx<
          { response: unknown }[]
        >`select command.retention_rebook_collaboration(${
          JSON.stringify(request)
        }::text::jsonb) as response`;
        return validateResponse(row?.response);
      }
      const [row] = await tx<
        { response: unknown }[]
      >`select command.save_item_tx(${
        JSON.stringify(request)
      }::text::jsonb) as response`;
      return validateResponse(row?.response);
    });
  };
}
