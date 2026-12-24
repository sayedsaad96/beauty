import preview from "../../../contracts/commands/booking.preview.request.json" with {
  type: "json",
};
import booking from "../../../contracts/commands/booking.request.request.json" with {
  type: "json",
};
import confirm from "../../../contracts/commands/booking.confirm.request.json" with {
  type: "json",
};
import reject from "../../../contracts/commands/booking.reject.request.json" with {
  type: "json",
};
import depositEvent from "../../../contracts/commands/booking.depositEvent.request.json" with {
  type: "json",
};
import refundEvent from "../../../contracts/commands/booking.refundEvent.request.json" with {
  type: "json",
};
import cancel from "../../../contracts/commands/booking.cancel.request.json" with {
  type: "json",
};
import reschedule from "../../../contracts/commands/booking.reschedule.request.json" with {
  type: "json",
};
import complete from "../../../contracts/commands/booking.complete.request.json" with {
  type: "json",
};
import clientAckCompletion from "../../../contracts/commands/booking.clientAckCompletion.request.json" with {
  type: "json",
};
import markNoShow from "../../../contracts/commands/booking.markNoShow.request.json" with {
  type: "json",
};
import reportDispute from "../../../contracts/commands/booking.reportDispute.request.json" with {
  type: "json",
};
import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";
import { anonymousRateLimit } from "../_shared/ratelimit.ts";
import { compileRequest } from "../_shared/validate.ts";
export function createBookingCommandHandler(
  dependencies: CommandDependencies,
  limit = anonymousRateLimit(120, 60_000),
) {
  return createCommandHandler(
    new Map<string, CommandRoute>([
      ["booking.preview", {
        principals: ["anonymous", "authenticated"],
        validate: compileRequest(preview),
        limitAnonymous: limit,
      }],
      ["booking.request", {
        principals: ["authenticated"],
        validate: compileRequest(booking),
      }],
      ["booking.confirm", {
        principals: ["authenticated"],
        validate: compileRequest(confirm),
      }],
      ["booking.reject", {
        principals: ["authenticated"],
        validate: compileRequest(reject),
      }],
      ["booking.depositEvent", {
        principals: ["authenticated"],
        validate: compileRequest(depositEvent),
      }],
      ["booking.refundEvent", {
        principals: ["authenticated"],
        validate: compileRequest(refundEvent),
      }],
      ["booking.cancel", {
        principals: ["authenticated"],
        validate: compileRequest(cancel),
      }],
      ["booking.reschedule", {
        principals: ["authenticated"],
        validate: compileRequest(reschedule),
      }],
      ["booking.complete", {
        principals: ["authenticated"],
        validate: compileRequest(complete),
      }],
      ["booking.clientAckCompletion", {
        principals: ["authenticated"],
        validate: compileRequest(clientAckCompletion),
      }],
      ["booking.markNoShow", {
        principals: ["authenticated"],
        validate: compileRequest(markNoShow),
      }],
      ["booking.reportDispute", {
        principals: ["authenticated"],
        validate: compileRequest(reportDispute),
      }],
    ]),
    dependencies,
  );
}
