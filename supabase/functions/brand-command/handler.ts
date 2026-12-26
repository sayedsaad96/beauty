import professionalAccess from "../../../contracts/commands/brand.requestProfessionalAccess.request.json" with {
  type: "json",
};
import reviewReply from "../../../contracts/commands/review.reply.request.json" with {
  type: "json",
};
import editorialLicense from "../../../contracts/commands/brand.setEditorialLicense.request.json" with {
  type: "json",
};
import requestOwnershipRecovery from "../../../contracts/commands/brand.requestOwnershipRecovery.request.json" with {
  type: "json",
};
import resourceUpsert from "../../../contracts/commands/resource.upsert.request.json" with {
  type: "json",
};
import resourceRules from "../../../contracts/commands/resource.setCapacityRules.request.json" with {
  type: "json",
};
import blockUpsert from "../../../contracts/commands/timeBlock.upsert.request.json" with {
  type: "json",
};
import blockRemove from "../../../contracts/commands/timeBlock.remove.request.json" with {
  type: "json",
};
import branchHours from "../../../contracts/commands/branch.setHours.request.json" with {
  type: "json",
};
import branchCoverage from "../../../contracts/commands/branch.setCoverage.request.json" with {
  type: "json",
};
import policyVersion from "../../../contracts/commands/policy.publishVersion.request.json" with {
  type: "json",
};
import serviceUpsert from "../../../contracts/commands/service.upsert.request.json" with {
  type: "json",
};
import branchServiceUpsert from "../../../contracts/commands/branchService.upsert.request.json" with {
  type: "json",
};
import branchUpsert from "../../../contracts/commands/branch.upsert.request.json" with {
  type: "json",
};
import create from "../../../contracts/commands/brand.create.request.json" with {
  type: "json",
};
import update from "../../../contracts/commands/brand.update.request.json" with {
  type: "json",
};
import publish from "../../../contracts/commands/brand.publish.request.json" with {
  type: "json",
};
import pause from "../../../contracts/commands/brand.pause.request.json" with {
  type: "json",
};
import commissionOpenDispute from "../../../contracts/commands/commission.openDispute.request.json" with {
  type: "json",
};
import subscriptionVerifyReceipt from "../../../contracts/commands/subscription.verifyReceipt.request.json" with {
  type: "json",
};
import crmImportBatch from "../../../contracts/commands/crm.importBatch.request.json" with {
  type: "json",
};
import crmConfirmAccountLink from "../../../contracts/commands/crm.confirmAccountLink.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";
import { teamRoutes } from "./team.ts";
import { crmRoutes } from "./crm.ts";

const routes = new Map<string, CommandRoute>([
  ["brand.setEditorialLicense", {
    principals: ["authenticated"],
    validate: compileRequest(editorialLicense),
  }],
  ["brand.requestOwnershipRecovery", {
    principals: ["authenticated"],
    validate: compileRequest(requestOwnershipRecovery),
  }],
  ["review.reply", {
    principals: ["authenticated"],
    validate: compileRequest(reviewReply),
  }],
  ["brand.requestProfessionalAccess", {
    principals: ["authenticated"],
    validate: compileRequest(professionalAccess),
  }],
  ["resource.upsert", {
    principals: ["authenticated"],
    validate: compileRequest(resourceUpsert),
  }],
  ["resource.setCapacityRules", {
    principals: ["authenticated"],
    validate: compileRequest(resourceRules),
  }],
  ["timeBlock.upsert", {
    principals: ["authenticated"],
    validate: compileRequest(blockUpsert),
  }],
  ["timeBlock.remove", {
    principals: ["authenticated"],
    validate: compileRequest(blockRemove),
  }],
  ["branch.setHours", {
    principals: ["authenticated"],
    validate: compileRequest(branchHours),
  }],
  ["branch.setCoverage", {
    principals: ["authenticated"],
    validate: compileRequest(branchCoverage),
  }],
  ["policy.publishVersion", {
    principals: ["authenticated"],
    validate: compileRequest(policyVersion),
  }],
  ["service.upsert", {
    principals: ["authenticated"],
    validate: compileRequest(serviceUpsert),
  }],
  ["branchService.upsert", {
    principals: ["authenticated"],
    validate: compileRequest(branchServiceUpsert),
  }],
  ...teamRoutes,
  ...crmRoutes,
  ["crm.importBatch", {
    principals: ["authenticated"],
    validate: compileRequest(crmImportBatch),
  }],
  ["crm.confirmAccountLink", {
    principals: ["authenticated"],
    validate: compileRequest(crmConfirmAccountLink),
  }],
  ["commission.openDispute", {
    principals: ["authenticated"],
    validate: compileRequest(commissionOpenDispute),
  }],
  ["subscription.verifyReceipt", {
    principals: ["authenticated"],
    validate: compileRequest(subscriptionVerifyReceipt),
  }],
  ["branch.upsert", {
    principals: ["authenticated"],
    validate: compileRequest(branchUpsert),
  }],
  ["brand.create", {
    principals: ["authenticated"],
    validate: compileRequest(create),
  }],
  ["brand.update", {
    principals: ["authenticated"],
    validate: compileRequest(update),
  }],
  ["brand.publish", {
    principals: ["authenticated"],
    validate: compileRequest(publish),
  }],
  ["brand.pause", {
    principals: ["authenticated"],
    validate: compileRequest(pause),
  }],
]);
export function createBrandCommandHandler(dependencies: CommandDependencies) {
  return createCommandHandler(routes, dependencies);
}
