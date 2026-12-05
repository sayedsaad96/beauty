import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import type { OtpQuotaKeys } from "./handler.ts";

export function createOtpReservation(
  sql: ReturnType<typeof connectCommandDatabase>,
) {
  return async (
    { phoneKey, deviceKey, eventKey }: OtpQuotaKeys,
  ): Promise<void> => {
    await runCommandTransaction(sql, {
      principal: { kind: "provider", provider: "supabase_auth" },
      scope: "auth.send_sms",
    }, async (tx) => {
      await tx`select command.reserve_sms_otp(${phoneKey}, ${deviceKey}, ${eventKey})`;
    }, 2000);
  };
}
