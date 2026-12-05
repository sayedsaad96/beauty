import { CommandError } from "./errors.ts";
import { isRequestId } from "./request_id.ts";

export type VerifiedPrincipal =
  | {
    kind: "authenticated";
    actorId: string;
    aal: "aal1" | "aal2";
    verifiedMfaTime?: string;
  }
  | { kind: "anonymous" }
  | { kind: "provider"; provider: string }
  | { kind: "system_job"; job: string };

export type Authenticate = (request: Request) => Promise<VerifiedPrincipal>;

export function requireMfa(
  principal: VerifiedPrincipal,
  maxAgeSeconds?: number,
): void {
  if (principal.kind !== "authenticated" || principal.aal !== "aal2") {
    throw new CommandError("MFA_REQUIRED", "MFA_REQUIRED");
  }
  if (maxAgeSeconds === undefined) return;
  const age = Date.now() - Date.parse(principal.verifiedMfaTime ?? "");
  if (!Number.isFinite(age) || age < 0 || age > maxAgeSeconds * 1000) {
    throw new CommandError("MFA_REQUIRED", "RECENT_MFA_REQUIRED");
  }
}

interface SupabaseAuthOptions {
  projectUrl: string;
  publishableKey: string;
  fetcher?: typeof fetch;
}

function invalidToken(): never {
  throw new CommandError("UNAUTHENTICATED", "INVALID_ACCESS_TOKEN");
}

function unavailable(): never {
  throw new CommandError("CONFLICT_RETRY", "AUTH_TEMPORARILY_UNAVAILABLE", 503);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function decodeClaims(payload: string): Record<string, unknown> {
  try {
    const base64 = payload.replaceAll("-", "+").replaceAll("_", "/");
    const bytes = Uint8Array.from(
      atob(base64),
      (character) => character.charCodeAt(0),
    );
    const claims: unknown = JSON.parse(
      new TextDecoder("utf-8", { fatal: true }).decode(bytes),
    );
    if (isRecord(claims)) return claims;
  } catch {
    invalidToken();
  }
  return invalidToken();
}

function verifiedMfaTime(amr: unknown, now: number): string | undefined {
  if (!Array.isArray(amr)) return;
  let latest = 0;
  for (const evidence of amr) {
    if (
      isRecord(evidence) && evidence.method === "totp" &&
      typeof evidence.timestamp === "number" &&
      Number.isSafeInteger(evidence.timestamp) &&
      evidence.timestamp <= now
    ) {
      latest = Math.max(latest, evidence.timestamp);
    }
  }
  if (latest > 0) return new Date(latest * 1000).toISOString();
}

export function createSupabaseAuthenticator({
  projectUrl,
  publishableKey,
  fetcher = fetch,
}: SupabaseAuthOptions): Authenticate {
  const issuer = new URL("/auth/v1", projectUrl).href;
  const userEndpoint = `${issuer}/user`;
  return async (request) => {
    const authorization = request.headers.get("authorization");
    if (authorization === null) return { kind: "anonymous" };
    if (authorization.length > 16_384) invalidToken();

    const match = /^Bearer ([\w-]+)\.([\w-]+)\.[\w-]+$/i.exec(authorization);
    if (!match) invalidToken();
    const claims = decodeClaims(match[2]);
    const now = Math.floor(Date.now() / 1000);
    const { sub, aal, exp, is_anonymous: isAnonymous } = claims;
    if (
      claims.iss !== issuer || claims.aud !== "authenticated" ||
      claims.role !== "authenticated" ||
      typeof exp !== "number" || !Number.isSafeInteger(exp) || exp <= now ||
      !isRequestId(sub) || (aal !== "aal1" && aal !== "aal2") ||
      typeof isAnonymous !== "boolean"
    ) {
      invalidToken();
    }

    // Auth checks the signature and session for the exact bearer decoded above.
    let response: Response;
    try {
      response = await fetcher(userEndpoint, {
        headers: { authorization, apikey: publishableKey },
        redirect: "error",
        signal: AbortSignal.timeout(5_000),
      });
    } catch {
      return unavailable();
    }
    if (response.status === 429 || response.status >= 500) {
      await response.body?.cancel();
      return unavailable();
    }
    if (!response.ok) {
      await response.body?.cancel();
      return invalidToken();
    }
    const user: unknown = await response.json().catch(() => unavailable());
    const verifiedAt = Math.floor(Date.now() / 1000);
    if (
      !isRecord(user) || user.id !== sub || exp <= verifiedAt ||
      (user.is_anonymous !== undefined && user.is_anonymous !== isAnonymous)
    ) invalidToken();

    if (isAnonymous) return { kind: "anonymous" };
    const mfaTime = aal === "aal2"
      ? verifiedMfaTime(claims.amr, verifiedAt)
      : undefined;
    return {
      kind: "authenticated",
      actorId: sub,
      aal,
      ...(mfaTime ? { verifiedMfaTime: mfaTime } : {}),
    };
  };
}
