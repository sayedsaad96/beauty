import { useEffect, useState, type FormEvent } from "react";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  loadRecoveryQueue,
  makeCommand,
  type RecoveryCase,
  type RecoveryReason,
} from "./operationsApi";
import { useOperationsCommand } from "./useOperationsCommand";

const evidenceLabels: Record<string, string> = {
  BRAND_OWNERSHIP: "إثبات ملكية البراند",
  PREVIOUS_BRAND_CONTROL: "إثبات إدارة البراند سابقًا",
  ADDITIONAL_REFERENCE: "مرجع إضافي",
};
const statusLabels: Record<string, string> = {
  SUBMITTED: "طلب جديد",
  IN_REVIEW: "قيد المراجعة",
  PENDING_SECOND_REVIEW: "بانتظار مراجع تاني",
  APPROVED: "تم الاسترداد",
  REJECTED: "مرفوض",
};
const rejectReasons: { value: RecoveryReason; label: string }[] = [
  { value: "INSUFFICIENT_EVIDENCE", label: "الأدلة غير كافية" },
  { value: "IDENTITY_UNCONFIRMED", label: "الهوية غير مؤكدة" },
  { value: "OWNER_CHANGED", label: "المالك الحالي اتغيّر" },
];

export function RecoveryPage() {
  const { adminMe } = useAdminAuth();
  const allowed = adminMe?.permissions.includes("RECOVERY_REVIEW") ?? false;
  const [rows, setRows] = useState<RecoveryCase[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refresh, setRefresh] = useState(0);
  const [selected, setSelected] = useState<RecoveryCase | null>(null);
  const [decision, setDecision] = useState<"APPROVE" | "REJECT">("REJECT");
  const [reason, setReason] = useState<RecoveryReason>("INSUFFICIENT_EVIDENCE");
  const [saved, setSaved] = useState(false);
  const command = useOperationsCommand();

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    loadRecoveryQueue()
      .then((cases) => {
        if (active) {
          setRows(cases);
          setLoadError(false);
        }
      })
      .catch(() => {
        if (active) setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [allowed, refresh]);

  function open(row: RecoveryCase) {
    setSelected(row);
    setDecision("REJECT");
    setReason("INSUFFICIENT_EVIDENCE");
    setSaved(false);
    command.reset();
  }

  function close() {
    if (command.busy) return;
    if (command.pending) setRefresh((value) => value + 1);
    setSelected(null);
    command.reset();
  }

  async function review(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selected?.review_step || !selected.can_review) return;
    const request =
      command.pending ??
      makeCommand({
        command: "admin.reviewRecovery",
        aggregate_id: selected.id,
        expected_version: selected.version,
        payload: {
          step: selected.review_step,
          decision,
          reason_code: decision === "APPROVE" ? "EVIDENCE_VERIFIED" : reason,
        },
      });
    const response = await command.execute(request);
    if (!response) return;
    setSaved(true);
    setSelected(null);
    setRefresh((value) => value + 1);
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section dir="rtl">
      <h1>استرداد الملكية</h1>
      <p>نقل الملكية يتطلب موافقة مراجعين مختلفين على نفس الطلب.</p>
      {saved && <p role="status">اتسجل قرار المراجعة.</p>}
      <PageState
        status={loadError ? "error" : rows ? "ready" : "loading"}
        onRetry={() => setRefresh((value) => value + 1)}
      >
        <button
          className="btn btn-ghost"
          onClick={() => setRefresh((value) => value + 1)}
        >
          تحديث
        </button>
        <DataTable
          caption="طلبات استرداد الملكية"
          rows={rows ?? []}
          rowKey={(row) => row.id}
          columns={[
            {
              key: "case",
              header: "معرّف الحالة",
              render: (row) => <code dir="ltr">{row.case_id}</code>,
            },
            {
              key: "brand",
              header: "معرّف البراند",
              render: (row) => <code dir="ltr">{row.brand_id}</code>,
            },
            {
              key: "state",
              header: "الحالة",
              render: (row) => (
                <StatusPill
                  label={statusLabels[row.status] ?? row.status}
                  enumCode={row.status}
                />
              ),
            },
            {
              key: "proof",
              header: "فئات الأدلة",
              render: (row) =>
                row.evidence_types
                  .map((kind) => evidenceLabels[kind] ?? kind)
                  .join("، "),
            },
            {
              key: "recommendation",
              header: "توصية المراجع الأول",
              render: (row) =>
                row.first_recommendation === "APPROVE"
                  ? "موافقة"
                  : row.first_recommendation === "REJECT"
                    ? "رفض"
                    : "—",
            },
            {
              key: "review",
              header: "الإجراء",
              render: (row) =>
                row.can_review ? (
                  <button
                    className="btn btn-ghost btn-sm"
                    onClick={() => open(row)}
                  >
                    {row.review_step === "FIRST"
                      ? "مراجعة أولى"
                      : "مراجعة تانية"}
                  </button>
                ) : row.review_step ? (
                  "يتطلب مراجع مستقل"
                ) : (
                  "—"
                ),
            },
          ]}
        />
      </PageState>
      <Dialog
        open={selected !== null}
        title="قرار استرداد الملكية"
        description="اختاري القرار بعد مراجعة الأدلة وفق إجراءات الدعم."
        onClose={close}
      >
        {selected && (
          <form className="auth-form" onSubmit={(event) => void review(event)}>
            <fieldset disabled={command.busy || command.pending !== null}>
              <div className="field">
                <label htmlFor="recovery-decision">القرار</label>
                <select
                  id="recovery-decision"
                  value={decision}
                  onChange={(event) =>
                    setDecision(event.target.value as "APPROVE" | "REJECT")
                  }
                >
                  <option value="REJECT">رفض</option>
                  {(selected.review_step === "FIRST" ||
                    selected.first_recommendation === "APPROVE") && (
                    <option value="APPROVE">موافقة</option>
                  )}
                </select>
              </div>
              {decision === "REJECT" && (
                <div className="field">
                  <label htmlFor="recovery-reason">سبب الرفض</label>
                  <select
                    id="recovery-reason"
                    value={reason}
                    onChange={(event) =>
                      setReason(event.target.value as RecoveryReason)
                    }
                  >
                    {rejectReasons.map((option) => (
                      <option key={option.value} value={option.value}>
                        {option.label}
                      </option>
                    ))}
                  </select>
                </div>
              )}
            </fieldset>
            {command.error && <p role="alert">{command.error}</p>}
            <button className="btn btn-primary" disabled={command.busy}>
              {command.pending ? "إعادة إرسال القرار" : "تأكيد القرار"}
            </button>
          </form>
        )}
      </Dialog>
    </section>
  );
}
