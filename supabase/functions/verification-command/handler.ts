import start from "../../../contracts/commands/verification.start.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

const routes = new Map<string, CommandRoute>([
  ["verification.start", {
    principals: ["authenticated"],
    validate: compileRequest(start),
  }],
]);

export function createVerificationCommandHandler(
  dependencies: CommandDependencies,
) {
  return createCommandHandler(routes, dependencies);
}
