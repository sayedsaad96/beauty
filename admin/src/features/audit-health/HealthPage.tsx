import { useEffect, useState, type FormEvent } from "react";
import { DataTable, Dialog, PageState } from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  loadHealth,
  makeRetryCommand,
  retryOutbox,
  RetryCommandError,
  type DeadLetter,
  type HealthMetrics,
  type RetryCommand,
  type SafetyPeriod,
} from "./operationsApi";

const number = new Intl.NumberFormat("ar-EG", { maximumFractionDigits: 2 });
const dateTime = new Intl.DateTimeFormat("ar-EG", {
  dateStyle: "short",
  timeStyle: "short",
  timeZone: "Africa/Cairo",
});
const severityLabels = [
  ["CRITICAL", "حرج"],
  ["HIGH", "مرتفع"],
  ["MEDIUM", "متوسط"],
  ["NORMAL", "عادي"],
] as const;

function showTime(value: string | null) {
  return value ? dateTime.format(new Date(value)) : "—";
}

function Metric({
  label,
  value,
  threshold,
}: {
  label: string;
  value: number | null;
  threshold?: number;
}) {
  const warning =
    value !== null && threshold !== undefined && value >= threshold;
  return (
    <div>
      <dt>{label}</dt>
      <dd>
        {value === null ? "—" : number.format(value)}
        {warning && (
          <span className="status-pill status-pill-warning">
            {" "}
            بلغ حد التنبيه ({number.format(threshold)})
          </span>
        )}
      </dd>
    </div>
  );
}

function HealthMetricsPanel({ data }: { data: HealthMetrics }) {
  const {
    outbox,
    otp_24h: otp,
    storage,
    thresholds,
    cost_estimates_egp: cost,
  } = data;
  return (
    <section aria-label="مؤشرات التشغيل">
      <h2>مؤشرات التشغيل</h2>
      <dl className="metrics-grid">
        <Metric label="مهام بانتظار التنفيذ" value={outbox.pending_count} />
        <Metric label="مهام قيد التنفيذ" value={outbox.processing_count} />
        <Metric
          label="مهام توقفت بعد فشل متكرر"
          value={outbox.dead_count}
          threshold={thresholds.dead_letters}
        />
        <Metric
          label="تأخر أقدم مهمة مستحقة بالثواني"
          value={outbox.oldest_due_lag_seconds}
          threshold={thresholds.outbox_lag_seconds}
        />
        <Metric label="رسائل OTP المرسلة خلال 24 ساعة" value={otp.sent} />
        <Metric
          label="فشل إرسال OTP خلال 24 ساعة"
          value={otp.failed}
          threshold={thresholds.otp_failures_24h}
        />
        <Metric
          label="طلبات OTP المحجوبة بسبب حد الاستخدام خلال 24 ساعة"
          value={otp.rate_limited}
        />
        <Metric
          label="تعارضات تأكيد الحجوزات خلال 24 ساعة"
          value={data.booking_conflicts_24h}
          threshold={thresholds.booking_conflicts_24h}
        />
        <Metric
          label="نتائج أوامر مسجلة خلال 24 ساعة"
          value={data.recorded_command_outcomes_24h}
        />
        <Metric label="ملفات الوسائط المسجلة" value={storage.tracked_assets} />
        <Metric
          label="حجم الوسائط المسجلة تقديريًا بالميجابايت"
          value={storage.estimated_bytes / 1048576}
        />
        <Metric
          label="تكلفة OTP التقديرية خلال 24 ساعة بالجنيه"
          value={cost.otp_24h}
        />
        <Metric
          label="تكلفة الوسائط المسجلة التقديرية شهريًا بالجنيه"
          value={cost.tracked_storage_month}
        />
      </dl>
    </section>
  );
}

