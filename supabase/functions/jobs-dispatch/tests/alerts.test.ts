// AT-44: Verifies induced dead letters and threshold breaches emit deduplicated, PII-free alerts.
import assert from "node:assert/strict";
import {
  type AlertMessage,
  dispatchAlerts,
  evaluateHealthAlerts,
} from "../handlers/alerts.ts";

Deno.test("AT-44 induced dead letter and lag breaches trigger alerts without PII", async () => {
  const alerts = evaluateHealthAlerts(
    {
      outbox_lag_seconds: 240,
      dead_letters: 2,
      cron_stale_seconds: 30,
      otp_failures_24h: 12,
      booking_conflicts_24h: 0,
      storage_bytes: 1024,
    },
    undefined,
    "2026-12-24T15:30:00Z",
  );

  assert.equal(alerts.length, 3);
  assert.equal(
    alerts.some((a) =>
      a.rule === "OUTBOX_DEAD_LETTERS" && a.severity === "CRITICAL"
    ),
    true,
  );
  assert.equal(alerts.some((a) => a.rule === "OUTBOX_LAG_HIGH"), true);
  assert.equal(alerts.some((a) => a.rule === "OTP_FAILURE_SPIKE"), true);

  for (const alert of alerts) {
    const serialized = JSON.stringify(alert);
    assert.equal(/\+20\d{8,}/.test(serialized), false);
    assert.equal(/@/.test(serialized), false);
  }

  const delivered: AlertMessage[] = [];
  const sentKeys = new Set<string>();
  const adapter = {
    send: (msg: AlertMessage) => {
      delivered.push(msg);
      return Promise.resolve();
    },
  };

  assert.equal(await dispatchAlerts(alerts, adapter, sentKeys), 3);
  // Deduplicates repeated sweep within the same hour bucket.
  assert.equal(await dispatchAlerts(alerts, adapter, sentKeys), 0);
  assert.equal(delivered.length, 3);
});

Deno.test("AT-44 healthy metrics emit zero alerts", () => {
  const alerts = evaluateHealthAlerts(
    {
      outbox_lag_seconds: 10,
      dead_letters: 0,
      cron_stale_seconds: 25,
      otp_failures_24h: 0,
      booking_conflicts_24h: 1,
      storage_bytes: 500_000,
    },
    undefined,
    "2026-12-24T15:30:00Z",
  );
  assert.deepEqual(alerts, []);
});
