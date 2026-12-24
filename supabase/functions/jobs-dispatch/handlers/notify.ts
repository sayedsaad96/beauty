import type { PushAdapter } from "../../_shared/adapters/push/PushAdapter.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../../_shared/db.ts";
import { notificationPush } from "../../_shared/notification_templates.ts";
import { createPushTokenReader } from "../../account-command/push_token.ts";

type PushTarget = {
  notification_id: string;
  device_id: string;
  device_version: number;
  token_ciphertext: string;
  token_fingerprint: string;
};

export function createPushDispatcher(
  sql: ReturnType<typeof connectCommandDatabase>,
  adapter: PushAdapter,
  tokenKey: string,
) {
  const context = {
    scope: "jobs.dispatch",
    principal: { kind: "system_job", job: "jobs.dispatch" },
  } as const;
  const readToken = createPushTokenReader(tokenKey);
  return async () => {
    const targets = await runCommandTransaction(
      sql,
      context,
      (tx) => tx<PushTarget[]>`select * from command.claim_notification_push()`,
    );
    const results = await Promise.allSettled(targets.map(async (target) => {
      const token = await readToken(
        target.token_ciphertext,
        target.token_fingerprint,
      );
      const result = await adapter.send({
        ...notificationPush,
        token,
        notificationId: target.notification_id,
      });
      if (result === "unregistered") {
        await runCommandTransaction(
          sql,
          context,
          (tx) =>
            tx`select command.revoke_notification_push_device(
            ${target.device_id}::uuid,${target.device_version}::integer
          )`,
        );
      }
      return result;
    }));
    return {
      push_attempted: targets.length,
      push_sent:
        results.filter((r) => r.status === "fulfilled" && r.value === "sent")
          .length,
      push_unregistered:
        results.filter((r) =>
          r.status === "fulfilled" && r.value === "unregistered"
        ).length,
      push_failed: results.filter((r) => r.status === "rejected").length,
    };
  };
}
