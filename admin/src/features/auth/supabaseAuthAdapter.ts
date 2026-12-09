import type { AuthError, SupabaseClient } from "@supabase/supabase-js";
import { getAdminSupabaseClient } from "../../lib/supabase";
import type {
  AdminAuthAdapter,
  AdminAuthResult,
  AdminLoginErrorCode,
  AdminMe,
  AdminMfaErrorCode,
  AdminStaffRole,
  AssuranceLevelSummary,
  TotpEnrollment,
  TotpFactorSummary,
} from "./types";

function mapLoginError(error: AuthError | unknown): AdminLoginErrorCode {
  if (error && typeof error === "object") {
    const authErr = error as { status?: number; code?: string; message?: string };
    const code = (authErr.code ?? "").toLowerCase();
    const message = (authErr.message ?? "").toLowerCase();
    if (
      authErr.status === 429 ||
      code.includes("rate_limit") ||
      message.includes("too many") ||
      message.includes("rate limit")
    ) {
      return "RATE_LIMITED";
    }
    if (
      code === "invalid_credentials" ||
      message.includes("invalid login credentials") ||
      authErr.status === 400
    ) {
      return "INVALID_CREDENTIALS";
    }
    if (message.includes("fetch") || message.includes("network")) {
      return "NETWORK_ERROR";
    }
  }
  return "UNKNOWN";
}

function mapMfaError(error: unknown): AdminMfaErrorCode {
  if (error && typeof error === "object") {
    const err = error as { status?: number; code?: string; message?: string };
    const code = (err.code ?? "").toLowerCase();
    const message = (err.message ?? "").toLowerCase();
    if (
      err.status === 429 ||
      code.includes("rate_limit") ||
      message.includes("too many")
    ) {
      return "RATE_LIMITED";
    }
    if (
      code.includes("mfa") ||
      code.includes("invalid") ||
      message.includes("invalid totp") ||
      message.includes("invalid code") ||
      err.status === 422 ||
      err.status === 400
    ) {
      return "INVALID_CODE";
    }
    if (message.includes("fetch") || message.includes("network")) {
      return "NETWORK_ERROR";
    }
  }
  return "UNKNOWN";
}

function parseAal(value: string | null | undefined): "aal1" | "aal2" | null {
  if (value === "aal1" || value === "aal2") return value;
  return null;
}

function parseStaffRole(value: unknown): AdminStaffRole | null {
  if (value === "OWNER_SUPERADMIN" || value === "TRUST_SAFETY") {
    return value;
  }
  return null;
}

export function createSupabaseAuthAdapter(
  providedClient?: SupabaseClient,
): AdminAuthAdapter {
  const tryClient = (): SupabaseClient | null => {
    if (providedClient) return providedClient;
    try {
      return getAdminSupabaseClient();
    } catch {
      return null;
    }
  };

  return {
    async hasActiveSession() {
      const client = tryClient();
      if (!client) return false;
      const { data, error } = await client.auth.getSession();
      if (error) return false;
      return data.session !== null;
    },

    async signInWithPassword(
      email: string,
      password: string,
    ): Promise<AdminAuthResult<void, AdminLoginErrorCode>> {
      const client = tryClient();
      if (!client) return { ok: false, error: "NETWORK_ERROR" };
      try {
        const { error } = await client.auth.signInWithPassword({
          email,
          password,
        });
        if (error) return { ok: false, error: mapLoginError(error) };
        return { ok: true, data: undefined };
      } catch (err) {
        return { ok: false, error: mapLoginError(err) };
      }
    },

    async getAssuranceLevel(): Promise<AssuranceLevelSummary> {
      const client = tryClient();
      if (!client) {
        return {
          currentLevel: null,
          nextLevel: null,
          lastTotpVerifiedAtMs: null,
        };
      }
      const { data, error } =
        await client.auth.mfa.getAuthenticatorAssuranceLevel();
      if (error || !data) {
        return {
          currentLevel: null,
          nextLevel: null,
          lastTotpVerifiedAtMs: null,
        };
      }
      let lastTotpVerifiedAtMs: number | null = null;
      const methods = data.currentAuthenticationMethods ?? [];
      for (const entry of methods) {
        if (
          typeof entry === "object" &&
          entry !== null &&
          entry.method === "totp" &&
          typeof entry.timestamp === "number"
        ) {
          const ms = entry.timestamp * 1000;
          if (lastTotpVerifiedAtMs === null || ms > lastTotpVerifiedAtMs) {
            lastTotpVerifiedAtMs = ms;
          }
        }
      }
      return {
        currentLevel: parseAal(data.currentLevel),
        nextLevel: parseAal(data.nextLevel),
        lastTotpVerifiedAtMs,
      };
    },

    async listTotpFactors(): Promise<TotpFactorSummary[]> {
      const client = tryClient();
      if (!client) return [];
      const { data, error } = await client.auth.mfa.listFactors();
      if (error || !data) return [];
      return (data.totp ?? []).map((factor) => ({
        id: factor.id,
        status: factor.status === "verified" ? "verified" : "unverified",
        friendlyName: factor.friendly_name,
      }));
    },

    async enrollTotp(): Promise<
      AdminAuthResult<TotpEnrollment, AdminMfaErrorCode>
    > {
      const client = tryClient();
      if (!client) return { ok: false, error: "NETWORK_ERROR" };
      try {
        const { data, error } = await client.auth.mfa.enroll({
          factorType: "totp",
          friendlyName: "Beauty Admin",
        });
        if (error || !data || data.type !== "totp") {
          return { ok: false, error: "ENROLL_FAILED" };
        }
        return {
          ok: true,
          data: {
            factorId: data.id,
            qrCodeSvg: data.totp.qr_code,
            secret: data.totp.secret,
            uri: data.totp.uri,
          },
        };
      } catch (err) {
        return { ok: false, error: mapMfaError(err) };
      }
    },

    async verifyTotp(
      factorId: string,
      code: string,
    ): Promise<AdminAuthResult<void, AdminMfaErrorCode>> {
      const client = tryClient();
      if (!client) return { ok: false, error: "NETWORK_ERROR" };
      try {
        const challenge = await client.auth.mfa.challenge({ factorId });
        if (challenge.error || !challenge.data) {
          return { ok: false, error: mapMfaError(challenge.error) };
        }
        const verify = await client.auth.mfa.verify({
          factorId,
          challengeId: challenge.data.id,
          code,
        });
        if (verify.error) {
          return { ok: false, error: mapMfaError(verify.error) };
        }
        return { ok: true, data: undefined };
      } catch (err) {
        return { ok: false, error: mapMfaError(err) };
      }
    },

    async fetchAdminMe(): Promise<AdminMe | null> {
      const client = tryClient();
      if (!client) return null;
      const { data, error } = await client
        .from("v_admin_me")
        .select("role, permissions, aal")
        .maybeSingle();
      if (error || !data) return null;
      const role = parseStaffRole(data.role);
      if (!role || data.aal !== "aal2") return null;
      const permissions = Array.isArray(data.permissions)
        ? data.permissions.filter((p): p is string => typeof p === "string")
        : [];
      return { role, permissions, aal: "aal2" };
    },

    async signOut() {
      const client = tryClient();
      if (!client) return;
      await client.auth.signOut();
    },

    subscribeAuthChanges(onEvent: (event: string) => void) {
      const client = tryClient();
      if (!client) return () => undefined;
      const { data } = client.auth.onAuthStateChange((event) => {
        onEvent(event);
      });
      return () => data.subscription.unsubscribe();
    },
  };
}
