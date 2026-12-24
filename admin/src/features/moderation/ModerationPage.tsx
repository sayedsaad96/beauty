import { useCallback, useEffect, useMemo, useState, type FormEvent } from "react";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  Dialog,
  PageState,
  ReasonPicker,
  StatusPill,
  type StatusTone,
} from "../../design/components";
import { makeAdminCommand, useAdminCommand } from "../../lib/opsCommand";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadModerationCaseDetail,
  loadModerationQueue,
  type ModerationCaseDetail,
  type ModerationQueueRow,
} from "./moderationApi";

const SEVERITY_TONES: Record<string, StatusTone> = {
  CRITICAL: "danger",
  HIGH: "danger",
  MEDIUM: "warning",
  NORMAL: "neutral",
  LOW: "neutral",
};

const MODERATION_REASONS = [
  { code: "SAFETY_POLICY", label: "مخالفة معايير السلامة" },
  { code: "HARASSMENT", label: "تحرش أو إساءة" },
  { code: "FRAUD_CONTENT", label: "محتوى مضلل أو احتيالي" },
  { code: "NO_VIOLATION", label: "لا توجد مخالفة بعد المراجعة" },
  { code: "APPEAL_REVIEWED", label: "نتيجة مراجعة الاستئناف" },
];

const NON_ACCOUNT_SCOPES = [
  { value: "CONTENT_PUBLISH", label: "نشر المحتوى" },
  { value: "CASTING_PUBLISH", label: "نشر الـ Castings" },
  { value: "MODEL_DIRECTORY", label: "دليل الموديلز" },
  { value: "BOOKING_CREATE", label: "إنشاء الحجوزات" },
  { value: "COLLAB_CONFIRM", label: "تأكيد التعاون" },
];

const REPORT_DECISIONS = [
  { value: "NO_ACTION", label: "لا يوجد إجراء" },
  { value: "HIDE_CONTENT", label: "إخفاء المحتوى" },
  { value: "REQUEST_CHANGES", label: "طلب تعديلات" },
  { value: "ESCALATE", label: "تصعيد لمراجعة ثانية" },
];

const ACCOUNT_DECISIONS = [
  { value: "RESTRICT_SCOPE", label: "تقييد نطاق محدد" },
  { value: "SUSPEND_ACCOUNT", label: "إيقاف الحساب" },
];

const APPEAL_DECISIONS = [
  { value: "UPHOLD", label: "تأييد القرار الأصلي" },
  { value: "REVERSE", label: "إلغاء القرار الأصلي" },
  { value: "ESCALATE", label: "تصعيد لمراجعة ثانية" },
];

const CONTENT_TARGETS = new Set([
  "PORTFOLIO_ITEM",
  "CASTING",
  "SERVICE_REVIEW",
  "COLLAB_REVIEW",
]);

