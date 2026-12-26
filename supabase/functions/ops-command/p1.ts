import type { TransactionSql } from "npm:postgres@4.2.0";
import approveDualAction from "../../../contracts/commands/admin.approveDualAction.request.json" with {
  type: "json",
};
import approveFeaturedPlacement from "../../../contracts/commands/admin.approveFeaturedPlacement.request.json" with {
  type: "json",
};
import approveMarketingCampaign from "../../../contracts/commands/admin.approveMarketingCampaign.request.json" with {
  type: "json",
};
import cmsApproveSchedule from "../../../contracts/commands/admin.cmsApproveSchedule.request.json" with {
  type: "json",
};
import cmsSubmitReview from "../../../contracts/commands/admin.cmsSubmitReview.request.json" with {
  type: "json",
};
import dryRunCampaign from "../../../contracts/commands/admin.dryRunCampaign.request.json" with {
  type: "json",
};
import requestDualAction from "../../../contracts/commands/admin.requestDualAction.request.json" with {
  type: "json",
};
import recordCommissionEntry from "../../../contracts/commands/commission.recordEntry.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

type Statement = (
  tx: TransactionSql,
  body: string,
) => Promise<{ response: unknown }[]>;

type P1Schema =
  | typeof cmsSubmitReview
  | typeof cmsApproveSchedule
  | typeof approveFeaturedPlacement
  | typeof dryRunCampaign
  | typeof approveMarketingCampaign
  | typeof recordCommissionEntry
  | typeof requestDualAction
  | typeof approveDualAction;

const commands: [P1Schema, string, Statement][] = [
  [
    cmsSubmitReview,
    "CMS_PUBLISH",
    (tx, body) =>
      tx`select command.admin_cms_submit_review(${body}::text::jsonb) as response`,
  ],
  [
    cmsApproveSchedule,
    "CMS_PUBLISH",
    (tx, body) =>
      tx`select command.admin_cms_approve_schedule(${body}::text::jsonb) as response`,
  ],
  [
    approveFeaturedPlacement,
    "CMS_PUBLISH",
    (tx, body) =>
      tx`select command.admin_approve_featured_placement(${body}::text::jsonb) as response`,
  ],
  [
    dryRunCampaign,
    "CMS_PUBLISH",
    (tx, body) =>
      tx`select command.admin_dry_run_campaign(${body}::text::jsonb) as response`,
  ],
  [
    approveMarketingCampaign,
    "CMS_PUBLISH",
    (tx, body) =>
      tx`select command.admin_approve_marketing_campaign(${body}::text::jsonb) as response`,
  ],
  [
    recordCommissionEntry,
    "GRANTS_MANAGE",
    (tx, body) =>
      tx`select command.p1_record_commission_entry(${body}::text::jsonb) as response`,
  ],
  [
    requestDualAction,
    "GRANTS_MANAGE",
    (tx, body) =>
      tx`select command.admin_request_dual_action(${body}::text::jsonb) as response`,
  ],
  [
    approveDualAction,
    "GRANTS_MANAGE",
    (tx, body) =>
      tx`select command.admin_approve_dual_action(${body}::text::jsonb) as response`,
  ],
];

const permissions = new Map<string, string>(
  commands.map(([schema, permission]) => [
    schema.properties.command.const,
    permission,
  ]),
);

export function p1AdminPermission(name: string): string | undefined {
  return permissions.get(name);
}

export const p1AdminRoutes = new Map<string, CommandRoute>(
  commands.map(([schema]) => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);

export const p1AdminStatements = new Map<string, Statement>(
  commands.map(([schema, , statement]) => [
    schema.properties.command.const,
    statement,
  ]),
);
