import { CommandError } from "./errors.ts";

const retryableDbCodes = new Set([
  "40001",
  "40P01",
  "55P03",
  "57014",
  "57P01",
  "57P02",
  "57P03",
  "CONNECT_TIMEOUT",
  "CONNECTION_CLOSED",
  "CONNECTION_DESTROYED",
  "CONNECTION_ENDED",
  "QUEUE_TIMEOUT",
  "EPIPE",
  "ETIMEDOUT",
  "ECONNREFUSED",
  "ECONNRESET",
]);

export function retryWithSameKey(sqlState: string): CommandError | undefined {
  // The caller may have lost the response after commit. PostgreSQL owns replay.
  if (sqlState.startsWith("08") || retryableDbCodes.has(sqlState)) {
    return new CommandError(
      "CONFLICT_RETRY",
      "COMMAND_RETRY_WITH_SAME_KEY",
      503,
    );
  }
}
