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
  loadCastingsForReview,
  type CastingReviewRow,
} from "./castingReviewApi";

const CASTING_REVIEW_REASONS = [
  { code: "SAFE_AND_COMPLETE", label: "الطلب واضح ومطابق لمعايير السلامة" },
  { code: "MISSING_VENUE_INFO", label: "بيانات المكان أو الجدول غير مكتملة" },
  { code: "UNSAFE_TERMS", label: "شروط غير آمنة أو غير واضحة" },
  { code: "POLICY_VIOLATION", label: "مخالفة سياسات التعاون" },
];

const STATE_TONE: Record<string, StatusTone> = {
  PENDING: "warning",
  APPROVED: "success",
  CHANGES_REQUESTED: "warning",
  REJECTED: "danger",
  NOT_REQUIRED: "neutral",
};

export function CastingReviewPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "CASTING_REVIEW");

  const [rows, setRows] = useState<CastingReviewRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [showAll, setShowAll] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  const [selected, setSelected] = useState<CastingReviewRow | null>(null);
  const [decision, setDecision] = useState<"APPROVE" | "REQUEST_CHANGES" | "REJECT" | "">("");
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
    loadCastingsForReview()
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

  const visibleRows = useMemo(() => {
    if (!rows) return [];
    if (showAll) return rows;
    return rows.filter((row) => row.casting_review_state === "PENDING");
  }, [rows, showAll]);

  function openReview(row: CastingReviewRow) {
    setSelected(row);
    setDecision("");
    setReasonCode("");
    setReasonNote("");
    setNotice("");
    cmd.reset();
  }

  function closeReview() {
    if (cmd.busy) return;
    setSelected(null);
    setDecision("");
    setReasonCode("");
    setReasonNote("");
    cmd.reset();
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selected || !decision || !reasonCode || !reasonNote.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.reviewCasting",
        aggregate_id: selected.id,
        expected_version: selected.version,
        payload: {
          decision,
          reason_code: reasonCode,
          reason_text: reasonNote.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم تسجيل قرار مراجعة الـ Casting وتحديث ظهوره للموديلز.");
    closeReview();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section className="operations-page" dir="rtl">
      <h1>مراجعة أول Casting</h1>
      <p className="intro">
        مراجعة تفاصيل البراند، المكان، النطاق الزمني، عدد المقاعد والتعويض قبل
        ظهور الطلب للموديلز (بدون عرض أي بيانات خاصة بالموديلز).
      </p>

      <div className="alert alert-info" role="note">
        الموافقة على الـ Casting لا تعني أهلية الموديل؛ الأهلية والتحقق مستقلان.
      </div>
      <div className="alert alert-info" role="note">
        مراجعة أول Casting مقفلة مفعّلة ولا يمكن تعطيلها من الواجهة.
      </div>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <div className="operations-filters">
        <label className="checkbox-item">
          <input
            type="checkbox"
            checked={showAll}
            onChange={(e) => setShowAll(e.target.checked)}
          />
          عرض جميع الـ Castings بما فيها المُراجعة مسبقًا
        </label>
        <button
          type="button"
          className="btn btn-ghost btn-sm"
          onClick={reload}
        >
          تحديث
        </button>
      </div>

      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption="طابور مراجعة أول Casting"
          rows={visibleRows}
          rowKey={(row) => row.id}
          emptyMessage="لا توجد طلبات Casting بانتظار المراجعة."
          columns={[
            {
              key: "title",
              header: "العنوان والبراند",
              render: (row) => (
                <div>
                  <div>{row.title}</div>
                  <code dir="ltr" className="status-pill-code">
                    {row.brand_id}
                  </code>
                </div>
              ),
            },
            {
              key: "venue",
              header: "المكان ونوع العمل",
              render: (row) => (
                <div>
                  <div>{row.work_type}</div>
                  <span className="scope-indicator">
                    {row.venue_type} {row.venue_name ? `· ${row.venue_name}` : ""}
                  </span>
                </div>
              ),
            },
            {
              key: "schedule",
              header: "الموعد والمقاعد",
              sortValue: (row) => row.starts_at,
              render: (row) => (
                <div>
                  <time dateTime={row.starts_at}>
                    {new Date(row.starts_at).toLocaleString("ar-EG")}
                  </time>
                  <div className="scope-indicator">
                    {row.model_slots} مقعد · {row.compensation_type}
                  </div>
                </div>
              ),
            },
            {
              key: "state",
              header: "حالة المراجعة",
              render: (row) => (
                <StatusPill
                  label={row.casting_review_state}
                  enumCode={`rev ${row.revision}`}
                  tone={STATE_TONE[row.casting_review_state] ?? "neutral"}
                />
              ),
            },
            {
              key: "actions",
              header: "الإجراء",
              render: (row) => (
                <button
                  type="button"
                  className="btn btn-primary btn-sm"
                  onClick={() => openReview(row)}
                >
                  مراجعة
                </button>
              ),
            },
          ]}
        />
      </PageState>

      <Dialog
        open={selected !== null}
        title={selected ? `مراجعة: ${selected.title}` : "مراجعة Casting"}
        description="الموافقة على الـ Casting لا تعني أهلية الموديل؛ يُحفظ القرار مع السبب في سجل التدقيق."
        onClose={closeReview}
      >
        {selected && (
          <div className="section-block" style={{ marginBlock: 0 }}>
            <dl className="detail-dl">
              <div>
                <dt>البراند</dt>
                <dd>
                  <code dir="ltr">{selected.brand_id}</code>
                </dd>
              </div>
              <div>
                <dt>نوع المكان</dt>
                <dd>{selected.venue_type}</dd>
              </div>
              <div>
                <dt>اسم المكان</dt>
                <dd>{selected.venue_name ?? "—"}</dd>
              </div>
              <div>
                <dt>التعويض</dt>
                <dd>
                  {selected.compensation_type}
                  {selected.compensation_summary
                    ? ` — ${selected.compensation_summary}`
                    : ""}
                </dd>
              </div>
              <div>
                <dt>المقاعد</dt>
                <dd>{selected.model_slots}</dd>
              </div>
              <div>
                <dt>الوصف</dt>
                <dd>{selected.description ?? "—"}</dd>
              </div>
            </dl>

            <form className="auth-form" onSubmit={(e) => void submit(e)}>
              {cmd.error && (
                <div className="alert alert-danger" role="alert">
                  {cmd.error}
                </div>
              )}
              <fieldset disabled={cmd.busy || cmd.pending !== null}>
                <div className="field">
                  <label htmlFor="casting-decision">القرار</label>
                  <select
                    id="casting-decision"
                    value={decision}
                    onChange={(e) =>
                      setDecision(
                        e.target.value as
                          | "APPROVE"
                          | "REQUEST_CHANGES"
                          | "REJECT"
                          | "",
                      )
                    }
                  >
                    <option value="">اختاري القرار...</option>
                    <option value="APPROVE">اعتماد ونشر (APPROVE)</option>
                    <option value="REQUEST_CHANGES">
                      طلب تعديلات (REQUEST_CHANGES)
                    </option>
                    <option value="REJECT">رفض (REJECT)</option>
                  </select>
                </div>
                <ReasonPicker
                  options={CASTING_REVIEW_REASONS}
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
                      (!decision || !reasonCode || !reasonNote.trim()))
                  }
                >
                  {cmd.pending ? "إعادة إرسال القرار" : "تأكيد القرار"}
                </button>
                <button
                  type="button"
                  className="btn btn-ghost"
                  disabled={cmd.busy}
                  onClick={closeReview}
                >
                  إلغاء
                </button>
              </div>
            </form>
          </div>
        )}
      </Dialog>
    </section>
  );
}
