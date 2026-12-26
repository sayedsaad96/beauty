import modelPortfolio from "../../../contracts/commands/model.portfolioUpsert.request.json" with {
  type: "json",
};
import upsertItem from "../../../contracts/commands/portfolio.upsertItem.request.json" with {
  type: "json",
};
import setServiceLinks from "../../../contracts/commands/portfolio.setServiceLinks.request.json" with {
  type: "json",
};
import publish from "../../../contracts/commands/portfolio.publish.request.json" with {
  type: "json",
};
import hide from "../../../contracts/commands/portfolio.hide.request.json" with {
  type: "json",
};
import validateVideo from "../../../contracts/commands/portfolio.validateVideo.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";
import { assetRoutes } from "./assets.ts";

const routes = new Map<string, CommandRoute>([
  ...assetRoutes,
  ["model.portfolioUpsert", {
    principals: ["authenticated"],
    validate: compileRequest(modelPortfolio),
  }],
  ["portfolio.upsertItem", {
    principals: ["authenticated"],
    validate: compileRequest(upsertItem),
  }],
  ["portfolio.setServiceLinks", {
    principals: ["authenticated"],
    validate: compileRequest(setServiceLinks),
  }],
  ["portfolio.publish", {
    principals: ["authenticated"],
    validate: compileRequest(publish),
  }],
  ["portfolio.hide", {
    principals: ["authenticated"],
    validate: compileRequest(hide),
  }],
  ["portfolio.validateVideo", {
    principals: ["authenticated"],
    validate: compileRequest(validateVideo),
  }],
]);

export function createMediaCommandHandler(dependencies: CommandDependencies) {
  return createCommandHandler(routes, dependencies);
}
