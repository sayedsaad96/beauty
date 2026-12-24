// M10-09: Threshold-based operational alerts (NFR-06, NFR-14, FR-A05, ADR-31).
// AT-44. Alerts contain zero PII (aggregates and threshold identifiers only).

export interface HealthMetricsSnapshot {
  outbox_lag_seconds: number;
  dead_letters: number;
  cron_stale_seconds: number;
  otp_failures_24h: number;
  booking_conflicts_24h: number;
  storage_bytes: number;
}

export interface AlertThresholds {
  outbox_lag_seconds: number;
  dead_letters: number;
  cron_stale_seconds: number;
  otp_failures_24h: number;
  booking_conflicts_24h: number;
  storage_budget_bytes: number;
}

export const DEFAULT_ALERT_THRESHOLDS: AlertThresholds = {
  outbox_lag_seconds: 180,
  dead_letters: 1,
  cron_stale_seconds: 180,
  otp_failures_24h: 10,
  booking_conflicts_24h: 10,
  storage_budget_bytes: 5 * 1024 * 1024 * 1024, // 5 GiB warning budget
};

export interface AlertMessage {
  dedupeKey: string;
  severity: "WARNING" | "CRITICAL";
  rule: string;
  observed: number;
  threshold: number;
  summary: string;
  occurredAt: string;
}

export interface AlertAdapter {
  send(alert: AlertMessage): Promise<void>;
}

export class NoopAlertAdapter implements AlertAdapter {
  async send(_alert: AlertMessage): Promise<void> {}
}

export function evaluateHealthAlerts(
  snapshot: HealthMetricsSnapshot,
  thresholds: AlertThresholds = DEFAULT_ALERT_THRESHOLDS,
  nowIso: string = new Date().toISOString(),
): AlertMessage[] {
  const hourBucket = nowIso.slice(0, 13);
  const alerts: AlertMessage[] = [];

  const check = (
    rule: string,
    severity: "WARNING" | "CRITICAL",
    observed: number,
    threshold: number,
    summary: string,
  ) => {
    if (observed >= threshold) {
      alerts.push({
        dedupeKey: `${rule}:${hourBucket}`,
        severity,
        rule,
        observed,
        threshold,
        summary,
        occurredAt: nowIso,
      });
    }
  };

  check(
    "OUTBOX_DEAD_LETTERS",
    "CRITICAL",
    snapshot.dead_letters,
    thresholds.dead_letters,
    `Dead-letter queue reached ${snapshot.dead_letters} (threshold ${thresholds.dead_letters})`,
  );
  check(
    "OUTBOX_LAG_HIGH",
    "WARNING",
    snapshot.outbox_lag_seconds,
    thresholds.outbox_lag_seconds,
    `Outbox lag ${snapshot.outbox_lag_seconds}s >= ${thresholds.outbox_lag_seconds}s`,
  );
  check(
    "CRON_STALE",
    "CRITICAL",
    snapshot.cron_stale_seconds,
    thresholds.cron_stale_seconds,
    `Cron heartbeat stale for ${snapshot.cron_stale_seconds}s >= ${thresholds.cron_stale_seconds}s`,
  );
  check(
    "OTP_FAILURE_SPIKE",
    "WARNING",
    snapshot.otp_failures_24h,
    thresholds.otp_failures_24h,
    `OTP failures in 24h reached ${snapshot.otp_failures_24h} >= ${thresholds.otp_failures_24h}`,
  );
  check(
    "BOOKING_CONFLICT_SPIKE",
    "WARNING",
    snapshot.booking_conflicts_24h,
    thresholds.booking_conflicts_24h,
    `Booking slot conflicts in 24h reached ${snapshot.booking_conflicts_24h} >= ${thresholds.booking_conflicts_24h}`,
  );
  check(
    "STORAGE_BUDGET_HIGH",
    "WARNING",
    snapshot.storage_bytes,
    thresholds.storage_budget_bytes,
    `Tracked storage reached ${snapshot.storage_bytes} bytes >= ${thresholds.storage_budget_bytes} bytes`,
  );

  return alerts;
}

export async function dispatchAlerts(
  alerts: readonly AlertMessage[],
  adapter: AlertAdapter,
  sentKeys: Set<string>,
): Promise<number> {
  let delivered = 0;
  for (const alert of alerts) {
    if (sentKeys.has(alert.dedupeKey)) continue;
    await adapter.send(alert);
    sentKeys.add(alert.dedupeKey);
    delivered++;
  }
  return delivered;
}
