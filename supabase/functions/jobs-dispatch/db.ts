import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import type { JobStore, OutboxEvent } from "./dispatch.ts";
import { createOutboxDelivery } from "./handlers/retention_facts.ts";

export function createJobStore(
  sql: ReturnType<typeof connectCommandDatabase>,
  cleanupMedia?: () => Promise<number>,
  pushEnabled = false,
): JobStore {
  const context = {
    scope: "jobs.dispatch",
    principal: { kind: "system_job", job: "jobs.dispatch" },
  } as const;
  return {
    claim: () =>
      runCommandTransaction(sql, context, async (tx) => {
        const [row] = await tx<
          { result: OutboxEvent[] }[]
        >`select command.claim_outbox_batch() as result`;
        return row.result;
      }),
    complete: createOutboxDelivery(sql, pushEnabled),
    fail: (event) =>
      runCommandTransaction(sql, context, async (tx) => {
        const [row] = await tx<{ result: boolean }[]>`
        select command.fail_outbox(${event.id}::uuid, ${event.claim_token}::uuid, 'OUTBOX_HANDLER_FAILED') as result
      `;
        return row.result;
      }),
    async sweep() {
      const result = await runCommandTransaction(sql, context, async (tx) => {
        const [row] = await tx<
          { result: Record<string, number> }[]
        >`select command.sweep_expirations() as result`;
        return row.result;
      }, 15000);
      // A failure to queue reminders must leave the completed expiry sweep
      // committed. The next scheduled run can retry the reminders separately.
      const reminders = await runCommandTransaction(
        sql,
        context,
        async (tx) => {
          const [row] = await tx<
            { result: number }[]
          >`select command.queue_due_notifications() as result`;
          return row.result;
        },
      );
      let homeAddressesBlanked = -1;
      try {
        homeAddressesBlanked = await runCommandTransaction(
          sql,
          context,
          async (tx) => {
            const [row] = await tx<
              { result: number }[]
            >`select command.blank_expired_home_addresses() as result`;
            return row.result;
          },
        );
      } catch {
        homeAddressesBlanked = -1;
      }
      let profilesAnonymized = -1;
      try {
        profilesAnonymized = await runCommandTransaction(
          sql,
          context,
          async (tx) => {
            const [row] = await tx<
              { result: number }[]
            >`select command.process_pending_deletions() as result`;
            return row.result;
          },
        );
      } catch {
        profilesAnonymized = -1;
      }
      const maintenance = {
        ...result,
        notification_reminders: reminders,
        home_addresses_blanked: homeAddressesBlanked,
        profiles_anonymized: profilesAnonymized,
      };
      // The Storage worker runs outside the database transaction. Exact
      // generation cleanup remains queued until the object deletion succeeds.
      if (!cleanupMedia) return maintenance;
      return { ...maintenance, media_cleaned: await cleanupMedia() };
    },
  };
}
