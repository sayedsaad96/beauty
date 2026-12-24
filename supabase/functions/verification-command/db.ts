import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";
import type { VerificationProvider } from "../_shared/adapters/verification/provider.ts";

export function createVerificationCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  provider?: VerificationProvider,
): CallCommand {
  return async (name, context, request) => {
    if (
      name !== "verification.start" || context.scope !== name ||
      request.command !== name || context.principal.kind !== "authenticated"
    ) {
      throw new CommandError(
        "FORBIDDEN_SCOPE",
        "VERIFICATION_COMMAND_NOT_ALLOWED",
      );
    }
    if (!provider) {
      throw new CommandError(
        "CONFIRMATION_BLOCKED",
        "VERIFICATION_PROVIDER_NOT_APPROVED",
      );
    }
    return await runCommandTransaction(sql, context, async (tx) => {
      const [row] = await tx<
        { response: unknown }[]
      >`select command.verification_start(${
        JSON.stringify(request)
      }::text::jsonb) as response`;
      const response = validateResponse(row?.response);
      if ("error" in response) {
        return response;
      }
      let nextAction: Record<string, unknown>;
      try {
        if (
          response.state !== "PENDING" ||
          typeof response.next_action !== "string"
        ) throw new Error();
        const parsed = JSON.parse(response.next_action);
        if (
          parsed === null || typeof parsed !== "object" || Array.isArray(parsed)
        ) throw new Error();
        nextAction = parsed as Record<string, unknown>;
      } catch {
        throw new CommandError(
          "VALIDATION_ERROR",
          "INVALID_VERIFICATION_START_RESPONSE",
        );
      }
      const providerSessionId = nextAction.provider_session_id;
      const providerPayload = nextAction.provider_payload;
      if (
        typeof providerSessionId !== "string" ||
        providerPayload === null || typeof providerPayload !== "object" ||
        Array.isArray(providerPayload) ||
        (providerPayload as Record<string, unknown>).provider !==
          provider.name ||
        typeof (providerPayload as Record<string, unknown>)
            .reference_media_version !== "number"
      ) {
        throw new CommandError(
          "VALIDATION_ERROR",
          "INVALID_VERIFICATION_START_RESPONSE",
        );
      }
      return {
        ...response,
        next_action: JSON.stringify({
          provider_session_id: providerSessionId,
          provider_payload: provider.clientSession({
            checkId: response.entity_id,
            providerSessionId,
            referenceMediaVersion: (providerPayload as Record<string, number>)
              .reference_media_version,
          }),
        }),
      };
    });
  };
}
