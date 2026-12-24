import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import type { OtpOutcome, OtpQuotaKeys } from "./handler.ts";

const smsContext = {
  principal: { kind: "provider", provider: "supabase_auth" },
  scope: "auth.send_sms",
} as const;

export function createOtpReservation(
  sql: ReturnType<typeof connectCommandDatabase>,
) {
  return async (
    { phoneKey, deviceKey, eventKey }: OtpQuotaKeys,
  ): Promise<void> => {
    await runCommandTransaction(sql, smsContext, async (tx) => {
      await tx`select command.reserve_sms_otp(${phoneKey}, ${deviceKey}, ${eventKey})`;
    }, 2000);
  };
}

export function createOtpOutcomeRecorder(
  sql: ReturnType<typeof connectCommandDatabase>,
  synthetic: boolean,
) {
  return async (eventKey: string, outcome: OtpOutcome): Promise<void> => {
    await runCommandTransaction(sql, smsContext, async (tx) => {
      await tx`select command.record_sms_otp_outcome(${eventKey},${outcome},${synthetic})`;
    }, 1000);
  };
}
