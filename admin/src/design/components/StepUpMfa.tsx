import { useState, type ReactNode } from "react";
import { useAdminAuth } from "../../features/auth/useAdminAuth";

export interface StepUpMfaProps {
  children: (trigger: (action: () => void | Promise<void>) => Promise<void>, busy: boolean) => ReactNode;
  maxAgeMs?: number;
}

/**
 * Wraps sensitive admin actions with the 5-minute step-up MFA check (ADR-19).
 */
export function StepUpMfa({ children, maxAgeMs }: StepUpMfaProps) {
  const { requireRecentMfa } = useAdminAuth();
  const [busy, setBusy] = useState(false);

  async function runProtected(action: () => void | Promise<void>) {
    if (busy) return;
    setBusy(true);
    try {
      const ok = await requireRecentMfa(maxAgeMs);
      if (ok) {
        await action();
      }
    } finally {
      setBusy(false);
    }
  }

  return <>{children(runProtected, busy)}</>;
}
