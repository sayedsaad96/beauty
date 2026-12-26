import type { TransactionSql } from "npm:postgres@4.2.0";
import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";
import { teamResponse, teamStatements } from "./team.ts";
import { crmRoutes } from "./crm.ts";

type Statement = (
  tx: TransactionSql,
  body: string,
) => Promise<{ response: unknown }[]>;
const statements = new Map<string, Statement>([
  [
    "brand.setEditorialLicense",
    (tx, body) =>
      tx`select command.brand_set_editorial_license(${body}::text::jsonb) as response`,
  ],
  [
    "brand.requestOwnershipRecovery",
    (tx, body) =>
      tx`select command.brand_request_ownership_recovery(${body}::text::jsonb) as response`,
  ],
  [
    "review.reply",
    (tx, body) =>
      tx`select command.service_review_command(${body}::text::jsonb) as response`,
  ],
  ...crmRoutes.map(([name]): [string, Statement] => [
    name,
    (tx, body) =>
      tx`select command.crm_customer_command(${body}::text::jsonb) as response`,
  ]),
  [
    "crm.importBatch",
    (tx, body) =>
      tx`select command.p1_import_crm_batch(${body}::text::jsonb) as response`,
  ],
  [
    "crm.confirmAccountLink",
    (tx, body) =>
      tx`select command.p1_confirm_crm_account_link(${body}::text::jsonb) as response`,
  ],
  [
    "commission.openDispute",
    (tx, body) =>
      tx`select command.p1_open_commission_dispute(${body}::text::jsonb) as response`,
  ],
  [
    "subscription.verifyReceipt",
    (tx, body) =>
      tx`select command.p1_verify_subscription_receipt(${body}::text::jsonb) as response`,
  ],
  [
    "brand.requestProfessionalAccess",
    (tx, body) =>
      tx`select command.brand_request_professional_access(${body}::text::jsonb) as response`,
  ],
  [
    "resource.upsert",
    (tx, body) =>
      tx`select command.resource_upsert(${body}::text::jsonb) as response`,
  ],
  [
    "resource.setCapacityRules",
    (tx, body) =>
      tx`select command.resource_set_capacity_rules(${body}::text::jsonb) as response`,
  ],
  [
    "timeBlock.upsert",
    (tx, body) =>
      tx`select command.time_block_upsert(${body}::text::jsonb) as response`,
  ],
  [
    "timeBlock.remove",
    (tx, body) =>
      tx`select command.time_block_remove(${body}::text::jsonb) as response`,
  ],
  [
    "branch.setHours",
    (tx, body) =>
      tx`select command.branch_set_hours(${body}::text::jsonb) as response`,
  ],
  [
    "branch.setCoverage",
    (tx, body) =>
      tx`select command.branch_set_coverage(${body}::text::jsonb) as response`,
  ],
  [
    "policy.publishVersion",
    (tx, body) =>
      tx`select command.policy_publish_version(${body}::text::jsonb) as response`,
  ],
  [
    "service.upsert",
    (tx, body) =>
      tx`select command.service_upsert(${body}::text::jsonb) as response`,
  ],
  [
    "branchService.upsert",
    (tx, body) =>
      tx`select command.branch_service_upsert(${body}::text::jsonb) as response`,
  ],
  ...teamStatements,
  [
    "branch.upsert",
    (tx, body) =>
      tx`select command.branch_upsert(${body}::text::jsonb) as response`,
  ],
  [
    "brand.create",
    (tx, body) =>
      tx`select command.brand_create(${body}::text::jsonb) as response`,
  ],
  [
    "brand.update",
    (tx, body) =>
      tx`select command.brand_update(${body}::text::jsonb) as response`,
  ],
  [
    "brand.publish",
    (tx, body) =>
      tx`select command.brand_publish(${body}::text::jsonb) as response`,
  ],
  [
    "brand.pause",
    (tx, body) =>
      tx`select command.brand_pause(${body}::text::jsonb) as response`,
  ],
]);
export function createBrandCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  linkDomain?: string,
): CallCommand {
  return async (name, context, request) => {
    const statement = statements.get(name);
    if (
      !statement || name !== context.scope || name !== request.command ||
      context.principal.kind !== "authenticated"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "BRAND_COMMAND_NOT_ALLOWED");
    }
    return await runCommandTransaction(sql, context, async (tx) => {
      const [row] = await statement(tx, JSON.stringify(request));
      return validateResponse(teamResponse(name, row?.response, linkDomain));
    });
  };
}
