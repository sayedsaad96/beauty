import { useEffect, useState, type FormEvent } from "react";
import { DataTable, PageState } from "../../design/components";
import {
  AUDIT_PAGE_SIZE,
  loadAudit,
  type AuditEvent,
  type AuditFilters,
} from "./operationsApi";

const fields = [
  { key: "p_actor", label: "معرّف المنفّذ", type: "text" },
  { key: "p_action", label: "رمز الإجراء", type: "text" },
  { key: "p_target", label: "معرّف الهدف", type: "text" },
  { key: "p_request", label: "معرّف الطلب", type: "text" },
  { key: "p_from", label: "من وقت الجهاز", type: "datetime-local" },
  { key: "p_to", label: "إلى وقت الجهاز", type: "datetime-local" },
] as const;
const uuidPattern =
  "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}";

export function AuditPage() {
  const [filters, setFilters] = useState<AuditFilters>({});
  const [rows, setRows] = useState<AuditEvent[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [dateError, setDateError] = useState(false);

  useEffect(() => {
    let active = true;
    loadAudit(filters)
      .then((events) => {
        if (active) setRows(events);
      })
      .catch(() => {
        if (active) setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [filters]);

  function search(next: AuditFilters) {
    setLoadError(false);
    setRows(null);
    setFilters(next);
  }

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const query: AuditFilters = {};
    for (const { key, type } of fields) {
      const value = String(form.get(key) ?? "").trim();
      if (value)
        query[key] =
          type === "datetime-local" ? new Date(value).toISOString() : value;
    }
    if (query.p_from && query.p_to && query.p_from >= query.p_to) {
      setDateError(true);
      return;
    }
    setDateError(false);
    search(query);
  }

  const cursor = rows?.at(-1);

  return (
    <section dir="rtl" className="operations-page">
      <h1>سجل التدقيق</h1>
      <form className="operations-filters" onSubmit={submit}>
        {fields.map(({ key, label, type }) => (
          <div className="field" key={key}>
            <label htmlFor={key}>{label}</label>
            <input
              id={key}
              name={key}
              type={type}
              dir="ltr"
              maxLength={100}
              pattern={
                type === "text" && key !== "p_action" ? uuidPattern : undefined
              }
            />
          </div>
        ))}
        {dateError && <p role="alert">اختاري نهاية بعد بداية الفترة.</p>}
        <button className="btn btn-primary">بحث</button>
      </form>
      <PageState
        status={loadError ? "error" : rows ? "ready" : "loading"}
        onRetry={() => search({ ...filters })}
      >
        <DataTable
          caption="أحداث التدقيق"
          rows={rows ?? []}
          rowKey={(row) => row.id}
          columns={[
            {
              key: "time",
              header: "الوقت",
              render: (row) => (
                <time dateTime={row.created_at}>
                  {new Date(row.created_at).toLocaleString("ar-EG")}
                </time>
              ),
            },
            {
              key: "action",
              header: "الإجراء",
              render: (row) => <span dir="ltr">{row.action_code}</span>,
            },
            {
              key: "actor",
              header: "المنفّذ",
              render: (row) => (
                <span dir="ltr">{row.actor_user_id ?? row.actor_kind}</span>
              ),
            },
            {
              key: "target",
              header: "الهدف",
              render: (row) => (
                <span dir="ltr">
                  {row.target_type} · {row.target_id}
                </span>
              ),
            },
            {
              key: "request",
              header: "الطلب",
              render: (row) => <span dir="ltr">{row.request_id}</span>,
            },
            {
              key: "reason",
              header: "السبب",
              render: (row) => (row.has_reason ? "موثق" : "—"),
            },
            {
              key: "change",
              header: "التغيير",
              render: (row) => (
                <details>
                  <summary>قبل وبعد</summary>
                  <dl>
                    <dt>قبل</dt>
                    <dd>
                      <code dir="ltr">
                        {row.before ? JSON.stringify(row.before) : "—"}
                      </code>
                    </dd>
                    <dt>بعد</dt>
                    <dd>
                      <code dir="ltr">
                        {row.after ? JSON.stringify(row.after) : "—"}
                      </code>
                    </dd>
                  </dl>
                </details>
              ),
            },
          ]}
        />
        <div className="auth-actions">
          {filters.p_before_id && (
            <button
              className="btn btn-ghost"
              onClick={() =>
                search({
                  ...filters,
                  p_before_at: undefined,
                  p_before_id: undefined,
                })
              }
            >
              الصفحة الأولى
            </button>
          )}
          {cursor && rows?.length === AUDIT_PAGE_SIZE && (
            <button
              className="btn btn-ghost"
              onClick={() =>
                search({
                  ...filters,
                  p_before_at: cursor.created_at,
                  p_before_id: cursor.id,
                })
              }
            >
              الصفحة التالية
            </button>
          )}
        </div>
      </PageState>
    </section>
  );
}
