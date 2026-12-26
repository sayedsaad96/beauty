import { useCallback, useEffect, useState } from "react";
import { DataTable, PageState, StatusPill } from "../../design/components";
import { useAdminFeatureFlag } from "../../lib/p1Flags";
import "../audit-health/operations.css";
import { loadCampaignFunnels, type FunnelCohortRow } from "./p1AnalyticsApi";

export function AdvancedAnalyticsPage({
  enabled,
  envName,
  rows,
}: {
  enabled?: boolean;
  envName?: string;
  rows?: readonly FunnelCohortRow[];
}) {
  const flag = useAdminFeatureFlag("advanced_analytics", enabled, envName);
  const [liveRows, setLiveRows] = useState<FunnelCohortRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);

  const reload = useCallback(() => {
    setLoadError(false);
    setLiveRows(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!flag.enabled || rows !== undefined) return;
    let active = true;
    loadCampaignFunnels()
      .then((data) => {
        if (!active) return;
        setLiveRows(data);
        setLoadError(false);
      })
      .catch(() => {
        if (!active) return;
        setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [flag.enabled, rows, refreshTick]);

  if (!flag.enabled) {
    return (
      <section className="operations-page">
        <h1>تحليلات الحملات والمجموعات المتقدمة (P1)</h1>
        <div className="callout-panel">
          <StatusPill enumCode="FLAG_OFF" label="ميزة معطّلة" tone="neutral" />
          <p>
            ميزة <code>advanced_analytics</code> معطّلة افتراضيًا لحين توفر
            بيانات مجمّعة موافَق عليها.
          </p>
        </div>
      </section>
    );
  }

  const effectiveRows = rows ?? liveRows ?? [];
  const status =
    rows !== undefined
      ? "ready"
      : loadError
        ? "error"
        : liveRows === null
          ? "loading"
          : "ready";

  return (
    <section className="operations-page">
      <h1>تحليلات الحملات والمجموعات المتقدمة (P1)</h1>
      <div className="callout-panel">
        <p>
          تجميعات تحترم الخصوصية فقط (دون أرقام هواتف أو بيانات شخصية). المنح
          الترويجية لا تُحتسب أبدًا كإيرادات.
        </p>
      </div>
      <PageState status={status} onRetry={reload}>
        <DataTable
          caption="قمع التحويل حسب الشريحة"
          rows={[...effectiveRows]}
          rowKey={(r) => r.segment}
          columns={[
            { key: "segment", header: "الشريحة", render: (r) => r.segment },
            {
              key: "invited",
              header: "دعوات",
              render: (r) => String(r.invited),
            },
            {
              key: "onboarded",
              header: "تفعيل",
              render: (r) => String(r.onboarded),
            },
            {
              key: "firstAction",
              header: "أول حجز/كاستينج",
              render: (r) => String(r.firstAction),
            },
            {
              key: "week4Return",
              header: "عودة الأسبوع 4",
              render: (r) => String(r.week4Return),
            },
            {
              key: "trialToPaid",
              header: "تجربة ← مدفوع",
              render: (r) => String(r.trialToPaid),
            },
            {
              key: "cost",
              header: "تكلفة الحملة (ج.م)",
              render: (r) => String(r.campaignCostEgp),
            },
          ]}
        />
      </PageState>
    </section>
  );
}
