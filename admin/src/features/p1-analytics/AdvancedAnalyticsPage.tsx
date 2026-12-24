import { DataTable, StatusPill } from "../../design/components";
import "../audit-health/operations.css";

interface FunnelCohortRow {
  segment: string;
  invited: number;
  onboarded: number;
  firstAction: number;
  week4Return: number;
  trialToPaid: number;
  campaignCostEgp: number;
}

const EMPTY_COHORTS: FunnelCohortRow[] = [];

export function AdvancedAnalyticsPage({
  enabled = false,
  rows = EMPTY_COHORTS,
}: {
  enabled?: boolean;
  rows?: readonly FunnelCohortRow[];
}) {
  if (!enabled) {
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

  return (
    <section className="operations-page">
      <h1>تحليلات الحملات والمجموعات المتقدمة (P1)</h1>
      <div className="callout-panel">
        <p>
          تجميعات تحترم الخصوصية فقط (دون أرقام هواتف أو بيانات شخصية). المنح
          الترويجية لا تُحتسب أبدًا كإيرادات.
        </p>
      </div>
      <DataTable
        caption="قمع التحويل حسب الشريحة"
        rows={[...rows]}
        rowKey={(r) => r.segment}
        columns={[
          { key: "segment", header: "الشريحة", render: (r) => r.segment },
          { key: "invited", header: "دعوات", render: (r) => String(r.invited) },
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
    </section>
  );
}
