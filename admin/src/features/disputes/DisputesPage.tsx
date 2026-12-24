import { useCallback, useEffect, useMemo, useState, type FormEvent } from "react";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { makeAdminCommand, useAdminCommand } from "../../lib/opsCommand";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadDisputeDetail,
  loadDisputesQueue,
  type AdminDisputeDetail,
  type AdminDisputeRow,
  type DisputeKind,
} from "./disputesApi";

const PARTY_LABELS: Record<string, string> = {
  CLIENT: "العميلة",
  MODEL: "الموديل",
  BRAND: "البراند",
};

const BOOKING_RESOLUTIONS = [
  { value: "UPHELD_CLIENT", label: "لصالح العميلة" },
  { value: "UPHELD_BRAND", label: "لصالح البراند" },
  { value: "MUTUAL", label: "حل متفق عليه" },
  { value: "WITHDRAWN", label: "سحب النزاع" },
  { value: "INSUFFICIENT_EVIDENCE", label: "أدلة غير كافية" },
  { value: "REFUND_DUE", label: "استحقاق استرداد عربون" },
];

const COLLAB_RESOLUTIONS = [
  { value: "UPHELD_BRAND", label: "لصالح البراند" },
  { value: "UPHELD_MODEL", label: "لصالح الموديل" },
  { value: "MUTUAL", label: "حل متفق عليه" },
  { value: "WITHDRAWN", label: "سحب النزاع" },
  { value: "INSUFFICIENT_EVIDENCE", label: "أدلة غير كافية" },
];

function formatAge(seconds: number): string {
  const days = Math.floor(seconds / 86400);
  const hours = Math.floor((seconds % 86400) / 3600);
  if (days > 0) return `${days} يوم و${hours} ساعة`;
  return `${hours} ساعة`;
}

