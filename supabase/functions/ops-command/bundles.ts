import type { TransactionSql } from "npm:postgres@4.2.0";
import approve from "../../../contracts/commands/admin.approveBenefitBundle.request.json" with {
  type: "json",
};
import retire from "../../../contracts/commands/admin.retireBenefitBundle.request.json" with {
  type: "json",
};
import upsert from "../../../contracts/commands/admin.upsertBenefitBundleDraft.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

type Statement = (
  tx: TransactionSql,
  body: string,
) => Promise<{ response: unknown }[]>;
const commands: [typeof approve | typeof retire | typeof upsert, Statement][] =
  [
    [
      upsert,
      (tx, body) =>
        tx`select command.admin_upsert_benefit_bundle_draft(${body}::text::jsonb) as response`,
    ],
    [
      approve,
      (tx, body) =>
        tx`select command.admin_approve_benefit_bundle(${body}::text::jsonb) as response`,
    ],
    [
      retire,
      (tx, body) =>
        tx`select command.admin_retire_benefit_bundle(${body}::text::jsonb) as response`,
    ],
  ];

export const bundleRoutes = new Map<string, CommandRoute>(
  commands.map(([schema]) => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);
export const bundleStatements = new Map<string, Statement>(
  commands.map(([schema, statement]) => [
    schema.properties.command.const,
    statement,
  ]),
);
