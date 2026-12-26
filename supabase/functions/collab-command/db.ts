import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { fail } from "../_shared/envelope.ts";
import { validateResponse } from "../_shared/validate.ts";
import type { StorageAdapter } from "../media-command/storage.ts";

export function createCollabCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  storage?: Pick<StorageAdapter, "createReadUrl">,
): CallCommand {
  return async (name, context, request) => {
    if (
      ![
        "model.setOpenCall",
        "directory.search",
        "directory.profile",
        "casting.publish",
        "casting.promote",
        "casting.submitForReview",
        "casting.close",
        "casting.cancel",
        "casting.apply",
        "casting.inviteModel",
        "casting.respondToApplication",
        "collaboration.offerOrCounter",
        "collaboration.approveTerms",
        "collaboration.confirmAgreement",
        "collaboration.cancelAgreement",
        "collaboration.amendAgreement",
        "collaboration.cancelSession",
        "collaboration.amendSession",
        "collaboration.completeSession",
        "collaboration.paymentEvent",
        "collaboration.submitDeliverable",
        "collaboration.acknowledgeDeliverable",
        "collaboration.openDispute",
        "collab.grantPhoneShare",
        "collab.revokePhoneShare",
        "collab.revealContact",
      ].includes(
        name,
      ) ||
      name !== context.scope || name !== request.command ||
      context.principal.kind !== "authenticated"
    ) throw new CommandError("FORBIDDEN_SCOPE", "COLLAB_COMMAND_NOT_ALLOWED");
    if (name === "directory.profile" && !storage) {
      throw new CommandError(
        "CONFLICT_RETRY",
        "DIRECTORY_MEDIA_UNAVAILABLE",
        503,
      );
    }
    const result = await runCommandTransaction(sql, context, async (tx) => {
      const body = JSON.stringify(request);
      const [row] = name === "directory.search"
        ? await tx`select command.directory_search(${body}::text::jsonb) as response`
        : name === "directory.profile"
        ? await tx`select command.directory_profile(${body}::text::jsonb) as response`
        : name === "casting.publish"
        ? await tx`select command.casting_publish(${body}::text::jsonb) as response`
        : name === "casting.promote"
        ? await tx`select command.p1_promote_casting(${body}::text::jsonb) as response`
        : name === "casting.submitForReview"
        ? await tx`select command.casting_submit_for_review(${body}::text::jsonb) as response`
        : name === "casting.close"
        ? await tx`select command.casting_close(${body}::text::jsonb) as response`
        : name === "casting.cancel"
        ? await tx`select command.casting_cancel(${body}::text::jsonb) as response`
        : name === "casting.apply"
        ? await tx`select command.casting_apply(${body}::text::jsonb) as response`
        : name === "casting.inviteModel"
        ? await tx`select command.casting_invite_model(${body}::text::jsonb) as response`
        : name === "casting.respondToApplication"
        ? await tx`select command.casting_respond_to_application(${body}::text::jsonb) as response`
        : name === "collaboration.offerOrCounter"
        ? await tx`select command.collaboration_offer_or_counter(${body}::text::jsonb) as response`
        : name === "collaboration.approveTerms"
        ? await tx`select command.collaboration_approve_terms(${body}::text::jsonb) as response`
        : name === "collaboration.confirmAgreement"
        ? await tx`select command.collaboration_confirm_agreement(${body}::text::jsonb) as response`
        : name === "collaboration.cancelAgreement"
        ? await tx`select command.collaboration_cancel_agreement(${body}::text::jsonb) as response`
        : name === "collaboration.amendAgreement"
        ? await tx`select command.collaboration_amend_agreement(${body}::text::jsonb) as response`
        : name === "collaboration.cancelSession"
        ? await tx`select command.collaboration_cancel_session(${body}::text::jsonb) as response`
        : name === "collaboration.amendSession"
        ? await tx`select command.collaboration_amend_session(${body}::text::jsonb) as response`
        : name === "collaboration.completeSession"
        ? await tx`select command.collaboration_complete_session(${body}::text::jsonb) as response`
        : name === "collaboration.paymentEvent"
        ? await tx`select command.collaboration_payment_event(${body}::text::jsonb) as response`
        : name === "collaboration.submitDeliverable"
        ? await tx`select command.collaboration_submit_deliverable(${body}::text::jsonb) as response`
        : name === "collaboration.acknowledgeDeliverable"
        ? await tx`select command.collaboration_acknowledge_deliverable(${body}::text::jsonb) as response`
        : name === "collaboration.openDispute"
        ? await tx`select command.collaboration_open_dispute(${body}::text::jsonb) as response`
        : name === "collab.grantPhoneShare"
        ? await tx`select command.collab_grant_phone_share(${body}::text::jsonb) as response`
        : name === "collab.revokePhoneShare"
        ? await tx`select command.collab_revoke_phone_share(${body}::text::jsonb) as response`
        : name === "collab.revealContact"
        ? await tx`select command.collab_reveal_contact(${body}::text::jsonb) as response`
        : await tx`select command.model_set_open_call(${body}::text::jsonb) as response`;
      return validateResponse(row?.response);
    }).catch((error: unknown) => {
      if (
        name === "collaboration.confirmAgreement" &&
        error instanceof CommandError &&
        error.code === "CONFIRMATION_BLOCKED" &&
        error.messageKey === "VERIFICATION_REQUIRED"
      ) {
        return fail(
          "CONFIRMATION_BLOCKED",
          "VERIFICATION_REQUIRED",
          "START_VERIFICATION",
        );
      }
      throw error;
    });
    if (name !== "directory.profile" || "error" in result || !storage) {
      return result;
    }
    return await signDirectoryProfile(result, storage);
  };
}

export async function signDirectoryProfile(
  result: Exclude<Awaited<ReturnType<CallCommand>>, { error: unknown }>,
  storage: Pick<StorageAdapter, "createReadUrl">,
) {
  const data = JSON.parse(result.next_action ?? "null");
  const profile = data?.profile;
  if (
    !profile || typeof profile !== "object" || Array.isArray(profile) ||
    !Array.isArray(profile.portfolio)
  ) {
    throw new Error("Invalid directory profile");
  }
  const sign = (path: unknown): Promise<string | null> => {
    if (path === null) return Promise.resolve(null);
    if (typeof path !== "string" || !path) {
      throw new Error("Invalid directory image path");
    }
    return storage.createReadUrl("model-media", path, 60);
  };
  const { profile_photo_path, ...publicProfile } = profile;
  const portfolio = await Promise.all(
    profile.portfolio.map(async (item: unknown) => {
      if (!item || typeof item !== "object" || Array.isArray(item)) {
        throw new Error("Invalid portfolio item");
      }
      const { thumbnail_path, ...publicItem } = item as Record<string, unknown>;
      return { ...publicItem, thumbnail_url: await sign(thumbnail_path) };
    }),
  );
  return {
    ...result,
    next_action: JSON.stringify({
      ...data,
      profile: {
        ...publicProfile,
        profile_photo_url: await sign(profile_photo_path),
        portfolio,
      },
    }),
  };
}
