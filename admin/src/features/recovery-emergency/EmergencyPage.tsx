import { useEffect, useState, type FormEvent } from "react";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  loadEmergencyTargets,
  makeCommand,
  type EmergencyAction,
  type EmergencyTarget,
} from "./operationsApi";
import { RestrictedExportPanel } from "./RestrictedExportPanel";
import { useOperationsCommand } from "./useOperationsCommand";

const actions: Record<EmergencyAction, string> = {
  WITHDRAW_FOUNDER_BATCH: "سحب دفعة دعوات المؤسسين",
  REVOKE_FOUNDER_INVITE: "إلغاء رابط دعوة",
  REVOKE_PROMO_GRANT: "إلغاء منحة Pro",
  PAUSE_CMS_PLACEMENT: "إيقاف موضع المحتوى",
  RESUME_CMS_PLACEMENT: "استئناف موضع المحتوى",
  DISABLE_FLAG: "إيقاف تسجيل الموديلز",
};

export function EmergencyPage() {
  const { adminMe } = useAdminAuth();
  const allowed =
    adminMe?.role === "OWNER_SUPERADMIN" &&
    adminMe.permissions.includes("FLAGS_MANAGE");
  const [rows, setRows] = useState<EmergencyTarget[] | null>(null);
  const [refresh, setRefresh] = useState(0);
  const [loadError, setLoadError] = useState(false);
  const [target, setTarget] = useState<EmergencyTarget | null>(null);
  const [reason, setReason] = useState("");
  const [saved, setSaved] = useState(false);
  const command = useOperationsCommand();

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    loadEmergencyTargets()
      .then((targets) => {
        if (active) {
          setRows(targets);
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

  function open(row: EmergencyTarget) {
    setTarget(row);
    setReason("");
    setSaved(false);
    command.reset();
  }

  function close() {
    if (command.busy) return;
    if (command.pending) setRefresh((value) => value + 1);
    setTarget(null);
    command.reset();
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!target || !reason.trim()) return;
    const response = await command.execute(
      command.pending ??
        makeCommand({
          command: "admin.emergencyWithdraw",
          aggregate_id: target.id,
          expected_version: target.version,
          payload: { action: target.action, reason_text: reason.trim() },
        }),
    );
    if (!response) return;
    setSaved(true);
    setTarget(null);
    setRefresh((value) => value + 1);
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section dir="rtl">
      <h1>إجراءات الطوارئ</h1>
      <p>الاتفاقيات الموقعة تفضل سارية عند سحب حملة المؤسسين.</p>
      {saved && <p role="status">تم تنفيذ إجراء الطوارئ.</p>}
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
          caption="أهداف إجراءات الطوارئ"
          rows={rows ?? []}
          rowKey={(row) => `${row.action}:${row.id}`}
          columns={[
            {
              key: "label",
              header: "الهدف",
              render: (row) => (
                <code dir="ltr">
                  {row.label} · {row.id}
                </code>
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
              key: "action",
              header: "الإجراء",
              render: (row) => (
                <button
                  className="btn btn-ghost btn-sm"
                  onClick={() => open(row)}
                >
                  {actions[row.action]}
                </button>
              ),
            },
          ]}
        />
      </PageState>
      {adminMe.permissions.includes("AUDIT_READ") && <RestrictedExportPanel />}
      <Dialog
        open={target !== null}
        title="تأكيد إجراء الطوارئ"
        description="راجعي الهدف وسجّلي سبب الإجراء."
        onClose={close}
      >
        {target && (
          <form className="auth-form" onSubmit={(event) => void submit(event)}>
            <p>{actions[target.action]}</p>
            <code dir="ltr">{target.id}</code>
            <div className="field">
              <label htmlFor="emergency-reason">السبب</label>
              <textarea
                id="emergency-reason"
                required
                maxLength={500}
                value={reason}
                disabled={command.busy || command.pending !== null}
                onChange={(event) => setReason(event.target.value)}
              />
            </div>
            {command.error && <p role="alert">{command.error}</p>}
            <button
              className="btn btn-primary"
              disabled={command.busy || !reason.trim()}
            >
              {command.pending ? "إعادة إرسال الإجراء" : "تأكيد الإجراء"}
            </button>
          </form>
        )}
      </Dialog>
    </section>
  );
}
