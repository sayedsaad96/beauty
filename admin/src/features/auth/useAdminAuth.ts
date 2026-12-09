import { createContext, useContext } from "react";
import type {
  AdminAuthResult,
  AdminAuthStatus,
  AdminLoginErrorCode,
  AdminMe,
  AdminMfaErrorCode,
  TotpEnrollment,
} from "./types";

export const ADMIN_IDLE_TIMEOUT_MS = 30 * 60 * 1000;
export const ADMIN_IDLE_WARNING_MS = 2 * 60 * 1000;
export const ADMIN_RECENT_MFA_WINDOW_MS = 5 * 60 * 1000;

export interface AdminAuthContextValue {
  status: AdminAuthStatus;
  adminMe: AdminMe | null;
  verifiedFactorId: string | null;
  forbiddenRequestId: string | null;
  idleWarningSecondsLeft: number | null;
  sessionSecondsRemaining: number | null;
  stepUpOpen: boolean;
  signIn: (
    email: string,
    password: string,
  ) => Promise<AdminAuthResult<void, AdminLoginErrorCode>>;
  startTotpEnrollment: () => Promise<
    AdminAuthResult<TotpEnrollment, AdminMfaErrorCode>
  >;
  verifyTotp: (
    factorId: string,
    code: string,
  ) => Promise<AdminAuthResult<void, AdminMfaErrorCode>>;
  signOut: () => Promise<void>;
  extendSession: () => void;
  requireRecentMfa: (maxAgeMs?: number) => Promise<boolean>;
  completeStepUpChallenge: (
    code: string,
  ) => Promise<AdminAuthResult<void, AdminMfaErrorCode>>;
  cancelStepUpChallenge: () => void;
  refreshAuthState: () => Promise<void>;
}

export const AdminAuthContext = createContext<AdminAuthContextValue | null>(
  null,
);

export function useAdminAuth(): AdminAuthContextValue {
  const ctx = useContext(AdminAuthContext);
  if (!ctx) {
    throw new Error("useAdminAuth must be used inside AdminAuthProvider.");
  }
  return ctx;
}