export function DisputesPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "MODERATION_DECIDE");

  const [rows, setRows] = useState<AdminDisputeRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [kindFilter, setKindFilter] = useState<"" | DisputeKind>("");
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  const [detail, setDetail] = useState<AdminDisputeDetail | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [detailError, setDetailError] = useState(false);

  const [resolutionCode, setResolutionCode] = useState("");
  const [reasonText, setReasonText] = useState("");
  const [agreementOutcome, setAgreementOutcome] = useState<"KEEP" | "CANCEL" | "">("");
  const [requestRefund, setRequestRefund] = useState(false);

  const cmd = useAdminCommand();

  const reload = useCallback(() => {
    setLoadError(false);
    setRows(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    loadDisputesQueue()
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

  const filtered = useMemo(() => {
    if (!rows) return [];
    if (!kindFilter) return rows;
    return rows.filter((r) => r.kind === kindFilter);
  }, [rows, kindFilter]);

  async function openDispute(row: AdminDisputeRow) {
    setNotice("");
    setDetailError(false);
    setDetailLoading(true);
    setDetail(null);
    setResolutionCode("");
    setReasonText("");
    setAgreementOutcome("");
    setRequestRefund(false);
    cmd.reset();
    try {
      const loaded = await loadDisputeDetail(row.kind, row.id);
      setDetail(loaded);
    } catch {
      setDetailError(true);
    } finally {
      setDetailLoading(false);
    }
  }

  function closeDispute() {
    if (cmd.busy) return;
    setDetail(null);
    setDetailError(false);
    setResolutionCode("");
    setReasonText("");
    setAgreementOutcome("");
    setRequestRefund(false);
    cmd.reset();
  }

  async function submitAction(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!detail) return;
    const isStart = detail.status === "OPEN";
    let request = cmd.pending;

    if (!request) {
      if (detail.kind === "BOOKING") {
        if (isStart) {
          if (!reasonText.trim()) return;
          request = makeAdminCommand({
            command: "admin.resolveBookingDispute",
            aggregate_id: detail.aggregate_id,
            expected_version: detail.version,
            payload: {
              dispute_id: detail.id,
              action: "START_REVIEW",
              reason_text: reasonText.trim(),
            },
          });
        } else {
          if (!resolutionCode || !reasonText.trim()) return;
          request = makeAdminCommand({
            command: "admin.resolveBookingDispute",
            aggregate_id: detail.aggregate_id,
            expected_version: detail.version,
            payload: {
              dispute_id: detail.id,
              action: "RESOLVE",
              resolution_code: resolutionCode,
              reason_text: reasonText.trim(),
            },
          });
        }
      } else {
        if (isStart) {
          // Exact 2-property payload required by admin.resolveDispute contract.
          request = makeAdminCommand({
            command: "admin.resolveDispute",
            aggregate_id: detail.aggregate_id,
            expected_version: detail.version,
            payload: {
              dispute_id: detail.id,
              action: "START_REVIEW",
            },
          });
        } else {
          if (!resolutionCode || !reasonText.trim()) return;
          request = makeAdminCommand({
            command: "admin.resolveDispute",
            aggregate_id: detail.aggregate_id,
            expected_version: detail.version,
            payload: {
              dispute_id: detail.id,
              action: "RESOLVE",
              resolution_code: resolutionCode,
              reason_text: reasonText.trim(),
              ...(agreementOutcome
                ? { agreement_outcome: agreementOutcome }
                : {}),
              ...(requestRefund ? { request_refund: true } : {}),
            },
          });
        }
      }
    }

    const result = await cmd.execute(request);
    if (!result) return;
    setNotice(
      isStart
        ? "تم بدء مراجعة النزاع بنجاح."
        : "تم تسجيل قرار تسوية النزاع وتوثيقه في سجل التدقيق.",
    );
    closeDispute();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  const needsReason =
    detail?.status === "UNDER_REVIEW" || detail?.kind === "BOOKING";
  const canSubmit =
    !cmd.busy &&
    (cmd.pending !== null ||
      (detail !== null &&
        (!needsReason || reasonText.trim().length > 0) &&
        (detail.status !== "UNDER_REVIEW" || resolutionCode.length > 0)));

  return (
    <section className="operations-page" dir="rtl">
      <h1>النزاعات</h1>
      <p className="intro">
        إدارة نزاعات الحجوزات والتعاون المهني مع تتبع عمر النزاع وتصعيد الحالات
        المتجاوزة للحد.
      </p>

      <div className="alert alert-info" role="note">
        لا تملك الإدارة تأكيد استلام الدفع نيابةً عن أي طرف (
        <code dir="ltr">RECEIVED_CONFIRMED</code>)؛ يقتصر دور القرار على
        التسوية والتوصية بالاسترداد فقط.
      </div>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <div className="operations-filters">
        <div className="field">
          <label htmlFor="disputes-kind">نوع النزاع</label>
          <select
            id="disputes-kind"
            value={kindFilter}
            onChange={(e) => setKindFilter(e.target.value as "" | DisputeKind)}
          >
            <option value="">الكل</option>
            <option value="BOOKING">الحجوزات (BOOKING)</option>
            <option value="COLLABORATION">التعاون (COLLABORATION)</option>
          </select>
        </div>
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
          caption="طابور النزاعات المفتوحة"
          rows={filtered}
          rowKey={(row) => `${row.kind}-${row.id}`}
          emptyMessage="لا توجد نزاعات مفتوحة حاليًا."
          columns={[
            {
              key: "kind",
              header: "النوع",
              render: (row) => (
                <StatusPill
                  label={row.kind === "BOOKING" ? "حجز" : "تعاون"}
                  enumCode={row.kind}
                />
              ),
            },
            {
              key: "status",
              header: "الحالة",
              render: (row) => (
                <StatusPill
                  label={row.status}
                  enumCode={row.aggregate_status}
                  tone={row.escalation_due ? "danger" : "warning"}
                />
              ),
            },
            {
              key: "party",
              header: "مُقدّم النزاع (محجوب)",
              render: (row) =>
                PARTY_LABELS[row.opened_by_party] ?? row.opened_by_party,
            },
            {
              key: "age",
              header: "العمر / التصعيد",
              sortValue: (row) => row.age_seconds,
              render: (row) => (
                <div>
                  <div>{formatAge(row.age_seconds)}</div>
                  {row.escalation_due && (
                    <StatusPill
                      label="مستحق للتصعيد"
                      enumCode="ESCALATION_DUE"
                      tone="danger"
                    />
                  )}
                </div>
              ),
            },
            {
              key: "actions",
              header: "الإجراء",
              render: (row) => (
                <button
                  type="button"
                  className="btn btn-primary btn-sm"
                  onClick={() => void openDispute(row)}
                >
                  عرض النزاع
                </button>
              ),
            },
          ]}
        />
      </PageState>

      <Dialog
        open={detailLoading || detailError || detail !== null}
        title={
          detail
            ? `نزاع ${detail.kind === "BOOKING" ? "حجز" : "تعاون"}`
            : "تفاصيل النزاع"
        }
        description="الأطراف معروضة بصفاتها فقط حفاظًا على الخصوصية."
        onClose={closeDispute}
      >
        {detailLoading && <PageState status="loading" />}
        {detailError && (
          <div className="alert alert-danger" role="alert">
            تعذّر تحميل تفاصيل النزاع.
          </div>
        )}
        {detail && (
          <div className="section-block" style={{ marginBlock: 0 }}>
            <dl className="detail-dl">
              <div>
                <dt>الأطراف</dt>
                <dd>
                  {detail.parties.map((p) => PARTY_LABELS[p] ?? p).join(" ↔ ")}
                </dd>
              </div>
              <div>
                <dt>حالة الدفع</dt>
                <dd>{detail.payment_status ?? "—"}</dd>
              </div>
              <div>
                <dt>حالة التسليم</dt>
                <dd>{detail.fulfillment_status ?? "—"}</dd>
              </div>
              <div>
                <dt>سبب الفتح</dt>
                <dd>{detail.reason_code ?? "—"}</dd>
              </div>
            </dl>

            {detail.deliverables.length > 0 && (
              <div>
                <strong>المخرجات والتسليمات:</strong>
                <DataTable
                  caption="التسليمات"
                  rows={detail.deliverables}
                  rowKey={(d) => d.id}
                  columns={[
                    {
                      key: "type",
                      header: "النوع",
                      render: (d) => `${d.deliverable_type} ×${d.quantity}`,
                    },
                    {
                      key: "status",
                      header: "الحالة",
                      render: (d) => (
                        <StatusPill
                          label={d.deliverable_status}
                          enumCode={d.deliverable_status}
                        />
                      ),
                    },
                  ]}
                />
              </div>
            )}

            <div>
              <strong>سجل الدفعات والأحداث ({detail.payments.length}):</strong>
              <ul className="stat-list">
                {detail.payments.slice(0, 8).map((ev, idx) => (
                  <li key={String(ev.id ?? idx)}>
                    <code dir="ltr">{String(ev.event_type ?? "EVENT")}</code>
                    <span>{String(ev.created_at ?? "").slice(0, 10)}</span>
                  </li>
                ))}
              </ul>
            </div>

            <div>
              <strong>الخط الزمني ({detail.timeline.length}):</strong>
              <ul className="stat-list">
                {detail.timeline.slice(0, 8).map((ev, idx) => (
                  <li key={String(ev.id ?? idx)}>
                    <code dir="ltr">{String(ev.event_type ?? "EVENT")}</code>
                    <span>{String(ev.created_at ?? "").slice(0, 10)}</span>
                  </li>
                ))}
              </ul>
            </div>

            <form className="auth-form" onSubmit={(e) => void submitAction(e)}>
              {cmd.error && (
                <div className="alert alert-danger" role="alert">
                  {cmd.error}
                </div>
              )}
              <fieldset disabled={cmd.busy || cmd.pending !== null}>
                {detail.status === "UNDER_REVIEW" && (
                  <>
                    <div className="field">
                      <label htmlFor="dispute-resolution">قرار التسوية</label>
                      <select
                        id="dispute-resolution"
                        value={resolutionCode}
                        onChange={(e) => setResolutionCode(e.target.value)}
                      >
                        <option value="">اختاري القرار...</option>
                        {(detail.kind === "BOOKING"
                          ? BOOKING_RESOLUTIONS
                          : COLLAB_RESOLUTIONS
                        ).map((opt) => (
                          <option key={opt.value} value={opt.value}>
                            {opt.label} ({opt.value})
                          </option>
                        ))}
                      </select>
                    </div>
                    {detail.kind === "COLLABORATION" && (
                      <>
                        <div className="field">
                          <label htmlFor="dispute-agreement-outcome">
                            أثر الاتفاقية (اختياري)
                          </label>
                          <select
                            id="dispute-agreement-outcome"
                            value={agreementOutcome}
                            onChange={(e) =>
                              setAgreementOutcome(
                                e.target.value as "KEEP" | "CANCEL" | "",
                              )
                            }
                          >
                            <option value="">بدون تغيير</option>
                            <option value="KEEP">إبقاء الاتفاقية (KEEP)</option>
                            <option value="CANCEL">
                              إلغاء الاتفاقية (CANCEL)
                            </option>
                          </select>
                        </div>
                        <label className="checkbox-item">
                          <input
                            type="checkbox"
                            checked={requestRefund}
                            onChange={(e) => setRequestRefund(e.target.checked)}
                          />
                          التوصية بطلب استرداد يدوي
                        </label>
                      </>
                    )}
                  </>
                )}

                {needsReason && (
                  <div className="field">
                    <label htmlFor="dispute-reason">
                      تبرير القرار (إلزامي لسجل التدقيق)
                    </label>
                    <textarea
                      id="dispute-reason"
                      rows={3}
                      value={reasonText}
                      onChange={(e) => setReasonText(e.target.value)}
                      placeholder="اكتبي تبريرًا واضحًا بدون بيانات حساسة غير لازمة..."
                    />
                  </div>
                )}
              </fieldset>
              <div className="auth-actions">
                <button
                  type="submit"
                  className="btn btn-primary"
                  disabled={!canSubmit}
                >
                  {cmd.pending
                    ? "إعادة إرسال الطلب"
                    : detail.status === "OPEN"
                      ? "بدء المراجعة"
                      : "اعتماد قرار التسوية"}
                </button>
                <button
                  type="button"
                  className="btn btn-ghost"
                  disabled={cmd.busy}
                  onClick={closeDispute}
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
