import resolveDispute from "../../../contracts/commands/admin.resolveDispute.request.json" with {
  type: "json",
};
import resolveBookingDispute from "../../../contracts/commands/admin.resolveBookingDispute.request.json" with {
  type: "json",
};
import reviewRecovery from "../../../contracts/commands/admin.reviewRecovery.request.json" with {
  type: "json",
};
import manageStaff from "../../../contracts/commands/admin.manageStaff.request.json" with {
  type: "json",
};
import reviewBrandTrust from "../../../contracts/commands/admin.reviewBrandTrust.request.json" with {
  type: "json",
};
import reviewCasting from "../../../contracts/commands/admin.reviewCasting.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { CommandError } from "../_shared/errors.ts";
import { compileRequest } from "../_shared/validate.ts";
import { accountPermission, accountRoutes } from "./accounts.ts";
import { moderationRoutes } from "./moderation.ts";
import { cmsRoutes } from "./cms.ts";
import { founderAdminRoutes } from "./founder.ts";
import { grantRoutes } from "./grants.ts";
import { bundleRoutes } from "./bundles.ts";
import { settingRoutes } from "./settings.ts";
import { legalRoutes } from "./legal.ts";
import { p1AdminPermission, p1AdminRoutes } from "./p1.ts";
import retryOutbox from "../../../contracts/commands/admin.retryOutbox.request.json" with {
  type: "json",
};
import emergency from "../../../contracts/commands/admin.emergencyWithdraw.request.json" with {
  type: "json",
};
import restrictedExport from "../../../contracts/commands/admin.exportRestricted.request.json" with {
  type: "json",
};

const routes = new Map<string, CommandRoute>([
  ["admin.manageStaff", {
    principals: ["authenticated"],
    validate: compileRequest(manageStaff),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.reviewBrandTrust", {
    principals: ["authenticated"],
    validate: compileRequest(reviewBrandTrust),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.reviewCasting", {
    principals: ["authenticated"],
    validate: compileRequest(reviewCasting),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.resolveDispute", {
    principals: ["authenticated"],
    validate: compileRequest(resolveDispute),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.resolveBookingDispute", {
    principals: ["authenticated"],
    validate: compileRequest(resolveBookingDispute),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.reviewRecovery", {
    principals: ["authenticated"],
    validate: compileRequest(reviewRecovery),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.retryOutbox", {
    principals: ["authenticated"],
    validate: compileRequest(retryOutbox),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.emergencyWithdraw", {
    principals: ["authenticated"],
    validate: compileRequest(emergency),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.exportRestricted", {
    principals: ["authenticated"],
    validate: compileRequest(restrictedExport),
    mfa: { maxAgeSeconds: 300 },
  }],
  ...accountRoutes,
  ...moderationRoutes,
  ...cmsRoutes,
  ...founderAdminRoutes,
  ...grantRoutes,
  ...bundleRoutes,
  ...settingRoutes,
  ...legalRoutes,
  ...p1AdminRoutes,
]);

export function createOpsCommandHandler(
  dependencies: CommandDependencies,
  canManageStaff: (request: Request, permission?: string) => Promise<boolean>,
) {
  return (request: Request) =>
    createCommandHandler(routes, {
      ...dependencies,
      async callCommand(name, context, body) {
        const permission = p1AdminPermission(name) ??
          accountPermission(name) ??
          (grantRoutes.has(name) || bundleRoutes.has(name)
            ? "GRANTS_MANAGE"
            : settingRoutes.has(name) || name === "admin.emergencyWithdraw"
            ? "FLAGS_MANAGE"
            : name === "admin.retryOutbox" || name === "admin.exportRestricted"
            ? "AUDIT_READ"
            : founderAdminRoutes.has(name)
            ? "INVITES_MANAGE"
            : cmsRoutes.has(name) || legalRoutes.has(name)
            ? "CMS_PUBLISH"
            : name === "admin.manageStaff"
            ? "STAFF_MANAGE"
            : name === "admin.reviewCasting"
            ? "CASTING_REVIEW"
            : name === "admin.reviewRecovery"
            ? "RECOVERY_REVIEW"
            : "MODERATION_DECIDE");
        const restrictsAccount = name === "admin.decideCase" &&
          ["RESTRICT_SCOPE", "SUSPEND_ACCOUNT", "MODIFY"].some(
            (decision) => decision === body.payload.decision,
          );
        if (
          !await canManageStaff(request, permission) ||
          (restrictsAccount &&
            !await canManageStaff(request, "ACCOUNT_RESTRICT"))
        ) {
          throw new CommandError(
            "FORBIDDEN_SCOPE",
            "ADMIN_PERMISSION_REQUIRED",
          );
        }
        return await dependencies.callCommand(name, context, body);
      },
    })(request);
}

export function createStaffAccessReader(
  projectUrl: string,
  publishableKey: string,
  fetcher = fetch,
) {
  const url = new URL("/rest/v1/v_admin_me?select=permissions", projectUrl);
  return async (
    request: Request,
    permission = "STAFF_MANAGE",
  ): Promise<boolean> => {
    const authorization = request.headers.get("authorization");
    if (!authorization) return false;
    const response = await fetcher(url, {
      headers: { authorization, apikey: publishableKey },
      redirect: "error",
      signal: AbortSignal.timeout(5_000),
    });
    if (!response.ok) {
      await response.body?.cancel();
      if (response.status === 401 || response.status === 403) return false;
      throw new CommandError("CONFLICT_RETRY", "ADMIN_ACCESS_UNAVAILABLE", 503);
    }
    const rows: unknown = await response.json();
    if (!Array.isArray(rows) || rows.length !== 1) return false;
    const permissions: unknown = rows[0]?.permissions;
    return Array.isArray(permissions) && permissions.includes(permission);
  };
}
