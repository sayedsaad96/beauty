import restrict from "../../../contracts/commands/admin.restrictAccount.request.json" with {
  type: "json",
};
import unrestrict from "../../../contracts/commands/admin.unrestrictAccount.request.json" with {
  type: "json",
};
import reveal from "../../../contracts/commands/admin.revealSensitive.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

const accountCommands = new Map<string, { schema: object; permission: string }>(
  [
    ["admin.restrictAccount", {
      schema: restrict,
      permission: "ACCOUNT_RESTRICT",
    }],
    ["admin.unrestrictAccount", {
      schema: unrestrict,
      permission: "ACCOUNT_RESTRICT",
    }],
    ["admin.revealSensitive", {
      schema: reveal,
      permission: "SENSITIVE_REVEAL",
    }],
  ],
);

export const accountRoutes = Array.from(
  accountCommands,
  ([name, { schema }]): [string, CommandRoute] => [
    name,
    {
      principals: ["authenticated"],
      mfa: { maxAgeSeconds: 300 },
      validate: compileRequest(schema),
    },
  ],
);

export function accountPermission(name: string): string | undefined {
  return accountCommands.get(name)?.permission;
}
