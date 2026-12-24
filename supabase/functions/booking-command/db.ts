import { Ajv2020 } from "npm:ajv@8.20.0/dist/2020.js";
import type { TransactionSql } from "npm:postgres@4.2.0";
import previewResponse from "../../../contracts/commands/booking.preview.response.json" with {
  type: "json",
};
import type { CallCommand } from "../_shared/command.ts";
import type { createAttributionSigner } from "../_shared/attribution.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { validateResponse } from "../_shared/validate.ts";

const validateData = new Ajv2020({ strict: true }).compile(
  previewResponse.$defs.data,
);
const mutationFunctions = new Map<
  string,
  (tx: TransactionSql, body: string) => Promise<{ result: unknown }[]>
>([
  [
    "booking.confirm",
    (tx, body) =>
      tx`select command.booking_confirm(${body}::text::jsonb) as result`,
  ],
  [
    "booking.reject",
    (tx, body) =>
      tx`select command.booking_reject(${body}::text::jsonb) as result`,
  ],
  [
    "booking.depositEvent",
    (tx, body) =>
      tx`select command.booking_deposit_event(${body}::text::jsonb) as result`,
  ],
  [
    "booking.refundEvent",
    (tx, body) =>
      tx`select command.booking_refund_event(${body}::text::jsonb) as result`,
  ],
  [
    "booking.cancel",
    (tx, body) =>
      tx`select command.booking_cancel(${body}::text::jsonb) as result`,
  ],
  [
    "booking.reschedule",
    (tx, body) =>
      tx`select command.booking_reschedule(${body}::text::jsonb) as result`,
  ],
  [
    "booking.complete",
    (tx, body) =>
      tx`select command.booking_complete(${body}::text::jsonb) as result`,
  ],
  [
    "booking.clientAckCompletion",
    (tx, body) =>
      tx`select command.booking_client_ack_completion(${body}::text::jsonb) as result`,
  ],
  [
    "booking.markNoShow",
    (tx, body) =>
      tx`select command.booking_mark_no_show(${body}::text::jsonb) as result`,
  ],
  [
    "booking.reportDispute",
    (tx, body) =>
      tx`select command.booking_report_dispute(${body}::text::jsonb) as result`,
  ],
]);
export function createBookingCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
  attribution?: ReturnType<typeof createAttributionSigner>,
): CallCommand {
  return async (name, context, request) => {
    if (
      context.scope !== name || request.command !== name ||
      (context.principal.kind !== "authenticated" &&
        (name !== "booking.preview" || context.principal.kind !== "anonymous"))
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "BOOKING_COMMAND_NOT_ALLOWED");
    }
    if (name === "booking.request") {
      const { attribution_token, ...payload } = request.payload;
      const claims = await attribution?.readSignedClaims(attribution_token) ??
        null;
      const body = JSON.stringify({ ...request, payload });
      const [row] = await runCommandTransaction(sql, context, (tx) =>
        tx`
        select command.booking_request(${body}::text::jsonb, ${
          claims ? JSON.stringify(claims) : null
        }::text::jsonb) as result
      `);
      return validateResponse(row?.result);
    }
    const mutation = mutationFunctions.get(name);
    if (mutation) {
      const body = JSON.stringify(request);
      const [row] = await runCommandTransaction(
        sql,
        context,
        (tx) => mutation(tx, body),
      );
      return validateResponse(row?.result);
    }
    if (name !== "booking.preview") {
      throw new CommandError("FORBIDDEN_SCOPE", "BOOKING_COMMAND_NOT_ALLOWED");
    }
    const [row] = await runCommandTransaction(
      sql,
      context,
      (tx) =>
        tx`select command.booking_preview(${
          JSON.stringify(request)
        }::text::jsonb) as result`,
    );
    const response = validateResponse(row?.result);
    if ("error" in response) return response;
    if (typeof response.next_action !== "string") {
      throw new Error("Invalid booking preview");
    }
    const data: unknown = JSON.parse(response.next_action);
    if (!validateData(data)) throw new Error("Invalid booking preview");
    return response;
  };
}
