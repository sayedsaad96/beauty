import createLink from "../../../contracts/commands/share.createLink.request.json" with {
  type: "json",
};
import resolve from "../../../contracts/commands/share.resolve.request.json" with {
  type: "json",
};
import touch from "../../../contracts/commands/attribution.touch.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { anonymousRateLimit } from "../_shared/ratelimit.ts";
import { compileRequest } from "../_shared/validate.ts";

export function createLinkCommandHandler(
  dependencies: CommandDependencies,
  anonymousLimits = {
    resolve: anonymousRateLimit(300, 60_000),
    touch: anonymousRateLimit(120, 60_000),
  },
) {
  const routes = new Map<string, CommandRoute>([
    ["share.createLink", {
      principals: ["authenticated"],
      validate: compileRequest(createLink),
    }],
    ["share.resolve", {
      principals: ["anonymous", "authenticated"],
      validate: compileRequest(resolve),
      limitAnonymous: anonymousLimits.resolve,
    }],
    ["attribution.touch", {
      principals: ["anonymous", "authenticated"],
      validate: compileRequest(touch),
      limitAnonymous: anonymousLimits.touch,
    }],
  ]);
  return createCommandHandler(routes, dependencies);
}
