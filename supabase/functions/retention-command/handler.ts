import save from "../../../contracts/commands/portfolio.save.request.json" with {
  type: "json",
};
import preferences from "../../../contracts/commands/retention.updatePreferences.request.json" with {
  type: "json",
};
import rebookService from "../../../contracts/commands/retention.rebookService.request.json" with {
  type: "json",
};
import rebook from "../../../contracts/commands/retention.rebookCollaboration.request.json" with {
  type: "json",
};
import redeemLoyalty from "../../../contracts/commands/loyalty.redeemOffer.request.json" with {
  type: "json",
};
import toggleFollow from "../../../contracts/commands/follow.toggleBrand.request.json" with {
  type: "json",
};
import claimReferral from "../../../contracts/commands/referral.claim.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export function createRetentionCommandHandler(
  dependencies: CommandDependencies,
) {
  const routes = new Map<string, CommandRoute>([["portfolio.save", {
    principals: ["authenticated"],
    validate: compileRequest(save),
  }], ["retention.rebookCollaboration", {
    principals: ["authenticated"],
    validate: compileRequest(rebook),
  }], ["retention.updatePreferences", {
    principals: ["authenticated"],
    validate: compileRequest(preferences),
  }], ["retention.rebookService", {
    principals: ["authenticated"],
    validate: compileRequest(rebookService),
  }], ["loyalty.redeemOffer", {
    principals: ["authenticated"],
    validate: compileRequest(redeemLoyalty),
  }], ["follow.toggleBrand", {
    principals: ["authenticated"],
    validate: compileRequest(toggleFollow),
  }], ["referral.claim", {
    principals: ["authenticated"],
    validate: compileRequest(claimReferral),
  }]]);
  return createCommandHandler(routes, dependencies);
}
