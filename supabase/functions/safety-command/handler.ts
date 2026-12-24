import report from "../../../contracts/commands/safety.report.request.json" with {
  type: "json",
};
import block from "../../../contracts/commands/safety.block.request.json" with {
  type: "json",
};
import unblock from "../../../contracts/commands/safety.unblock.request.json" with {
  type: "json",
};
import appeal from "../../../contracts/commands/safety.appeal.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

const routes = new Map<string, CommandRoute>([
  ["safety.report", {
    principals: ["authenticated"],
    validate: compileRequest(report),
  }],
  ["safety.block", {
    principals: ["authenticated"],
    validate: compileRequest(block),
  }],
  ["safety.unblock", {
    principals: ["authenticated"],
    validate: compileRequest(unblock),
  }],
  ["safety.appeal", {
    principals: ["authenticated"],
    validate: compileRequest(appeal),
  }],
]);

export function createSafetyCommandHandler(dependencies: CommandDependencies) {
  return createCommandHandler(routes, dependencies);
}
