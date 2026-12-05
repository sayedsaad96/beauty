import requestSchema from "../../../../contracts/commands/system.ping.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../../_shared/command.ts";
import { compileRequest } from "../../_shared/validate.ts";

export const systemPingRoute: CommandRoute = {
  principals: ["authenticated"],
  validate: compileRequest(requestSchema),
};
