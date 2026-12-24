import { useCallback, useEffect, useState, type FormEvent } from "react";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  ALLOWED_STAFF_PERMISSIONS,
  loadStaff,
  makeCommand,
  sendStaffCommand,
  StaffCommandError,
  type StaffCommand,
  type StaffGrantablePermission,
  type StaffMember,
  type StaffRole,
} from "./staffApi";

const reasons = [
  { code: "STAFF_ONBOARDING", label: "انضمام عضو للفريق" },
  { code: "ROLE_CHANGE", label: "تغيير الدور الإداري" },
  { code: "PERMISSION_UPDATE", label: "تحديث الصلاحيات" },
  { code: "MFA_DEVICE_LOST", label: "فقدان جهاز التحقق" },
  { code: "SECURITY", label: "سبب أمني" },
  { code: "OFFBOARDING", label: "إنهاء صلاحية عضو" },
  { code: "OTHER", label: "سبب آخر" },
];

type StaffModalState =
  | { kind: "invite" }
  | { kind: "resetMfa"; member: StaffMember }
  | { kind: "suspend"; member: StaffMember }
  | { kind: "setRole"; member: StaffMember }
  | { kind: "grantPermission" | "revokePermission"; member: StaffMember };

export function StaffPage() {
  const { adminMe, requireRecentMfa } = useAdminAuth();
  const allowed = adminMe?.permissions.includes("STAFF_MANAGE") ?? false;
  const [rows, setRows] = useState<StaffMember[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [modal, setModal] = useState<StaffModalState | null>(null);
  const [email, setEmail] = useState("");
  const [staffRole, setStaffRole] = useState<StaffRole>("TRUST_SAFETY");
  const [permission, setPermission] =
    useState<StaffGrantablePermission>("MODERATION_DECIDE");
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<"ambiguous" | "definitive" | null>(
    null,
  );
  const [pending, setPending] = useState<StaffCommand | null>(null);
  const [success, setSuccess] = useState("");

  const activeOwnerCount = (rows ?? []).filter(
    (r) => r.staff_role === "OWNER_SUPERADMIN" && r.status === "ACTIVE",
  ).length;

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
    setModal(null);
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
    if (!modal || !reason || busy) return;
    let command: StaffCommand;
    switch (modal.kind) {
      case "invite":
        command = makeCommand({
          action: "invite",
          email: email.trim(),
          staff_role: "TRUST_SAFETY",
          reason_code: reason,
        });
        break;
      case "resetMfa":
        command = makeCommand(
          { action: "resetMfa", reason_code: reason },
          modal.member,
        );
        break;
      case "suspend":
        command = makeCommand(
          { action: "suspend", reason_code: reason },
          modal.member,
        );
        break;
      case "setRole":
        command = makeCommand(
          { action: "setRole", staff_role: staffRole, reason_code: reason },
          modal.member,
        );
        break;
      case "grantPermission":
      case "revokePermission":
        command = makeCommand(
          { action: modal.kind, permission, reason_code: reason },
          modal.member,
        );
        break;
    }
    void execute(command);
  }

  if (!allowed) return <PageState status="forbidden" />;

  const modalTitle =
    modal?.kind === "invite"
      ? "دعوة عضو للفريق"
      : modal?.kind === "resetMfa"
        ? "إعادة ضبط التحقق الثنائي"
        : modal?.kind === "suspend"
          ? "إيقاف عضو الفريق"
          : modal?.kind === "setRole"
            ? "تغيير الدور الإداري"
            : modal?.kind === "grantPermission"
              ? "منح صلاحية"
              : "سحب صلاحية";

  return (
    <section dir="rtl">
      <h1>إدارة الفريق</h1>
      <p className="intro">
        إدارة أعضاء الفريق وحالة التحقق الثنائي والصلاحيات (دوران معتمدان فقط
        في V1: المالك الأعلى والثقة والسلامة).
      </p>

      <div className="alert alert-info" role="note">
        حالة قائمة السماح للشبكة (Allowlist — OD-19): إعداد معلوماتي يُدار على
        مستوى البنية التحتية قبل النشر للإنتاج.
      </div>

      <div className="auth-actions">
        <button
          className="btn btn-primary"
          disabled={!!pending && pending.payload.action !== "invite"}
          onClick={() => {
            setSuccess("");
            setModal({ kind: "invite" });
            if (pending?.payload.action === "invite") {
              setEmail(pending.payload.email);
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
              render: (row) => {
                const isLastOwner =
                  row.staff_role === "OWNER_SUPERADMIN" &&
                  row.status === "ACTIVE" &&
                  activeOwnerCount <= 1;
                const lockedByPending =
                  !!pending && pending.aggregate_id !== row.user_id;
                return (
                  <div className="auth-actions">
                    <button
                      className="btn btn-ghost btn-sm"
                      disabled={
                        (!row.has_verified_totp &&
                          pending?.aggregate_id !== row.user_id) ||
                        row.status !== "ACTIVE" ||
                        lockedByPending
                      }
                      onClick={() => {
                        setSuccess("");
                        setModal({ kind: "resetMfa", member: row });
                        if (pending?.aggregate_id === row.user_id) {
                          setReason(pending.payload.reason_code);
                          setFailure("ambiguous");
                        }
                      }}
                    >
                      إعادة ضبط التحقق الثنائي
                    </button>
                    <button
                      className="btn btn-ghost btn-sm"
                      disabled={
                        row.status !== "ACTIVE" || isLastOwner || lockedByPending
                      }
                      onClick={() => {
                        setSuccess("");
                        setStaffRole(
                          row.staff_role === "OWNER_SUPERADMIN"
                            ? "OWNER_SUPERADMIN"
                            : "TRUST_SAFETY",
                        );
                        setReason("");
                        setModal({ kind: "setRole", member: row });
                      }}
                    >
                      تغيير الدور
                    </button>
                    <button
                      className="btn btn-ghost btn-sm"
                      disabled={row.status !== "ACTIVE" || lockedByPending}
                      onClick={() => {
                        setSuccess("");
                        setPermission("MODERATION_DECIDE");
                        setReason("");
                        setModal({ kind: "grantPermission", member: row });
                      }}
                    >
                      منح صلاحية
                    </button>
                    <button
                      className="btn btn-ghost btn-sm"
                      disabled={
                        row.status !== "ACTIVE" ||
                        row.permissions.length === 0 ||
                        lockedByPending
                      }
                      onClick={() => {
                        setSuccess("");
                        const firstGrant = ALLOWED_STAFF_PERMISSIONS.find((p) =>
                          row.permissions.includes(p),
                        );
                        if (firstGrant) setPermission(firstGrant);
                        setReason("");
                        setModal({ kind: "revokePermission", member: row });
                      }}
                    >
                      سحب صلاحية
                    </button>
                    <button
                      className="btn btn-danger btn-sm"
                      disabled={
                        row.status !== "ACTIVE" || isLastOwner || lockedByPending
                      }
                      onClick={() => {
                        setSuccess("");
                        setReason("");
                        setModal({ kind: "suspend", member: row });
                      }}
                    >
                      إيقاف العضو
                    </button>
                  </div>
                );
              },
            },
          ]}
        />
      </PageState>
      <Dialog
        open={modal !== null}
        title={modalTitle}
        description={
          modal?.kind === "invite"
            ? "ستُرسل دعوة إلى البريد الإلكتروني بدور الثقة والسلامة."
            : modal?.kind === "suspend"
              ? `سيتم إيقاف ${modal.member.email ?? ""} وسحب جلسته فورًا.`
              : `سيُطبَّق الإجراء على ${modal?.member.email ?? ""} مع تسجيله في التدقيق.`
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
          {modal?.kind === "invite" && (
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
          {modal?.kind === "setRole" && (
            <div className="field">
              <label htmlFor="staff-role">الدور الإداري</label>
              <select
                id="staff-role"
                value={staffRole}
                disabled={busy || !!pending}
                onChange={(event) =>
                  setStaffRole(event.target.value as StaffRole)
                }
              >
                <option value="OWNER_SUPERADMIN">
                  المالك الأعلى (OWNER_SUPERADMIN)
                </option>
                <option value="TRUST_SAFETY">
                  الثقة والسلامة (TRUST_SAFETY)
                </option>
              </select>
            </div>
          )}
          {(modal?.kind === "grantPermission" ||
            modal?.kind === "revokePermission") && (
            <div className="field">
              <label htmlFor="staff-permission">الصلاحية</label>
              <select
                id="staff-permission"
                value={permission}
                disabled={busy || !!pending}
                onChange={(event) =>
                  setPermission(event.target.value as StaffGrantablePermission)
                }
              >
                {ALLOWED_STAFF_PERMISSIONS.map((perm) => (
                  <option key={perm} value={perm}>
                    {perm}
                  </option>
                ))}
              </select>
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
                className={
                  modal?.kind === "suspend"
                    ? "btn btn-danger"
                    : "btn btn-primary"
                }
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
