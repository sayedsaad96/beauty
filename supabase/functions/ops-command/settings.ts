import type { TransactionSql } from "npm:postgres@4.2.0";
import flag from "../../../contracts/commands/admin.setFlag.request.json" with {
  type: "json",
};
import config from "../../../contracts/commands/admin.setConfig.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

type Statement = (
  tx: TransactionSql,
  body: string,
) => Promise<{ response: unknown }[]>;
const commands: [typeof flag | typeof config, Statement][] = [
  [
    flag,
    (tx, body) =>
      tx`select command.admin_set_flag(${body}::text::jsonb) as response`,
  ],
  [
    config,
    (tx, body) =>
      tx`select command.admin_set_config(${body}::text::jsonb) as response`,
  ],
];

export const settingRoutes = new Map<string, CommandRoute>(
  commands.map(([schema]) => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);
export const settingStatements = new Map<string, Statement>(
  commands.map(([schema, statement]) => [
    schema.properties.command.const,
    statement,
  ]),
);
