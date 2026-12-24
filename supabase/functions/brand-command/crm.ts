import upsertCustomer from "../../../contracts/commands/crm.upsertCustomer.request.json" with {
  type: "json",
};
import addNote from "../../../contracts/commands/crm.addNote.request.json" with {
  type: "json",
};
import eraseCustomer from "../../../contracts/commands/crm.eraseCustomer.request.json" with {
  type: "json",
};
import recordConsent from "../../../contracts/commands/crm.recordConsent.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

const requests = [
  ["crm.upsertCustomer", upsertCustomer],
  ["crm.addNote", addNote],
  ["crm.eraseCustomer", eraseCustomer],
  ["crm.recordConsent", recordConsent],
] as const;

export const crmRoutes = requests.map(
  ([name, schema]): [string, CommandRoute] => [
    name,
    { principals: ["authenticated"], validate: compileRequest(schema) },
  ],
);
