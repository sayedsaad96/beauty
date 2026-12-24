import assignCase from "../../../contracts/commands/admin.assignCase.request.json" with {
  type: "json",
};
import decideCase from "../../../contracts/commands/admin.decideCase.request.json" with {
  type: "json",
};
import moderateContent from "../../../contracts/commands/admin.moderateContent.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export const moderationRoutes = new Map<string, CommandRoute>(
  [assignCase, decideCase, moderateContent].map((
    schema,
  ): [string, CommandRoute] => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);
