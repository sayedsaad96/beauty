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
  }]]);
  return createCommandHandler(routes, dependencies);
}