function SafetyMetrics({ periods }: { periods: SafetyPeriod[] }) {
  const [periodId, setPeriodId] = useState("");
  const selected =
    periods.find((period) => period.period_start === periodId) ?? periods[0];
  if (!selected) return <p>لا توجد فترات لعرضها.</p>;
  const { metrics } = selected;
  return (
    <>
      <div className="field">
        <label htmlFor="safety-period">بداية الفترة بتوقيت القاهرة</label>
        <select
          id="safety-period"
          value={selected.period_start}
          onChange={(event) => setPeriodId(event.target.value)}
        >
          {periods.map((period) => (
            <option key={period.period_start}>{period.period_start}</option>
          ))}
        </select>
      </div>
      <DataTable
        caption="البلاغات حسب الخطورة"
        rows={severityLabels}
        rowKey={(row) => row[0]}
        columns={[
          { key: "severity", header: "الخطورة", render: (row) => row[1] },
          {
            key: "open",
            header: "بلاغات فُتحت",
            render: (row) => metrics.reports_opened_by_severity[row[0]] ?? 0,
          },
          {
            key: "closed",
            header: "بلاغات حُسمت",
            render: (row) => metrics.reports_closed_by_severity[row[0]] ?? 0,
          },
        ]}
      />
      <dl className="metrics-grid">
        <Metric
          label="متوسط ساعات البت"
          value={metrics.mean_time_to_action_hours}
        />
        <Metric
          label="الحالات اللي صدر فيها قرار"
          value={metrics.cases_actioned}
        />
        <Metric
          label="موافقات أول Casting"
          value={metrics.first_casting_approvals}
        />
        <Metric
          label="رفض أول Casting"
          value={metrics.first_casting_rejections}
        />
        <Metric
          label="دعوات المؤسسين المفعّلة"
          value={metrics.founder_activations}
        />
        <Metric label="الحجوزات المكتملة" value={metrics.completed_bookings} />
        <Metric label="منح Pro الصادرة" value={metrics.grants_issued} />
        <Metric label="منح Pro المنتهية" value={metrics.grants_expired} />
        <Metric
          label="حسابات نفّذت أول إجراء"
          value={metrics.action_return_30d.cohort_size}
        />
        <Metric
          label="حسابات اكتملت لها فترة القياس"
          value={metrics.action_return_30d.matured_30d}
        />
        <Metric
          label="حسابات عادت بإجراء خلال 30 يومًا"
          value={metrics.action_return_30d.returned_30d}
        />
      </dl>
    </>
  );
}

