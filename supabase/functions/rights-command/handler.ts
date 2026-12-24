import submit from "../../../contracts/commands/rights.changeOrReport.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export function createRightsCommandHandler(dependencies: CommandDependencies) {
  const routes = new Map<string, CommandRoute>([["rights.changeOrReport", {
    principals: ["authenticated"],
    validate: compileRequest(submit),
  }]]);
  return createCommandHandler(routes, dependencies);
}
