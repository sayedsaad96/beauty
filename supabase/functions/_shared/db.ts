import postgres, { type TransactionSql } from "npm:postgres@4.2.0";
import type { CallCommand, CommandContext } from "./command.ts";
import { CommandError } from "./errors.ts";
import { retryWithSameKey } from "./idempotency.ts";
import { isErrorCode, validateResponse } from "./validate.ts";

function databaseUrl(
  value: string,
  loginPattern = /^edge_command(?:\.[a-z0-9]+)?$/,
): URL {
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    throw new Error("Invalid Edge command database URL");
  }
  if (
    !["postgres:", "postgresql:"].includes(url.protocol) ||
    !loginPattern.test(url.username) || !url.hostname ||
    !url.password
  ) {
    throw new Error("Edge commands require a dedicated database login");
  }
  return url;
}

export function connectCommandDatabase(
  connectionString: string,
  rootCertificateBase64?: string,
) {
  const url = databaseUrl(connectionString);
  const loopback = ["127.0.0.1", "localhost", "[::1]"].includes(url.hostname);
  // The URI supplies the endpoint and login. Keep pool and TLS options here.
  url.search = "";
  return postgres(url.toString(), {
    ssl: loopback ? false : {
      rejectUnauthorized: true,
      ca: rootCertificateBase64 === undefined
        ? undefined
        : atob(rootCertificateBase64),
    },
    prepare: false,
    max: 1,
    max_pipeline: 1,
    connect_timeout: 5,
    idle_timeout: 20,
    queue_timeout: 5,
    fetch_types: false,
  });
}

// Provider callbacks use a separate database role so a compromised callback
// cannot invoke user commands. It still uses the same TLS and pool settings.
export function connectVerificationDatabase(
  connectionString: string,
  rootCertificateBase64?: string,
) {
  const url = databaseUrl(connectionString, /^edge_verification$/);
  const loopback = ["127.0.0.1", "localhost", "[::1]"].includes(url.hostname);
  url.search = "";
  return postgres(url.toString(), {
    ssl: loopback ? false : {
      rejectUnauthorized: true,
      ca: rootCertificateBase64 === undefined
        ? undefined
        : atob(rootCertificateBase64),
    },
    prepare: false,
    max: 1,
    max_pipeline: 1,
    connect_timeout: 5,
    idle_timeout: 20,
    queue_timeout: 5,
    fetch_types: false,
  });
}

function commandContext({ principal, scope }: CommandContext): object {
  switch (principal.kind) {
    case "authenticated":
      return {
        principal_kind: principal.kind,
        scope,
        actor_id: principal.actorId,
        aal: principal.aal,
        verified_mfa_time: principal.verifiedMfaTime,
      };
    case "anonymous":
      return { principal_kind: principal.kind, scope };
    case "provider":
      return {
        principal_kind: principal.kind,
        scope,
        provider: principal.provider,
      };
    case "system_job":
      return { principal_kind: principal.kind, scope, job: principal.job };
  }
}

function commandDatabaseError(error: unknown): unknown {
  if (
    !(error instanceof Error) || !("code" in error) ||
    typeof error.code !== "string"
  ) {
    return error;
  }
  if (
    error.code === "P0001" && "detail" in error && isErrorCode(error.detail) &&
    /^[A-Z][A-Z0-9_]{0,79}$/.test(error.message)
  ) {
    return new CommandError(error.detail, error.message);
  }
  return retryWithSameKey(error.code) ?? error;
}

export async function runCommandTransaction<T>(
  sql: ReturnType<typeof connectCommandDatabase>,
  context: CommandContext,
  run: (tx: TransactionSql) => Promise<T>,
  statementTimeoutMs = 5000,
) {
  try {
    return await sql.begin(async (tx) => {
      // Bind serialized JSON as text so the driver's JSON codec cannot encode it again.
      const serialized = JSON.stringify(commandContext(context));
      await tx`
        select set_config('statement_timeout', ${
        String(statementTimeoutMs)
      }, true),
          set_config('beauty.command_context',
            (${serialized}::text::jsonb || jsonb_build_object('transaction_id', pg_current_xact_id()::text))::text,
            true)
      `;
      return await run(tx);
    });
  } catch (error) {
    // begin resolves after COMMIT and rejects after the connection rolls back.
    throw commandDatabaseError(error);
  }
}

export function createCommandCaller(
  sql: ReturnType<typeof connectCommandDatabase>,
): CallCommand {
  return async (name, context, request) => {
    if (
      name !== "system.ping" || context.scope !== name ||
      request.command !== name
    ) {
      throw new CommandError("FORBIDDEN_SCOPE", "COMMAND_ROUTE_NOT_ALLOWED");
    }
    return await runCommandTransaction(sql, context, async (tx) => {
      const [row] = await tx<{ response: unknown }[]>`
        select command.system_ping(${
        JSON.stringify(request)
      }::text::jsonb) as response
      `;
      return validateResponse(row?.response);
    });
  };
}