export function HealthPage() {
  const { adminMe, requireRecentMfa } = useAdminAuth();
  const owner = adminMe?.role === "OWNER_SUPERADMIN";
  const [data, setData] = useState<Awaited<
    ReturnType<typeof loadHealth>
  > | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refresh, setRefresh] = useState(0);
  const [monthly, setMonthly] = useState(false);
  const [selected, setSelected] = useState<DeadLetter | null>(null);
  const [reason, setReason] = useState("");
  const [pending, setPending] = useState<RetryCommand | null>(null);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState("");
  const [success, setSuccess] = useState(false);

  useEffect(() => {
    let active = true;
    loadHealth(owner)
      .then((snapshot) => {
        if (active) {
          setData(snapshot);
          setLoadError(false);
        }
      })
      .catch(() => {
        if (active) setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [owner, refresh]);

  function open(event: DeadLetter) {
    setSelected(event);
    setReason("");
    setFailure("");
    setSuccess(false);
  }

  function resetDialog() {
    setSelected(null);
    setPending(null);
    setFailure("");
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selected || busy || !reason.trim()) return;
    const command = pending ?? makeRetryCommand(selected, reason.trim());
    setBusy(true);
    setFailure("");
    try {
      if (!(await requireRecentMfa())) return;
      await retryOutbox(command);
      resetDialog();
      setSuccess(true);
      setRefresh((value) => value + 1);
    } catch (error) {
      if (error instanceof RetryCommandError && error.definitive) {
        setPending(null);
        setFailure("تم رفض إعادة المحاولة. راجعي حالة المهمة وصلاحية الجلسة.");
        setRefresh((value) => value + 1);
      } else {
        setPending(command);
        setFailure("تعذّر تأكيد النتيجة. أعيدي إرسال نفس الطلب.");
      }
    } finally {
      setBusy(false);
    }
  }

  return (
    <section dir="rtl" className="operations-page">
      <h1>صحة النظام والسلامة</h1>
      {success && <p role="status">المهمة في انتظار إعادة التنفيذ.</p>}
      <PageState
        status={loadError ? "error" : data ? "ready" : "loading"}
        onRetry={() => setRefresh((value) => value + 1)}
      >
        {data && (
          <>
            <button
              className="btn btn-ghost"
              onClick={() => setRefresh((value) => value + 1)}
            >
              تحديث
            </button>
            <HealthMetricsPanel data={data.health} />
            <DataTable
              caption="آخر تشغيل للمهام المجدولة"
              rows={data.cron}
              rowKey={(row) => row.job_name}
              columns={[
                {
                  key: "job",
                  header: "المهمة",
                  render: (row) => <span dir="ltr">{row.job_name}</span>,
                },
                {
                  key: "started",
                  header: "بدأت",
                  render: (row) => showTime(row.last_started_at),
                },
                {
                  key: "finished",
                  header: "انتهت",
                  render: (row) => showTime(row.last_finished_at),
                },
                {
                  key: "status",
                  header: "حالة الجدولة",
                  render: (row) =>
                    row.active
                      ? (row.status ?? "في انتظار أول تشغيل")
                      : "الجدولة موقوفة",
                },
                {
                  key: "freshness",
                  header: "التنبيه",
                  render: (row) => {
                    const limit = data.health.thresholds.cron_stale_seconds;
                    const late =
                      row.last_started_at &&
                      limit &&
                      data.observedAt - Date.parse(row.last_started_at) >=
                        limit * 1000;
                    return row.status === "failed" || late
                      ? "راجعي سجل الجدولة"
                      : "—";
                  },
                },
              ]}
            />
            {owner && (
              <DataTable
                caption="المهام المتوقفة بعد فشل متكرر"
                rows={data.dead}
                rowKey={(row) => row.id}
                columns={[
                  {
                    key: "event",
                    header: "الحدث",
                    render: (row) => <span dir="ltr">{row.event_type}</span>,
                  },
                  {
                    key: "time",
                    header: "وقت التسجيل",
                    render: (row) => showTime(row.occurred_at),
                  },
                  {
                    key: "attempts",
                    header: "المحاولات",
                    render: (row) => row.attempts,
                  },
                  {
                    key: "retry",
                    header: "إجراء",
                    render: (row) => (
                      <button
                        className="btn btn-ghost btn-sm"
                        onClick={() => open(row)}
                      >
                        إعادة المحاولة
                      </button>
                    ),
                  },
                ]}
              />
            )}
            <h2>تقرير السلامة والأداء</h2>
            <div className="field">
              <label htmlFor="safety-grain">الفترة</label>
              <select
                id="safety-grain"
                value={monthly ? "month" : "week"}
                onChange={(event) => setMonthly(event.target.value === "month")}
              >
                <option value="week">أسبوعية</option>
                <option value="month">شهرية</option>
              </select>
            </div>
            <SafetyMetrics
              key={monthly ? "month" : "week"}
              periods={monthly ? data.monthly : data.weekly}
            />
          </>
        )}
      </PageState>
      <Dialog
        open={selected !== null}
        title="إعادة تنفيذ المهمة"
        description="سجّلي السبب لإعادة هذه المهمة إلى طابور التنفيذ."
        onClose={() => {
          if (!busy) {
            if (pending) setRefresh((value) => value + 1);
            resetDialog();
          }
        }}
      >
        {selected && (
          <form className="auth-form" onSubmit={(event) => void submit(event)}>
            <p dir="ltr">{selected.event_type}</p>
            <div className="field">
              <label htmlFor="retry-reason">السبب</label>
              <textarea
                id="retry-reason"
                required
                maxLength={500}
                value={reason}
                disabled={busy || pending !== null}
                onChange={(event) => setReason(event.target.value)}
              />
            </div>
            {failure && <p role="alert">{failure}</p>}
            <button
              className="btn btn-primary"
              disabled={busy || !reason.trim()}
            >
              {busy
                ? "جارٍ الإرسال…"
                : pending
                  ? "إعادة إرسال الطلب"
                  : "تأكيد إعادة التنفيذ"}
            </button>
          </form>
        )}
      </Dialog>
    </section>
  );
}
