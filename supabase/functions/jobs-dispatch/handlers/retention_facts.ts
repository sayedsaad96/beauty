import type { OutboxEvent } from "../dispatch.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../../_shared/db.ts";

export function createOutboxDelivery(
  sql: ReturnType<typeof connectCommandDatabase>,
  pushEnabled: boolean,
) {
  return (event: OutboxEvent) =>
    runCommandTransaction(sql, {
      scope: "jobs.dispatch",
      principal: { kind: "system_job", job: "jobs.dispatch" },
    }, async (tx) => {
      const [row] = await tx<{ result: boolean }[]>`
        select command.deliver_outbox_event(
          ${event.id}::uuid, ${event.claim_token}::uuid, ${pushEnabled}::boolean
        ) as result
      `;
      return row.result;
    });
}
