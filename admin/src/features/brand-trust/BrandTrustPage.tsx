import { useCallback, useEffect, useState, type FormEvent } from "react";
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
  loadBrandTrustChecks,
  loadBrandTrustQueue,
  type BrandTrustCheck,
  type BrandTrustRow,
} from "./brandTrustApi";

const TRUST_REASONS = [
  { code: "CHECKS_VERIFIED", label: "استيفاء جميع فحوصات الثقة" },
  { code: "CHECKS_FAILED", label: "فشل أحد فحوصات الثقة" },
  { code: "SAFETY_CONCERN", label: "مخاوف سلامة تستدعي التقييد" },
  { code: "POLICY_BREACH", label: "مخالفة تستدعي سحب الثقة" },
];

const CHECK_TONES: Record<string, StatusTone> = {
  PASS: "success",
  FAIL: "danger",
  PENDING: "warning",
};

export function BrandTrustPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "MODERATION_DECIDE");

  const [rows, setRows] = useState<BrandTrustRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  const [selected, setSelected] = useState<BrandTrustRow | null>(null);
  const [checks, setChecks] = useState<BrandTrustCheck[] | null>(null);
  const [checksError, setChecksError] = useState(false);
  const [decision, setDecision] = useState<"APPROVE" | "RESTRICT" | "REVOKE" | "">("");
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
    loadBrandTrustQueue()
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

  async function openBrand(row: BrandTrustRow) {
    setSelected(row);
    setChecks(null);
    setChecksError(false);
    setDecision("");
    setReasonCode("");
    setReasonNote("");
    setNotice("");
    cmd.reset();
    try {
      const list = await loadBrandTrustChecks(row.brand_id);
      setChecks(list);
    } catch {
      setChecksError(true);
    }
  }

  function closeBrand() {
    if (cmd.busy) return;
    setSelected(null);
    setChecks(null);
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
        command: "admin.reviewBrandTrust",
        aggregate_id: selected.brand_id,
        expected_version: selected.version,
        payload: {
          decision,
          reason_code: reasonCode,
          reason_text: reasonNote.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم تحديث حالة ثقة البراند وتسجيل القرار في التدقيق.");
    closeBrand();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section className="operations-page" dir="rtl">
      <h1>ثقة البراندات</h1>
      <p className="intro">
        مراجعة نتائج الفحوصات التلقائية الثمانية قبل اعتماد أو تقييد أو سحب ثقة
        التعاون المهني للبراند.
      </p>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption="طابور ثقة البراندات"
          rows={rows ?? []}
          rowKey={(row) => row.brand_id}
          emptyMessage="لا توجد طلبات ثقة براندات."
          columns={[
            {
              key: "brand_id",
              header: "معرّف البراند",
              render: (row) => <code dir="ltr">{row.brand_id}</code>,
            },
            {
              key: "brand_status",
              header: "حالة البراند",
              render: (row) => (
                <StatusPill
                  label={row.brand_status}
                  enumCode={row.brand_status}
                />
              ),
            },
            {
              key: "trust_status",
              header: "حالة الثقة",
              render: (row) => (
                <StatusPill
                  label={row.trust_status}
                  enumCode={row.trust_status}
                  tone={
                    row.trust_status === "ACTIVE"
                      ? "success"
                      : row.trust_status === "RESTRICTED" ||
                          row.trust_status === "REVOKED"
                        ? "danger"
                        : "warning"
                  }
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
                  onClick={() => void openBrand(row)}
                >
                  عرض الفحوصات والقرار
                </button>
              ),
            },
          ]}
        />
      </PageState>

      <Dialog
        open={selected !== null}
        title="فحوصات ثقة البراند"
        description={`البراند: ${selected?.brand_id ?? ""}`}
        onClose={closeBrand}
      >
        {selected && (
          <div className="section-block" style={{ marginBlock: 0 }}>
            <PageState
              status={
                checksError ? "error" : checks === null ? "loading" : "ready"
              }
            >
              <DataTable
                caption="نتائج الفحوصات"
                rows={checks ?? []}
                rowKey={(c) => c.id}
                emptyMessage="لا توجد فحوصات مسجلة لهذا البراند."
                columns={[
                  {
                    key: "check_type",
                    header: "الفحص",
                    render: (c) => <code dir="ltr">{c.check_type}</code>,
                  },
                  {
                    key: "result",
                    header: "النتيجة",
                    render: (c) => (
                      <StatusPill
                        label={c.result}
                        enumCode={c.result}
                        tone={CHECK_TONES[c.result] ?? "neutral"}
                      />
                    ),
                  },
                ]}
              />
            </PageState>

            <form className="auth-form" onSubmit={(e) => void submit(e)}>
              {cmd.error && (
                <div className="alert alert-danger" role="alert">
                  {cmd.error}
                </div>
              )}
              <fieldset disabled={cmd.busy || cmd.pending !== null}>
                <div className="field">
                  <label htmlFor="trust-decision">القرار</label>
                  <select
                    id="trust-decision"
                    value={decision}
                    onChange={(e) =>
                      setDecision(
                        e.target.value as
                          | "APPROVE"
                          | "RESTRICT"
                          | "REVOKE"
                          | "",
                      )
                    }
                  >
                    <option value="">اختاري القرار...</option>
                    <option value="APPROVE">اعتماد الثقة (APPROVE)</option>
                    <option value="RESTRICT">تقييد (RESTRICT)</option>
                    <option value="REVOKE">سحب الثقة (REVOKE)</option>
                  </select>
                </div>
                <ReasonPicker
                  options={TRUST_REASONS}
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
                  onClick={closeBrand}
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
