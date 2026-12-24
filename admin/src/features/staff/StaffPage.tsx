import { useCallback, useEffect, useState, type FormEvent } from "react";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  loadStaff,
  makeCommand,
  sendStaffCommand,
  StaffCommandError,
  type StaffCommand,
  type StaffMember,
} from "./staffApi";

const reasons = [
  { code: "STAFF_ONBOARDING", label: "انضمام عضو للفريق" },
  { code: "MFA_DEVICE_LOST", label: "فقدان جهاز التحقق" },
  { code: "SECURITY", label: "سبب أمني" },
  { code: "OTHER", label: "سبب آخر" },
];

export function StaffPage() {
  const { adminMe, requireRecentMfa } = useAdminAuth();
  const allowed = adminMe?.permissions.includes("STAFF_MANAGE") ?? false;
  const [rows, setRows] = useState<StaffMember[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [target, setTarget] = useState<StaffMember | "invite" | null>(null);
  const [email, setEmail] = useState("");
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<"ambiguous" | "definitive" | null>(
    null,
  );
  const [pending, setPending] = useState<StaffCommand | null>(null);
  const [success, setSuccess] = useState("");

  const refresh = useCallback(async () => {
    try {
      const data = await loadStaff();
      setRows(data);
      setLoadError(false);
    } catch {
      setLoadError(true);
    }
  }, []);
  useEffect(() => {
    if (!allowed) return;
    let active = true;
    loadStaff()
      .then((data) => {
        if (active) {
          setRows(data);
          setLoadError(false);
        }
      })
      .catch(() => {
        if (active) setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [allowed]);

  function close() {
    setTarget(null);
    setEmail("");
    setReason("");
    setFailure(null);
  }
  async function execute(command: StaffCommand) {
    setBusy(true);
    setFailure(null);
    try {
      if (!(await requireRecentMfa())) {
        setBusy(false);
        return;
      }
      await sendStaffCommand(command);
      setPending(null);
      close();
      setSuccess("تم تنفيذ الإجراء بنجاح.");
      await refresh();
    } catch (error) {
      if (error instanceof StaffCommandError && error.definitive) {
        setPending(null);
        setFailure("definitive");
        void refresh();
      } else {
        setPending(command);
        setFailure("ambiguous");
      }
    } finally {
      setBusy(false);
    }
  }
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!target || !reason || busy) return;
    const command =
      target === "invite"
        ? makeCommand({
            action: "invite",
            email: email.trim(),
            staff_role: "TRUST_SAFETY",
            reason_code: reason,
          })
        : makeCommand({ action: "resetMfa", reason_code: reason }, target);
    void execute(command);
  }

  if (!allowed) return <PageState status="forbidden" />;
  return (
    <section dir="rtl">
      <h1>إدارة الفريق</h1>
      <p className="intro">
        إدارة أعضاء الفريق وحالة التحقق الثنائي والصلاحيات.
      </p>
      <div className="auth-actions">
        <button
          className="btn btn-primary"
          disabled={!!pending && pending.payload.action !== "invite"}
          onClick={() => {
            setSuccess("");
            setTarget("invite");
            if (pending?.payload.action === "invite") {
              setEmail(pending.payload.email ?? "");
              setReason(pending.payload.reason_code);
              setFailure("ambiguous");
            }
          }}
        >
          دعوة عضو
        </button>
      </div>
      {success && (
        <p className="alert alert-info" role="status">
          {success}
        </p>
      )}
      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={() => void refresh()}
      >
        <DataTable
          caption="أعضاء الفريق"
          rows={rows ?? []}
          rowKey={(row) => row.user_id}
          emptyMessage="لا يوجد أعضاء فريق لعرضهم."
          columns={[
            {
              key: "email",
              header: "البريد الإلكتروني",
              sortValue: (row) => row.email ?? "",
              render: (row) => <span dir="ltr">{row.email ?? "—"}</span>,
            },
            {
              key: "role",
              header: "الدور",
              render: (row) => (
                <StatusPill
                  label={
                    row.staff_role === "OWNER_SUPERADMIN"
                      ? "المالك"
                      : "الثقة والسلامة"
                  }
                  enumCode={row.staff_role}
                />
              ),
            },
            {
              key: "status",
              header: "الحالة",
              render: (row) => (
                <StatusPill
                  label={
                    row.status === "ACTIVE" && !row.email_confirmed
                      ? "بانتظار قبول الدعوة"
                      : row.status === "ACTIVE"
                        ? "نشط"
                        : row.status === "SUSPENDED"
                          ? "موقوف"
                          : row.status
                  }
                  enumCode={row.status}
                  tone={
                    row.status === "ACTIVE" && !row.email_confirmed
                      ? "warning"
                      : row.status === "ACTIVE"
                        ? "success"
                        : "neutral"
                  }
                />
              ),
            },
            {
              key: "mfa",
              header: "التحقق الثنائي",
              render: (row) => (row.has_verified_totp ? "مفعّل" : "غير مفعّل"),
            },
            {
              key: "last_sign_in",
              header: "آخر تسجيل دخول",
              render: (row) =>
                row.last_sign_in_at ? (
                  <time dateTime={row.last_sign_in_at} dir="ltr">
                    {new Date(row.last_sign_in_at).toLocaleString("ar-EG")}
                  </time>
                ) : (
                  "—"
                ),
            },
            {
              key: "permissions",
              header: "الصلاحيات",
              render: (row) => (
                <span dir="ltr">{row.permissions.join(", ") || "—"}</span>
              ),
            },
            {
              key: "actions",
              header: "الإجراءات",
              render: (row) => (
                <button
                  className="btn btn-ghost btn-sm"
                  disabled={
                    (!row.has_verified_totp &&
                      pending?.aggregate_id !== row.user_id) ||
                    row.status !== "ACTIVE" ||
                    (!!pending && pending.aggregate_id !== row.user_id)
                  }
                  onClick={() => {
                    setSuccess("");
                    setTarget(row);
                    if (pending?.aggregate_id === row.user_id) {
                      setReason(pending.payload.reason_code);
                      setFailure("ambiguous");
                    }
                  }}
                >
                  إعادة ضبط التحقق الثنائي
                </button>
              ),
            },
          ]}
        />
      </PageState>
      <Dialog
        open={target !== null}
        title={
          target === "invite" ? "دعوة عضو للفريق" : "إعادة ضبط التحقق الثنائي"
        }
        description={
          target === "invite"
            ? "ستُرسل دعوة إلى البريد الإلكتروني بدور الثقة والسلامة."
            : `سيحتاج ${target?.email ?? ""} إلى إعداد التحقق الثنائي مجددًا.`
        }
        onClose={() => {
          if (!busy) close();
        }}
      >
        {failure && (
          <div className="alert alert-danger" role="alert">
            {failure === "ambiguous"
              ? "تعذّر تأكيد نتيجة الإجراء. أعيدي المحاولة بالطلب نفسه لتجنب التكرار."
              : "رُفض الإجراء أو تغيّرت البيانات. راجعي الصلاحيات والبيانات ثم حاولي مجددًا."}
          </div>
        )}
        <form className="auth-form" onSubmit={submit}>
          {target === "invite" && (
            <div className="field">
              <label htmlFor="staff-email">البريد الإلكتروني</label>
              <input
                id="staff-email"
                type="email"
                dir="ltr"
                required
                maxLength={254}
                value={email}
                disabled={busy || !!pending}
                onChange={(event) => setEmail(event.target.value)}
              />
            </div>
          )}
          <div className="field">
            <label htmlFor="staff-reason">سبب الإجراء</label>
            <select
              id="staff-reason"
              required
              value={reason}
              disabled={busy || !!pending}
              onChange={(event) => setReason(event.target.value)}
            >
              <option value="">اختاري السبب...</option>
              {reasons.map((item) => (
                <option key={item.code} value={item.code}>
                  {item.label}
                </option>
              ))}
            </select>
          </div>
          <div className="auth-actions">
            {pending ? (
              <button
                className="btn btn-primary"
                type="button"
                disabled={busy}
                onClick={() => void execute(pending)}
              >
                إعادة المحاولة
              </button>
            ) : (
              <button
                className="btn btn-primary"
                type="submit"
                disabled={busy || !reason}
              >
                {busy ? "جاري التنفيذ..." : "تأكيد"}
              </button>
            )}
            <button
              className="btn btn-ghost"
              type="button"
              disabled={busy}
              onClick={close}
            >
              إلغاء
            </button>
          </div>
        </form>
      </Dialog>
    </section>
  );
}
