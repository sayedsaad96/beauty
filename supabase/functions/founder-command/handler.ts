import claim from "../../../contracts/commands/founder.claimInvite.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export const founderClaim = "founder.claimInvite";
const routes = new Map<string, CommandRoute>([[founderClaim, {
  principals: ["authenticated"],
  validate: compileRequest(claim),
}]]);

export function createFounderCommandHandler(dependencies: CommandDependencies) {
  return createCommandHandler(routes, dependencies);
}
