import {
  type Authenticate,
  requireMfa,
  type VerifiedPrincipal,
} from "./auth.ts";
import { corsHeaders } from "./cors.ts";
import { fail } from "./envelope.ts";
import { CommandError, errorStatus } from "./errors.ts";
import { requireEnabled } from "./flags.ts";
import { log } from "./log.ts";
import { isRequestId, requestId } from "./request_id.ts";
import {
  type CommandResponse,
  readCommandJson,
  type RequestBody,
  type RequestValidator,
} from "./validate.ts";

export interface CommandContext {
  principal: VerifiedPrincipal;
  scope: string;
}

export type CallCommand = (
  name: string,
  context: CommandContext,
  request: RequestBody,
) => Promise<CommandResponse>;

export interface CommandDependencies {
  authenticate: Authenticate;
  callCommand: CallCommand;
  allowedOrigins: readonly string[];
  log?: typeof log;
}

export interface CommandRoute {
  principals: readonly VerifiedPrincipal["kind"][];
  validate: RequestValidator;
  mfa?: { maxAgeSeconds?: number };
  limitAnonymous?: () => void;
  readFeatureEnabled?: () => Promise<boolean>;
}

function deny(kind: VerifiedPrincipal["kind"]): never {
  if (kind === "anonymous") {
    throw new CommandError("UNAUTHENTICATED", "USER_AUTHENTICATION_REQUIRED");
  }
  throw new CommandError("FORBIDDEN_SCOPE", "COMMAND_PRINCIPAL_NOT_ALLOWED");
}

export function createCommandHandler(
  routes: ReadonlyMap<string, CommandRoute>,
  { authenticate, callCommand, allowedOrigins, log: writeLog = log }:
    CommandDependencies,
): (request: Request) => Promise<Response> {
  const principalKinds = new Set(
    [...routes.values()].flatMap((route) => route.principals),
  );
  return async (request) => {
    const origin = request.headers.get("origin");
    const headers = corsHeaders(origin, allowedOrigins);
    const suppliedId = request.headers.get("x-request-id");
    let correlationId = requestId(suppliedId);
    let command: string | undefined;

    function respond(result: CommandResponse, status: number): Response {
      headers.set("X-Request-Id", correlationId);
      headers.set("Cache-Control", "no-store");
      if (headers.has("access-control-allow-origin")) {
        headers.set("Access-Control-Expose-Headers", "x-request-id");
      }
      writeLog({
        request_id: correlationId,
        command,
        status,
        ...("error" in result ? { code: result.error.code } : {}),
      });
      return Response.json(result, { status, headers });
    }

    try {
      if (origin && !headers.has("access-control-allow-origin")) {
        throw new CommandError("FORBIDDEN_SCOPE", "ORIGIN_NOT_ALLOWED");
      }
      if (request.method === "OPTIONS") {
        return new Response(null, { status: 204, headers });
      }
      if (request.method !== "POST") {
        headers.set("Allow", "POST, OPTIONS");
        throw new CommandError("VALIDATION_ERROR", "METHOD_NOT_ALLOWED", 405);
      }

      const principal = await authenticate(request);
      if (!principalKinds.has(principal.kind)) deny(principal.kind);

      const body = await readCommandJson(request);
      const name = body && typeof body === "object" && "command" in body
        ? body.command
        : undefined;
      const route = typeof name === "string" ? routes.get(name) : undefined;
      if (!route || typeof name !== "string" || !route.validate(body)) {
        throw new CommandError("VALIDATION_ERROR", "INVALID_COMMAND_ENVELOPE");
      }
      command = name;
      if (!isRequestId(suppliedId)) correlationId = body.request_id;
      if (!route.principals.includes(principal.kind)) deny(principal.kind);
      if (route.mfa) requireMfa(principal, route.mfa.maxAgeSeconds);
      if (principal.kind === "anonymous") {
        if (!route.limitAnonymous) deny(principal.kind);
        route.limitAnonymous();
      }
      if (route.readFeatureEnabled) {
        await requireEnabled(route.readFeatureEnabled);
      }

      const result = await callCommand(name, { principal, scope: name }, body);
      return respond(
        result,
        "error" in result ? errorStatus(result.error.code) : 200,
      );
    } catch (error) {
      if (error instanceof CommandError) {
        return respond(fail(error.code, error.messageKey), error.status);
      }
      return respond(
        fail("CONFLICT_RETRY", "COMMAND_TEMPORARILY_UNAVAILABLE"),
        503,
      );
    }
  };
}
