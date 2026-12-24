import rights from "../../../../contracts/commands/rights.changeOrReport.request.json" with {
  type: "json",
};
import portfolio from "../../../../contracts/commands/portfolio.publish.request.json" with {
  type: "json",
};
import { compileRequest } from "../../_shared/validate.ts";

Deno.test("rights and portfolio contracts compile", () => {
  compileRequest(rights);
  compileRequest(portfolio);
});
