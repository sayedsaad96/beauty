import paymentEvent from "../../../contracts/commands/collaboration.paymentEvent.request.json" with {
  type: "json",
};
import submitDeliverable from "../../../contracts/commands/collaboration.submitDeliverable.request.json" with {
  type: "json",
};
import acknowledgeDeliverable from "../../../contracts/commands/collaboration.acknowledgeDeliverable.request.json" with {
  type: "json",
};
import openDispute from "../../../contracts/commands/collaboration.openDispute.request.json" with {
  type: "json",
};
import request from "../../../contracts/commands/model.setOpenCall.request.json" with {
  type: "json",
};
import search from "../../../contracts/commands/directory.search.request.json" with {
  type: "json",
};
import profile from "../../../contracts/commands/directory.profile.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { CommandError } from "../_shared/errors.ts";
import { compileRequest } from "../_shared/validate.ts";
import publish from "../../../contracts/commands/casting.publish.request.json" with {
  type: "json",
};
import promoteCasting from "../../../contracts/commands/casting.promote.request.json" with {
  type: "json",
};
import submit from "../../../contracts/commands/casting.submitForReview.request.json" with {
  type: "json",
};
import close from "../../../contracts/commands/casting.close.request.json" with {
  type: "json",
};
import cancel from "../../../contracts/commands/casting.cancel.request.json" with {
  type: "json",
};
import apply from "../../../contracts/commands/casting.apply.request.json" with {
  type: "json",
};
import inviteModel from "../../../contracts/commands/casting.inviteModel.request.json" with {
  type: "json",
};
import respondToApplication from "../../../contracts/commands/casting.respondToApplication.request.json" with {
  type: "json",
};
import offerOrCounter from "../../../contracts/commands/collaboration.offerOrCounter.request.json" with {
  type: "json",
};
import approveTerms from "../../../contracts/commands/collaboration.approveTerms.request.json" with {
  type: "json",
};
import confirmAgreement from "../../../contracts/commands/collaboration.confirmAgreement.request.json" with {
  type: "json",
};
import cancelAgreement from "../../../contracts/commands/collaboration.cancelAgreement.request.json" with {
  type: "json",
};
import amendAgreement from "../../../contracts/commands/collaboration.amendAgreement.request.json" with {
  type: "json",
};
import cancelSession from "../../../contracts/commands/collaboration.cancelSession.request.json" with {
  type: "json",
};
import amendSession from "../../../contracts/commands/collaboration.amendSession.request.json" with {
  type: "json",
};
import completeSession from "../../../contracts/commands/collaboration.completeSession.request.json" with {
  type: "json",
};
import grantPhoneShare from "../../../contracts/commands/collab.grantPhoneShare.request.json" with {
  type: "json",
};
import revokePhoneShare from "../../../contracts/commands/collab.revokePhoneShare.request.json" with {
  type: "json",
};
import revealContact from "../../../contracts/commands/collab.revealContact.request.json" with {
  type: "json",
};

function denyGuestDirectory(): never {
  throw new CommandError("FORBIDDEN_SCOPE", "DIRECTORY_ACCESS_DENIED");
}

const routes = new Map<string, CommandRoute>([
  ...([
    ["casting.publish", publish],
    ["casting.promote", promoteCasting],
    ["casting.submitForReview", submit],
    [
      "casting.close",
      close,
    ],
    ["casting.cancel", cancel],
    ["casting.apply", apply],
    [
      "casting.inviteModel",
      inviteModel,
    ],
    ["casting.respondToApplication", respondToApplication],
    [
      "collaboration.offerOrCounter",
      offerOrCounter,
    ],
    ["collaboration.approveTerms", approveTerms],
    [
      "collaboration.confirmAgreement",
      confirmAgreement,
    ],
    ["collaboration.cancelAgreement", cancelAgreement],
    ["collaboration.amendAgreement", amendAgreement],
    ["collaboration.cancelSession", cancelSession],
    ["collaboration.amendSession", amendSession],
    ["collaboration.completeSession", completeSession],
    ["collaboration.paymentEvent", paymentEvent],
    ["collaboration.submitDeliverable", submitDeliverable],
    ["collaboration.acknowledgeDeliverable", acknowledgeDeliverable],
    ["collaboration.openDispute", openDispute],
    ["collab.grantPhoneShare", grantPhoneShare],
    ["collab.revokePhoneShare", revokePhoneShare],
    ["collab.revealContact", revealContact],
  ] as const).map((
    [name, schema],
  ): [string, CommandRoute] => [name, {
    principals: ["authenticated"],
    validate: compileRequest(schema),
  }]),
  ["model.setOpenCall", {
    principals: ["authenticated"],
    validate: compileRequest(request),
  }],
  ["directory.search", {
    principals: ["authenticated", "anonymous"],
    validate: compileRequest(search),
    limitAnonymous: denyGuestDirectory,
  }],
  ["directory.profile", {
    principals: ["authenticated", "anonymous"],
    validate: compileRequest(profile),
    limitAnonymous: denyGuestDirectory,
  }],
]);
export function createCollabCommandHandler(dependencies: CommandDependencies) {
  return createCommandHandler(routes, dependencies);
}
