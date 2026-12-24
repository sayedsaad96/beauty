export type ErrorCode =
  | "UNAUTHENTICATED"
  | "FORBIDDEN_SCOPE"
  | "MFA_REQUIRED"
  | "NOT_TRUSTED"
  | "ELIGIBILITY_PENDING"
  | "SLOT_UNAVAILABLE"
  | "HOLD_EXPIRED"
  | "CASTING_FULL"
  | "TERMS_VERSION_CHANGED"
  | "GRANT_OVERLAP"
  | "BUDGET_EXCEEDED"
  | "REVIEW_NOT_ELIGIBLE"
  | "CONFLICT_RETRY"
  | "CONTENT_RIGHTS_DENIED"
  | "RATE_LIMITED"
  | "VALIDATION_ERROR"
  | "NOT_FOUND"
  | "ILLEGAL_TRANSITION"
  | "QUOTA_EXCEEDED"
  | "FEATURE_DISABLED"
  | "CONFIRMATION_BLOCKED"
  | "VERSION_CONFLICT";

export function errorStatus(code: ErrorCode): number {
  switch (code) {
    case "VALIDATION_ERROR":
      return 400;
    case "UNAUTHENTICATED":
      return 401;
    case "FORBIDDEN_SCOPE":
    case "MFA_REQUIRED":
    case "NOT_TRUSTED":
      return 403;
    case "NOT_FOUND":
      return 404;
    case "VERSION_CONFLICT":
    case "ILLEGAL_TRANSITION":
    case "SLOT_UNAVAILABLE":
    case "CASTING_FULL":
    case "GRANT_OVERLAP":
      return 409;
    case "RATE_LIMITED":
      return 429;
    default:
      return 422;
  }
}

export function isRetryable(code: ErrorCode): boolean {
  return code === "CONFLICT_RETRY";
}

export class CommandError extends Error {
  constructor(
    readonly code: ErrorCode,
    readonly messageKey: string,
    readonly status = errorStatus(code),
  ) {
    super(messageKey);
  }
}
