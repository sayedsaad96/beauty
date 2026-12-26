import type { CallCommand } from "../_shared/command.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { isRequestId } from "../_shared/request_id.ts";
import { validateResponse } from "../_shared/validate.ts";
import { type StaffAuthAdmin, staffAuthUnavailable } from "./auth_admin.ts";
import { accountPermission } from "./accounts.ts";
import { moderationRoutes } from "./moderation.ts";
import { cmsStatements } from "./cms.ts";
import { founderAdminRoutes } from "./founder.ts";
import { grantRoutes } from "./grants.ts";
import { bundleStatements } from "./bundles.ts";
import { settingStatements } from "./settings.ts";
import { legalStatements } from "./legal.ts";
import { p1AdminStatements } from "./p1.ts";

interface StaffAuthPlan {
  state?: unknown;
  action?: unknown;
  operation_id?: unknown;
  lease_id?: unknown;
  invited_user_id?: unknown;
  target_user_id?: unknown;
  send_invite?: unknown;
  factor_ids?: unknown;
  response?: unknown;
}

export function createOpsCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  authAdmin?: StaffAuthAdmin,
): CallCommand {
  return async (name, context, request) => {
    const isAccountCommand = accountPermission(name) !== undefined;
    const statement = cmsStatements.get(name) ?? bundleStatements.get(name) ??
      settingStatements.get(name) ?? legalStatements.get(name) ??
      p1AdminStatements.get(name);
    const isFounderAdmin = founderAdminRoutes.has(name);
    const isGrant = grantRoutes.has(name);
    if (
      (!isAccountCommand && !moderationRoutes.has(name) && !statement &&
        !isFounderAdmin && !isGrant && ![
        "admin.manageStaff",
        "admin.reviewBrandTrust",
        "admin.reviewCasting",
        "admin.resolveDispute",
        "admin.resolveBookingDispute",
        "admin.reviewRecovery",
        "admin.retryOutbox",
        "admin.emergencyWithdraw",
        "admin.exportRestricted",
      ]
        .includes(name)) ||
      context.scope !== name ||
      request.command !== name || context.principal.kind !== "authenticated" ||
      context.principal.aal !== "aal2"
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "COMMAND_ROUTE_NOT_ALLOWED");
    }
    if (isGrant) {
      const body = JSON.stringify(request);
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) =>
          name === "admin.grantPromo"
            ? tx<
              { response: unknown }[]
            >`select command.admin_grant_promo(${body}::text::jsonb) as response`
            : tx<
              { response: unknown }[]
            >`select command.admin_extend_or_revoke_promo(${body}::text::jsonb) as response`,
      );
      return validateResponse(row?.response);
    }
    if (isFounderAdmin) {
      const body = JSON.stringify(request);
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) =>
          name === "admin.issueFounderInvite"
            ? tx<
              { response: unknown }[]
            >`select command.admin_issue_founder_invite(${body}::text::jsonb) as response`
            : tx<
              { response: unknown }[]
            >`select command.admin_revoke_founder_invite(${body}::text::jsonb) as response`,
      );
      return validateResponse(row?.response);
    }
    if (statement) {
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) => statement(tx, JSON.stringify(request)),
      );
      return validateResponse(row?.response);
    }
    if (
      name === "admin.retryOutbox" || name === "admin.emergencyWithdraw" ||
      name === "admin.exportRestricted"
    ) {
      const body = JSON.stringify(request);
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) =>
          name === "admin.retryOutbox"
            ? tx<
              { response: unknown }[]
            >`select command.admin_retry_outbox(${body}::text::jsonb) as response`
            : name === "admin.emergencyWithdraw"
            ? tx<
              { response: unknown }[]
            >`select command.admin_emergency_withdraw(${body}::text::jsonb) as response`
            : tx<
              { response: unknown }[]
            >`select command.admin_export_restricted(${body}::text::jsonb) as response`,
      );
      return validateResponse(row?.response);
    }
    if (moderationRoutes.has(name)) {
      const body = JSON.stringify(request);
      return await runCommandTransaction(sql, context, async (tx) => {
        const [row] = name === "admin.assignCase"
          ? await tx<
            { response: unknown }[]
          >`select command.admin_assign_case(${body}::text::jsonb) as response`
          : name === "admin.decideCase"
          ? await tx<
            { response: unknown }[]
          >`select command.admin_decide_case(${body}::text::jsonb) as response`
          : await tx<
            { response: unknown }[]
          >`select command.admin_moderate_content(${body}::text::jsonb) as response`;
        return validateResponse(row?.response);
      });
    }
    if (isAccountCommand) {
      const body = JSON.stringify(request);
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) =>
          name === "admin.revealSensitive"
            ? tx<
              { response: unknown }[]
            >`select command.admin_reveal_sensitive(${body}::text::jsonb) as response`
            : tx<
              { response: unknown }[]
            >`select command.admin_account_action(${body}::text::jsonb) as response`,
      );
      return validateResponse(row?.response);
    }
    if (name === "admin.reviewRecovery") {
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) =>
          tx<{ response: unknown }[]>`select command.admin_review_recovery(${
            JSON.stringify(request)
          }::text::jsonb) as response`,
      );
      return validateResponse(row?.response);
    }
    if (name === "admin.resolveBookingDispute") {
      const body = JSON.stringify(request);
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) =>
          tx<
            { response: unknown }[]
          >`select command.admin_resolve_booking_dispute(${body}::text::jsonb) as response`,
      );
      return validateResponse(row?.response);
    }
    if (
      name === "admin.reviewBrandTrust" || name === "admin.reviewCasting" ||
      name === "admin.resolveDispute"
    ) {
      return await runCommandTransaction(sql, context, async (tx) => {
        const [row] = name === "admin.resolveDispute"
          ? await tx<
            { response: unknown }[]
          >`select command.admin_resolve_dispute(${
            JSON.stringify(request)
          }::text::jsonb) as response`
          : name === "admin.reviewCasting"
          ? await tx<{ response: unknown }[]>`
          select command.admin_review_casting(${
            JSON.stringify(request)
          }::text::jsonb) as response
        `
          : await tx<{ response: unknown }[]>`
          select command.admin_review_brand_trust(${
            JSON.stringify(request)
          }::text::jsonb) as response
        `;
        return validateResponse(row?.response);
      });
    }
    const action = request.payload.action;
    if (action === "invite" || action === "resetMfa") {
      if (!authAdmin) throw staffAuthUnavailable();
      const body = JSON.stringify(request);
      const plan = await runCommandTransaction(sql, context, async (tx) => {
        const [row] = await tx<{ plan: StaffAuthPlan | null }[]>`
          select command.staff_auth_begin(${body}::text::jsonb) as plan
        `;
        return row?.plan;
      });
      if (plan?.state === "COMPLETED") return validateResponse(plan.response);
      if (
        plan?.state !== "IN_PROGRESS" || plan.action !== action ||
        !isRequestId(plan.lease_id) || !isRequestId(plan.operation_id) ||
        !Array.isArray(plan.factor_ids) || !plan.factor_ids.every(isRequestId)
      ) {
        throw staffAuthUnavailable();
      }
      const { lease_id: leaseId, factor_ids: factorIds } = plan;
      let invitedUserId: string | null = null;
      if (action === "invite") {
        if (isRequestId(plan.invited_user_id)) {
          invitedUserId = plan.invited_user_id;
        } else if (
          plan.send_invite === true && typeof request.payload.email === "string"
        ) {
          invitedUserId = await authAdmin.invite(
            request.payload.email.trim().toLowerCase(),
            plan.operation_id,
          );
        } else {
          throw staffAuthUnavailable();
        }
      } else {
        const target = plan.target_user_id;
        if (!isRequestId(target)) throw staffAuthUnavailable();
        const deletions = await Promise.allSettled(
          factorIds.map((id) => authAdmin.deleteFactor(target, id)),
        );
        if (deletions.some((deletion) => deletion.status === "rejected")) {
          throw staffAuthUnavailable();
        }
      }
      return await runCommandTransaction(sql, context, async (tx) => {
        const [row] = await tx<{ response: unknown }[]>`
          select command.staff_auth_finish(${body}::text::jsonb, ${leaseId}::uuid,
            ${invitedUserId}::uuid, array(
              select value::uuid from pg_catalog.jsonb_array_elements_text(${
          JSON.stringify(factorIds)
        }::text::jsonb)
            )) as response
        `;
        return validateResponse(row?.response);
      });
    }
    return await runCommandTransaction(sql, context, async (tx) => {
      const [row] = await tx<{ response: unknown }[]>`
        select command.admin_manage_staff(${
        JSON.stringify(request)
      }::text::jsonb) as response
      `;
      return validateResponse(row?.response);
    });
  };
}
