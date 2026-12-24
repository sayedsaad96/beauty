import issue from "../../../contracts/commands/admin.issueFounderInvite.request.json" with {
  type: "json",
};
import revoke from "../../../contracts/commands/admin.revokeFounderInvite.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export const founderAdminRoutes = new Map<string, CommandRoute>(
  [issue, revoke].map((schema) => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);
