import submit from "../../../contracts/commands/review.submitCollaboration.request.json" with {
  type: "json",
};
import submitService from "../../../contracts/commands/review.submitService.request.json" with {
  type: "json",
};
import report from "../../../contracts/commands/review.report.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export function createReviewCommandHandler(dependencies: CommandDependencies) {
  const routes = new Map<string, CommandRoute>([["review.submitCollaboration", {
    principals: ["authenticated"],
    validate: compileRequest(submit),
  }], ["review.submitService", {
    principals: ["authenticated"],
    validate: compileRequest(submitService),
  }], ["review.report", {
    principals: ["authenticated"],
    validate: compileRequest(report),
  }]]);
  return createCommandHandler(routes, dependencies);
}
