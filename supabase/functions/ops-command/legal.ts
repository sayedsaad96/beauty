import type { TransactionSql } from "npm:postgres@4.2.0";
import publishLegalDoc from "../../../contracts/commands/admin.publishLegalDoc.request.json" with {
  type: "json",
};
import recordPolicy from "../../../contracts/commands/admin.recordEligibilityPolicy.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

type Statement = (
  tx: TransactionSql,
  body: string,
) => Promise<{ response: unknown }[]>;

const commands: [typeof publishLegalDoc | typeof recordPolicy, Statement][] = [
  [
    publishLegalDoc,
    (tx, body) =>
      tx`select command.admin_publish_legal_doc(${body}::text::jsonb) as response`,
  ],
  [
    recordPolicy,
    (tx, body) =>
      tx`select command.admin_record_eligibility_policy(${body}::text::jsonb) as response`,
  ],
];

export const legalRoutes = new Map<string, CommandRoute>(
  commands.map(([schema]) => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);

export const legalStatements = new Map<string, Statement>(
  commands.map(([schema, statement]) => [
    schema.properties.command.const,
    statement,
  ]),
);
