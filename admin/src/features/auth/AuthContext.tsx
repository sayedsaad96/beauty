import {
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
  type ReactNode,
} from "react";
import { createSupabaseAuthAdapter } from "./supabaseAuthAdapter";
import {
  ADMIN_IDLE_TIMEOUT_MS,
  ADMIN_IDLE_WARNING_MS,
  ADMIN_RECENT_MFA_WINDOW_MS,
  AdminAuthContext,
  type AdminAuthContextValue,
} from "./useAdminAuth";
import type {
  AdminAuthAdapter,
  AdminAuthResult,
  AdminAuthStatus,
  AdminMe,
  AdminMfaErrorCode,
  TotpFactorSummary,
} from "./types";

interface StepUpRequest {
  factorId: string;
  resolve: (verified: boolean) => void;
}

function makeRequestRef(): string {
  if (typeof crypto !== "undefined" && typeof crypto.randomUUID === "function") {
    return crypto.randomUUID();
  }
  return `req-${Date.now()}`;
}

export interface AdminAuthProviderProps {
  children: ReactNode;
  adapter?: AdminAuthAdapter;
  idleTimeoutMs?: number;
  idleWarningMs?: number;
  now?: () => number;
}

export function AdminAuthProvider({
  children,
  adapter: providedAdapter,
  idleTimeoutMs = ADMIN_IDLE_TIMEOUT_MS,
  idleWarningMs = ADMIN_IDLE_WARNING_MS,
  now = Date.now,
}: AdminAuthProviderProps) {
  const adapter = useMemo(
    () => providedAdapter ?? createSupabaseAuthAdapter(),
    [providedAdapter],
  );

  const [status, setStatus] = useState<AdminAuthStatus>("loading");
  const [adminMe, setAdminMe] = useState<AdminMe | null>(null);
  const [verifiedFactorId, setVerifiedFactorId] = useState<string | null>(null);
  const [forbiddenRequestId, setForbiddenRequestId] = useState<string | null>(
    null,
  );
  const [idleWarningSecondsLeft, setIdleWarningSecondsLeft] = useState<
    number | null
  >(null);
  const [sessionSecondsRemaining, setSessionSecondsRemaining] = useState<
    number | null
  >(null);
  const [stepUp, setStepUp] = useState<StepUpRequest | null>(null);

  const lastActivityRef = useRef<number>(now());
  const lastMfaVerifiedAtRef = useRef<number | null>(null);
  const manualSignOutRef = useRef<boolean>(false);

  const evaluateSession = useCallback(async () => {
    try {
      const hasSession = await adapter.hasActiveSession();
      if (!hasSession) {
        lastMfaVerifiedAtRef.current = null;
        setAdminMe(null);
        setVerifiedFactorId(null);
        setForbiddenRequestId(null);
        setIdleWarningSecondsLeft(null);
        setStatus((prev) =>
          prev === "session_expired" ? "session_expired" : "unauthenticated",
        );
        return;
      }

      const [assurance, factors] = await Promise.all([
        adapter.getAssuranceLevel(),
        adapter.listTotpFactors(),
      ]);
      const verifiedFactor: TotpFactorSummary | undefined = factors.find(
        (f) => f.status === "verified",
      );
      setVerifiedFactorId(verifiedFactor?.id ?? null);

      if (assurance.lastTotpVerifiedAtMs !== null) {
        lastMfaVerifiedAtRef.current = Math.max(
          lastMfaVerifiedAtRef.current ?? 0,
          assurance.lastTotpVerifiedAtMs,
        );
      }

      if (assurance.currentLevel !== "aal2") {
        setAdminMe(null);
        setForbiddenRequestId(null);
        setStatus(
          verifiedFactor ? "needs_mfa_challenge" : "needs_mfa_enroll",
        );
        return;
      }

      const me = await adapter.fetchAdminMe();
      if (!me) {
        setAdminMe(null);
        setForbiddenRequestId(makeRequestRef());
        setStatus("forbidden");
        return;
      }

      lastActivityRef.current = now();
      setAdminMe(me);
      setForbiddenRequestId(null);
      setSessionSecondsRemaining(Math.ceil(idleTimeoutMs / 1000));
      setStatus("authorized");
    } catch {
      setAdminMe(null);
      setForbiddenRequestId(makeRequestRef());
      setSessionSecondsRemaining(null);
      setStatus("forbidden");
    }
  }, [adapter, idleTimeoutMs, now]);

  useEffect(() => {
    let active = true;
    Promise.resolve().then(() => {
      if (active) void evaluateSession();
    });
    const unsubscribe = adapter.subscribeAuthChanges((event) => {
      if (!active) return;
      if (event === "SIGNED_OUT") {
        lastMfaVerifiedAtRef.current = null;
        setAdminMe(null);
        setVerifiedFactorId(null);
        setIdleWarningSecondsLeft(null);
        if (manualSignOutRef.current) {
          manualSignOutRef.current = false;
          setStatus("unauthenticated");
        } else {
          setStatus((prev) =>
            prev === "authorized" || prev === "session_expired"
              ? "session_expired"
              : "unauthenticated",
          );
        }
        return;
      }
      if (
        event === "SIGNED_IN" ||
        event === "MFA_CHALLENGE_VERIFIED" ||
        event === "TOKEN_REFRESHED"
      ) {
        void evaluateSession();
      }
    });
    return () => {
      active = false;
      unsubscribe();
    };
  }, [adapter, evaluateSession]);

  const extendSession = useCallback(() => {
    lastActivityRef.current = now();
    setIdleWarningSecondsLeft(null);
    setSessionSecondsRemaining(Math.ceil(idleTimeoutMs / 1000));
  }, [idleTimeoutMs, now]);

  useEffect(() => {
    if (status !== "authorized") return;

    lastActivityRef.current = now();
    const recordActivity = () => {
      const elapsed = now() - lastActivityRef.current;
      // Only silently extend while not already in the final warning window.
      if (elapsed < idleTimeoutMs - idleWarningMs) {
        lastActivityRef.current = now();
      }
    };

    const events: (keyof WindowEventMap)[] = [
      "pointerdown",
      "keydown",
      "mousemove",
      "scroll",
    ];
    for (const eventName of events) {
      window.addEventListener(eventName, recordActivity, { passive: true });
    }

    const timer = window.setInterval(() => {
      const elapsed = now() - lastActivityRef.current;
      const remaining = idleTimeoutMs - elapsed;
      if (remaining <= 0) {
        window.clearInterval(timer);
        setIdleWarningSecondsLeft(null);
        setSessionSecondsRemaining(0);
        setStatus("session_expired");
        void adapter.signOut();
      } else {
        const remainingSec = Math.ceil(remaining / 1000);
        setSessionSecondsRemaining(remainingSec);
        if (remaining <= idleWarningMs) {
          setIdleWarningSecondsLeft(remainingSec);
        } else {
          setIdleWarningSecondsLeft(null);
        }
      }
    }, 1000);

    return () => {
      window.clearInterval(timer);
      for (const eventName of events) {
        window.removeEventListener(eventName, recordActivity);
      }
    };
  }, [adapter, idleTimeoutMs, idleWarningMs, now, status]);

  const signIn = useCallback(
    async (email: string, password: string) => {
      manualSignOutRef.current = false;
      lastMfaVerifiedAtRef.current = null;
      const result = await adapter.signInWithPassword(email.trim(), password);
      if (result.ok) {
        await evaluateSession();
      }
      return result;
    },
    [adapter, evaluateSession],
  );

  const startTotpEnrollment = useCallback(
    () => adapter.enrollTotp(),
    [adapter],
  );

  const verifyTotp = useCallback(
    async (factorId: string, code: string) => {
      const result = await adapter.verifyTotp(factorId, code.trim());
      if (result.ok) {
        lastMfaVerifiedAtRef.current = now();
        await evaluateSession();
      }
      return result;
    },
    [adapter, evaluateSession, now],
  );

  const signOut = useCallback(async () => {
    manualSignOutRef.current = true;
    setStepUp((pending) => {
      pending?.resolve(false);
      return null;
    });
    await adapter.signOut();
    setAdminMe(null);
    setVerifiedFactorId(null);
    setForbiddenRequestId(null);
    setIdleWarningSecondsLeft(null);
    setStatus("unauthenticated");
  }, [adapter]);

  const requireRecentMfa = useCallback(
    async (maxAgeMs = ADMIN_RECENT_MFA_WINDOW_MS): Promise<boolean> => {
      if (status !== "authorized") return false;
      const assurance = await adapter.getAssuranceLevel();
      const serverTs = assurance.lastTotpVerifiedAtMs;
      const latestTs = Math.max(
        lastMfaVerifiedAtRef.current ?? 0,
        serverTs ?? 0,
      );
      if (latestTs > 0 && now() - latestTs <= maxAgeMs) {
        return true;
      }
      const factorId =
        verifiedFactorId ??
        (await adapter.listTotpFactors()).find((f) => f.status === "verified")
          ?.id;
      if (!factorId) return false;
      return new Promise<boolean>((resolve) => {
        setStepUp({ factorId, resolve });
      });
    },
    [adapter, now, status, verifiedFactorId],
  );

  const completeStepUpChallenge = useCallback(
    async (code: string): Promise<AdminAuthResult<void, AdminMfaErrorCode>> => {
      if (!stepUp) return { ok: false, error: "UNKNOWN" };
      const result = await adapter.verifyTotp(stepUp.factorId, code.trim());
      if (result.ok) {
        lastMfaVerifiedAtRef.current = now();
        const resolver = stepUp.resolve;
        setStepUp(null);
        resolver(true);
      }
      return result;
    },
    [adapter, now, stepUp],
  );

  const cancelStepUpChallenge = useCallback(() => {
    setStepUp((pending) => {
      pending?.resolve(false);
      return null;
    });
  }, []);

  const value = useMemo<AdminAuthContextValue>(
    () => ({
      status,
      adminMe,
      verifiedFactorId,
      forbiddenRequestId,
      idleWarningSecondsLeft,
      sessionSecondsRemaining,
      stepUpOpen: stepUp !== null,
      signIn,
      startTotpEnrollment,
      verifyTotp,
      signOut,
      extendSession,
      requireRecentMfa,
      completeStepUpChallenge,
      cancelStepUpChallenge,
      refreshAuthState: evaluateSession,
    }),
    [
      status,
      adminMe,
      verifiedFactorId,
      forbiddenRequestId,
      idleWarningSecondsLeft,
      sessionSecondsRemaining,
      stepUp,
      signIn,
      startTotpEnrollment,
      verifyTotp,
      signOut,
      extendSession,
      requireRecentMfa,
      completeStepUpChallenge,
      cancelStepUpChallenge,
      evaluateSession,
    ],
  );

  return (
    <AdminAuthContext.Provider value={value}>
      {children}
    </AdminAuthContext.Provider>
  );
}
