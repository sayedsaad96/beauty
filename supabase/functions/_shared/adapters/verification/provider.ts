export interface VerificationClientSession {
  checkId: string;
  providerSessionId: string;
  referenceMediaVersion: number;
}

export interface VerificationProvider {
  readonly name: string;
  // The command transaction owns the provider session id. Adapters only turn
  // that committed value into client-safe SDK configuration, so retries never
  // create an untracked session.
  clientSession(
    session: VerificationClientSession,
  ): Record<string, string | number>;
}

export type VerificationSignal = "PASSED" | "FAILED";

export function resultFromSignals(
  liveness: VerificationSignal,
  faceMatch: VerificationSignal,
): "PASSED" | "FAILED" {
  return liveness === "PASSED" && faceMatch === "PASSED"
    ? "PASSED"
    : "FAILED";
}
