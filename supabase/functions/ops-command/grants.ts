import issue from "../../../contracts/commands/admin.grantPromo.request.json" with {
  type: "json",
};
import extend from "../../../contracts/commands/admin.extendPromo.request.json" with {
  type: "json",
};
import revoke from "../../../contracts/commands/admin.revokePromo.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export const grantRoutes = new Map<string, CommandRoute>(
  [issue, extend, revoke].map((schema) => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);
