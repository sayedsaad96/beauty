import updateProfile from "../../../contracts/commands/account.updateProfile.request.json" with {
  type: "json",
};
import modelRegister from "../../../contracts/commands/model.register.request.json" with {
  type: "json",
};
import modelUpdateProfile from "../../../contracts/commands/model.updateProfile.request.json" with {
  type: "json",
};
import acceptConsents from "../../../contracts/commands/account.acceptConsents.request.json" with {
  type: "json",
};
import requestDeletion from "../../../contracts/commands/account.requestDeletion.request.json" with {
  type: "json",
};
import requestDataExport from "../../../contracts/commands/account.requestDataExport.request.json" with {
  type: "json",
};
import registerDevice from "../../../contracts/commands/account.registerPushDevice.request.json" with {
  type: "json",
};
import unregisterDevice from "../../../contracts/commands/account.unregisterPushDevice.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { CommandError } from "../_shared/errors.ts";
import { compileRequest } from "../_shared/validate.ts";
import type { createPushTokenProtector } from "./push_token.ts";

const routes = new Map<string, CommandRoute>([
  ["model.register", {
    principals: ["authenticated"],
    validate: compileRequest(modelRegister),
  }],
  ["model.updateProfile", {
    principals: ["authenticated"],
    validate: compileRequest(modelUpdateProfile),
  }],
  ["account.updateProfile", {
    principals: ["authenticated"],
    validate: compileRequest(updateProfile),
  }],
  ["account.acceptConsents", {
    principals: ["authenticated"],
    validate: compileRequest(acceptConsents),
  }],
  ["account.requestDeletion", {
    principals: ["authenticated"],
    validate: compileRequest(requestDeletion),
  }],
  ["account.requestDataExport", {
    principals: ["authenticated"],
    validate: compileRequest(requestDataExport),
  }],
  ["account.registerPushDevice", {
    principals: ["authenticated"],
    validate: compileRequest(registerDevice),
  }],
  ["account.unregisterPushDevice", {
    principals: ["authenticated"],
    validate: compileRequest(unregisterDevice),
  }],
]);

export function createAccountCommandHandler(
  dependencies: CommandDependencies,
  protectToken: ReturnType<typeof createPushTokenProtector>,
) {
  return createCommandHandler(routes, {
    ...dependencies,
    async callCommand(name, context, request) {
      if (name !== "account.registerPushDevice") {
        return await dependencies.callCommand(name, context, request);
      }
      const { token, platform, app_version } = request.payload;
      if (typeof token !== "string") {
        throw new CommandError("VALIDATION_ERROR", "INVALID_PUSH_TOKEN");
      }
      const protectedToken = await protectToken(token);
      return await dependencies.callCommand(name, context, {
        ...request,
        payload: {
          ...protectedToken,
          platform,
          app_version: app_version ?? null,
        },
      });
    },
  });
}