export function ModerationPage({ mode }: { mode: "reports" | "appeals" }) {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "MODERATION_DECIDE");
  const canRestrict = hasAdminPermission(adminMe, "ACCOUNT_RESTRICT");

  const [rows, setRows] = useState<ModerationQueueRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [severityFilter, setSeverityFilter] = useState("");
  const [categoryFilter, setCategoryFilter] = useState("");
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  const [detail, setDetail] = useState<ModerationCaseDetail | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [detailError, setDetailError] = useState(false);

  const [decision, setDecision] = useState("");
  const [scope, setScope] = useState("CONTENT_PUBLISH");
  const [reasonCode, setReasonCode] = useState("");
  const [reasonNote, setReasonNote] = useState("");

  const cmd = useAdminCommand();

  const reload = useCallback(() => {
    setLoadError(false);
    setRows(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    loadModerationQueue()
      .then((data) => {
        if (!active) return;
        setRows(data);
        setLoadError(false);
      })
      .catch(() => {
        if (!active) return;
        setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [allowed, refreshTick]);

  const filteredRows = useMemo(() => {
    if (!rows) return [];
    return rows.filter((row) => {
      if (mode === "appeals" && row.category !== "APPEAL") return false;
      if (mode === "reports" && row.category === "APPEAL") return false;
      if (severityFilter && row.severity !== severityFilter) return false;
      if (categoryFilter && row.category !== categoryFilter) return false;
      return true;
    });
  }, [rows, mode, severityFilter, categoryFilter]);

  const categories = useMemo(() => {
    if (!rows) return [];
    return Array.from(
      new Set(
        rows
          .filter((r) =>
            mode === "appeals" ? r.category === "APPEAL" : r.category !== "APPEAL",
          )
          .map((r) => r.category),
      ),
    );
  }, [rows, mode]);

  async function openCase(caseId: string) {
    setNotice("");
    setDetailError(false);
    setDetailLoading(true);
    setDetail(null);
    setDecision("");
    setReasonCode("");
    setReasonNote("");
    cmd.reset();
    try {
      const loaded = await loadModerationCaseDetail(caseId);
      setDetail(loaded);
    } catch {
      setDetailError(true);
    } finally {
      setDetailLoading(false);
    }
  }

  function closeCase() {
    if (cmd.busy) return;
    setDetail(null);
    setDetailError(false);
    setDecision("");
    setReasonCode("");
    setReasonNote("");
    cmd.reset();
  }

  async function assignRow(row: ModerationQueueRow) {
    setNotice("");
    const request = makeAdminCommand({
      command: "admin.assignCase",
      aggregate_id: row.id,
      expected_version: row.entry_type === "REPORT" ? null : row.version,
      payload: { target_type: row.entry_type },
    });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice(
      row.entry_type === "REPORT"
        ? "تم فتح حالة إشراف واستلام البلاغ."
        : "تم تعيين الحالة لكِ.",
    );
    reload();
    if (result.entity_id) {
      await openCase(result.entity_id);
    }
  }

  async function submitDecision(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!detail || !decision || !reasonCode || !reasonNote.trim()) return;
    const needsScope = decision === "RESTRICT_SCOPE" || decision === "MODIFY";
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.decideCase",
        aggregate_id: detail.id,
        expected_version: detail.version,
        payload: {
          decision,
          reason_code: reasonCode,
          reason_text: reasonNote.trim(),
          ...(needsScope ? { scope } : {}),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم تسجيل القرار وإخطار صاحبة الحساب بالسبب ومسار الاستئناف.");
    closeCase();
    reload();
  }

  async function toggleContent(action: "HIDE" | "RESTORE") {
    if (!detail || !reasonCode || !reasonNote.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.moderateContent",
        aggregate_id: detail.id,
        expected_version: detail.version,
        payload: {
          action,
          reason_code: reasonCode,
          reason_text: reasonNote.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice(
      action === "HIDE"
        ? "تم إخفاء المحتوى مؤقتًا دون تعديل نص المستخدمة."
        : "تم رفع حجز الإشراف عن المحتوى.",
    );
    closeCase();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  const decisionOptions =
    mode === "appeals"
      ? [
          ...APPEAL_DECISIONS,
          ...(canRestrict
            ? [{ value: "MODIFY", label: "تعديل نطاق التقييد" }]
            : []),
        ]
      : [...REPORT_DECISIONS, ...(canRestrict ? ACCOUNT_DECISIONS : [])];

  return (
    <section className="operations-page" dir="rtl">
      <h1>{mode === "appeals" ? "الاستئنافات" : "البلاغات"}</h1>
      <p className="intro">
        {mode === "appeals"
          ? "مراجعة استئنافات المستخدمات بواسطة مراجع مستقل عن صاحب القرار الأصلي."
          : "طوابير الإشراف والبلاغات. القرارات لا تعدّل محتوى المستخدمات أبدًا (إخفاء أو استعادة بسبب فقط)."}
      </p>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}
      {cmd.error && !detail && (
        <div className="alert alert-danger" role="alert">
          {cmd.error}
        </div>
      )}

      <div className="operations-filters">
        <div className="field">
          <label htmlFor="mod-severity">الخطورة</label>
          <select
            id="mod-severity"
            value={severityFilter}
            onChange={(e) => setSeverityFilter(e.target.value)}
          >
            <option value="">الكل</option>
            <option value="CRITICAL">حرج</option>
            <option value="HIGH">عالٍ</option>
            <option value="MEDIUM">متوسط</option>
            <option value="NORMAL">عادي</option>
            <option value="LOW">منخفض</option>
          </select>
        </div>
        {mode === "reports" && (
          <div className="field">
            <label htmlFor="mod-category">التصنيف</label>
            <select
              id="mod-category"
              value={categoryFilter}
              onChange={(e) => setCategoryFilter(e.target.value)}
            >
              <option value="">الكل</option>
              {categories.map((cat) => (
                <option key={cat} value={cat}>
                  {cat}
                </option>
              ))}
            </select>
          </div>
        )}
        <button
          type="button"
          className="btn btn-ghost btn-sm"
          onClick={reload}
        >
          تحديث القائمة
        </button>
      </div>

      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption={mode === "appeals" ? "طابور الاستئنافات" : "طابور البلاغات"}
          rows={filteredRows}
          rowKey={(row) => `${row.entry_type}-${row.id}`}
          emptyMessage={
            mode === "appeals"
              ? "لا توجد استئنافات مفتوحة حاليًا."
              : "لا توجد بلاغات أو حالات مفتوحة حاليًا."
          }
          columns={[
            {
              key: "type",
              header: "النوع والتصنيف",
              render: (row) => (
                <StatusPill label={row.category} enumCode={row.entry_type} />
              ),
            },
            {
              key: "severity",
              header: "الخطورة",
              sortValue: (row) => row.severity,
              render: (row) => (
                <StatusPill
                  label={row.severity}
                  enumCode={row.severity}
                  tone={SEVERITY_TONES[row.severity] ?? "neutral"}
                />
              ),
            },
            {
              key: "status",
              header: "الحالة",
              render: (row) => (
                <StatusPill label={row.status} enumCode={row.status} />
              ),
            },
            {
              key: "target",
              header: "الهدف",
              render: (row) => (
                <div>
                  <div>{row.target_type}</div>
                  <code dir="ltr" className="status-pill-code">
                    {row.target_id}
                  </code>
                </div>
              ),
            },
            {
              key: "sla",
              header: "موعد الاستجابة (SLA)",
              render: (row) =>
                row.sla_due_at ? (
                  <time dateTime={row.sla_due_at}>
                    {new Date(row.sla_due_at).toLocaleString("ar-EG")}
                  </time>
                ) : (
                  "—"
                ),
            },
            {
              key: "actions",
              header: "الإجراءات",
              render: (row) => (
                <div className="auth-actions">
                  {row.entry_type === "REPORT" ? (
                    <button
                      type="button"
                      className="btn btn-primary btn-sm"
                      disabled={cmd.busy}
                      onClick={() => void assignRow(row)}
                    >
                      استلام وفتح حالة
                    </button>
                  ) : (
                    <>
                      <button
                        type="button"
                        className="btn btn-primary btn-sm"
                        onClick={() => void openCase(row.id)}
                      >
                        عرض التفاصيل
                      </button>
                      <button
                        type="button"
                        className="btn btn-ghost btn-sm"
                        disabled={cmd.busy}
                        onClick={() => void assignRow(row)}
                      >
                        تعيين لي
                      </button>
                    </>
                  )}
                </div>
              ),
            },
          ]}
        />
      </PageState>

      <Dialog
        open={detailLoading || detailError || detail !== null}
        title={detail ? `حالة ${detail.case_code}` : "تفاصيل الحالة"}
        description="المُبلِّغ محجوب للخصوصية. البيانات المعروضة مقتصرة على الحقول العامة فقط."
        onClose={closeCase}
      >
        {detailLoading && <PageState status="loading" />}
        {detailError && (
          <div className="alert alert-danger" role="alert">
            تعذّر تحميل تفاصيل الحالة.
          </div>
        )}
        {detail && (
          <div className="section-block" style={{ marginBlock: 0 }}>
            <dl className="detail-dl">
              <div>
                <dt>الحالة</dt>
                <dd>{detail.status}</dd>
              </div>
              <div>
                <dt>التصنيف</dt>
                <dd>{detail.category}</dd>
              </div>
              <div>
                <dt>الهدف</dt>
                <dd>
                  {detail.target_type} ({detail.target_id})
                </dd>
              </div>
              <div>
                <dt>المُبلِّغ</dt>
                <dd>مُبلِّغ محجوب ({detail.reports.length} بلاغ)</dd>
              </div>
            </dl>

            {detail.target_snapshot && (
              <div>
                <strong>لقطة الحقول العامة (قراءة فقط):</strong>
                <pre className="code-block" dir="ltr">
                  {JSON.stringify(detail.target_snapshot, null, 2)}
                </pre>
              </div>
            )}

            {detail.original_decision && (
              <div className="alert alert-info">
                <strong>القرار الأصلي:</strong>{" "}
                {detail.original_decision.decision_code ?? "—"} —{" "}
                {detail.original_decision.reason ?? ""}
                {detail.appeal_statement && (
                  <p>
                    <strong>بيان الاستئناف:</strong> {detail.appeal_statement}
                  </p>
                )}
              </div>
            )}

            {detail.evidence.length > 0 && (
              <div>
                <strong>الأدلة:</strong>
                <ul className="stat-list">
                  {detail.evidence.map((item) => (
                    <li key={`${item.kind}-${item.id}`}>
                      <span>{item.kind}</span>
                      <span>{item.statement ?? item.id}</span>
                    </li>
                  ))}
                </ul>
              </div>
            )}

            {detail.timeline.length > 0 && (
              <div>
                <strong>الخط الزمني (التدقيق):</strong>
                <ul className="stat-list">
                  {detail.timeline.map((event) => (
                    <li key={event.id}>
                      <code dir="ltr">{event.action_code}</code>
                      <span>{event.reason_code ?? "—"}</span>
                    </li>
                  ))}
                </ul>
              </div>
            )}

            <form className="auth-form" onSubmit={(e) => void submitDecision(e)}>
              {cmd.error && (
                <div className="alert alert-danger" role="alert">
                  {cmd.error}
                </div>
              )}
              <fieldset disabled={cmd.busy || cmd.pending !== null}>
                <div className="field">
                  <label htmlFor="mod-decision">القرار</label>
                  <select
                    id="mod-decision"
                    value={decision}
                    onChange={(e) => setDecision(e.target.value)}
                  >
                    <option value="">اختاري القرار...</option>
                    {decisionOptions.map((opt) => (
                      <option key={opt.value} value={opt.value}>
                        {opt.label} ({opt.value})
                      </option>
                    ))}
                  </select>
                </div>

                {(decision === "RESTRICT_SCOPE" || decision === "MODIFY") && (
                  <div className="field">
                    <label htmlFor="mod-scope">نطاق التقييد</label>
                    <select
                      id="mod-scope"
                      value={scope}
                      onChange={(e) => setScope(e.target.value)}
                    >
                      {NON_ACCOUNT_SCOPES.map((item) => (
                        <option key={item.value} value={item.value}>
                          {item.label}
                        </option>
                      ))}
                    </select>
                  </div>
                )}

                <ReasonPicker
                  options={MODERATION_REASONS}
                  reasonCode={reasonCode}
                  reasonNote={reasonNote}
                  onReasonCodeChange={setReasonCode}
                  onReasonNoteChange={setReasonNote}
                />
              </fieldset>

              <div className="auth-actions">
                <button
                  type="submit"
                  className="btn btn-primary"
                  disabled={
                    cmd.busy ||
                    (!cmd.pending &&
                      (!decision || !reasonCode || reasonNote.trim().length < 3))
                  }
                >
                  {cmd.pending ? "إعادة إرسال القرار" : "تأكيد القرار"}
                </button>
                {CONTENT_TARGETS.has(detail.target_type) && (
                  <button
                    type="button"
                    className="btn btn-danger btn-sm"
                    disabled={
                      cmd.busy ||
                      (!cmd.pending &&
                        (!reasonCode || reasonNote.trim().length < 3))
                    }
                    onClick={() =>
                      void toggleContent(detail.content_hidden ? "RESTORE" : "HIDE")
                    }
                  >
                    {detail.content_hidden ? "استعادة المحتوى" : "إخفاء المحتوى"}
                  </button>
                )}
                <button
                  type="button"
                  className="btn btn-ghost"
                  disabled={cmd.busy}
                  onClick={closeCase}
                >
                  إغلاق
                </button>
              </div>
            </form>
          </div>
        )}
      </Dialog>
    </section>
  );
}
