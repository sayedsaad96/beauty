export type AdminStaffRole = "OWNER_SUPERADMIN" | "TRUST_SAFETY";

export interface AdminMe {
  role: AdminStaffRole;
  permissions: string[];
  aal: "aal2";
}

export interface TotpFactorSummary {
  id: string;
  status: "verified" | "unverified";
  friendlyName?: string;
}

export interface TotpEnrollment {
  factorId: string;
  qrCodeSvg: string;
  secret: string;
  uri: string;
}

export interface AssuranceLevelSummary {
  currentLevel: "aal1" | "aal2" | null;
  nextLevel: "aal1" | "aal2" | null;
  lastTotpVerifiedAtMs: number | null;
}

export type AdminLoginErrorCode =
  | "INVALID_CREDENTIALS"
  | "RATE_LIMITED"
  | "NETWORK_ERROR"
  | "UNKNOWN";

export type AdminMfaErrorCode =
  | "INVALID_CODE"
  | "RATE_LIMITED"
  | "ENROLL_FAILED"
  | "NETWORK_ERROR"
  | "UNKNOWN";

export type AdminAuthResult<T, E extends string> =
  | { ok: true; data: T }
  | { ok: false; error: E };

export type AdminAuthStatus =
  | "loading"
  | "unauthenticated"
  | "needs_mfa_enroll"
  | "needs_mfa_challenge"
  | "authorized"
  | "forbidden"
  | "session_expired";

export interface AdminAuthAdapter {
  hasActiveSession(): Promise<boolean>;
  signInWithPassword(
    email: string,
    password: string,
  ): Promise<AdminAuthResult<void, AdminLoginErrorCode>>;
  getAssuranceLevel(): Promise<AssuranceLevelSummary>;
  listTotpFactors(): Promise<TotpFactorSummary[]>;
  enrollTotp(): Promise<AdminAuthResult<TotpEnrollment, AdminMfaErrorCode>>;
  verifyTotp(
    factorId: string,
    code: string,
  ): Promise<AdminAuthResult<void, AdminMfaErrorCode>>;
  fetchAdminMe(): Promise<AdminMe | null>;
  signOut(): Promise<void>;
  subscribeAuthChanges(onEvent: (event: string) => void): () => void;
}
