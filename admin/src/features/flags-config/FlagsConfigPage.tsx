import { useCallback, useEffect, useState, type FormEvent } from "react";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  loadFlagsConfig,
  makeSettingCommand,
  sendFlagsCommand,
  SettingCommandError,
  type AppConfig,
  type FeatureFlag,
  type FlagsConfig,
  type SettingCommand,
} from "./flagsConfigApi";

type Edit =
  | { kind: "flag"; row: FeatureFlag }
  | { kind: "config"; row: AppConfig; value: string };

export function FlagsConfigPage() {
  const { adminMe, requireRecentMfa } = useAdminAuth();
  const allowed = adminMe?.permissions.includes("FLAGS_MANAGE") ?? false;
  const [data, setData] = useState<FlagsConfig | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [edit, setEdit] = useState<Edit | null>(null);
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [pending, setPending] = useState<SettingCommand | null>(null);
  const [failure, setFailure] = useState("");
  const [success, setSuccess] = useState(false);

  const reload = useCallback(async () => {
    try {
      setData(await loadFlagsConfig());
      setLoadError(false);
    } catch {
      setLoadError(true);
    }
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    loadFlagsConfig()
      .then((settings) => {
        if (active) {
          setData(settings);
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

  const numberValue = edit?.kind === "config" ? Number(edit.value) : null;
  const invalidNumber =
    edit?.kind === "config" &&
    (edit.value.trim() === "" ||
      numberValue === null ||
      !Number.isSafeInteger(numberValue) ||
      edit.row.min_value === null ||
      numberValue < edit.row.min_value ||
      edit.row.max_value === null ||
      numberValue > edit.row.max_value);

  function open(target: Edit) {
    setEdit(target);
    setReason("");
    setFailure("");
    setSuccess(false);
  }

  function resetDialog() {
    setEdit(null);
    setPending(null);
    setFailure("");
  }

  function close() {
    if (busy) return;
    if (pending) void reload();
    resetDialog();
  }

  async function save(command: SettingCommand) {
    if (busy) return;
    setBusy(true);
    setFailure("");
    try {
      if (!(await requireRecentMfa())) return;

      await sendFlagsCommand(command);
      resetDialog();
      setSuccess(true);
      await reload();
    } catch (error) {
      if (error instanceof SettingCommandError && error.definitive) {
        setPending(null);
        setFailure(
          error.code === "VERSION_CONFLICT"
            ? "اتغيّر الإعداد أثناء التعديل. اقفلي النافذة وراجعي القيمة الحالية قبل المحاولة من جديد."
            : "تم رفض التغيير. راجعي صلاحية الجلسة وحالة الإعداد.",
        );
        await reload();
      } else {
        setPending(command);
        setFailure("تعذّر تأكيد نتيجة الحفظ. أعيدي إرسال نفس الطلب.");
      }
    } finally {
      setBusy(false);
    }
  }

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending) {
      void save(pending);
      return;
    }
    if (!edit || !reason.trim() || invalidNumber) return;
    const reason_text = reason.trim();
    if (edit.kind === "flag") {
      void save(
        makeSettingCommand(
          {
            command: "admin.setFlag",
            aggregate_id: edit.row.id,
            payload: { enabled: !edit.row.enabled, reason_text },
          },
          edit.row.version,
        ),
      );
    } else if (numberValue !== null && edit.row.version !== null) {
      void save(
        makeSettingCommand(
          {
            command: "admin.setConfig",
            aggregate_id: null,
            payload: { key: edit.row.key, value: numberValue, reason_text },
          },
          edit.row.version,
        ),
      );
    }
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section dir="rtl">
      <h1>الأعلام والإعدادات</h1>
      {success && (
        <p className="alert alert-info" role="status">
          تم حفظ التغيير.
        </p>
      )}
      <PageState
        status={loadError ? "error" : data ? "ready" : "loading"}
        onRetry={() => void reload()}
      >
        <h2>أعلام الميزات</h2>
        <DataTable
          caption="الأعلام حسب البيئة"
          rows={data?.flags ?? []}
          rowKey={(row) => row.id}
          columns={[
            {
              key: "environment",
              header: "البيئة",
              render: (row) => <span dir="ltr">{row.environment}</span>,
            },
            {
              key: "key",
              header: "العلم",
              render: (row) => <span dir="ltr">{row.key}</span>,
            },
            {
              key: "stage",
              header: "المرحلة",
              render: (row) => <span dir="ltr">{row.stage}</span>,
            },
            {
              key: "enabled",
              header: "الحالة",
              render: (row) => (
                <StatusPill
                  label={row.enabled ? "مفعّل" : "متوقف"}
                  enumCode={row.enabled ? "ON" : "OFF"}
                  tone={row.enabled ? "success" : "neutral"}
                />
              ),
            },
            {
              key: "lock",
              header: "سبب القفل",
              render: (row) => row.locked_reason ?? "—",
            },
            {
              key: "action",
              header: "إجراء",
              render: (row) =>
                !row.locked_reason && (
                  <button
                    className="btn btn-ghost btn-sm"
                    onClick={() => open({ kind: "flag", row })}
                  >
                    تعديل
                  </button>
                ),
            },
          ]}
        />

        <h2>إعدادات التطبيق</h2>
        <DataTable
          caption="الإعدادات وحدودها"
          rows={data?.config ?? []}
          rowKey={(row) => row.key}
          columns={[
            {
              key: "key",
              header: "المفتاح",
              render: (row) => <span dir="ltr">{row.key}</span>,
            },
            {
              key: "description",
              header: "الوصف",
              render: (row) => row.description,
            },
            { key: "type", header: "النوع", render: (row) => row.value_type },
            {
              key: "value",
              header: "القيمة",
              render: (row) => (
                <span dir="ltr">
                  {row.value === null ? "—" : String(row.value)}
                </span>
              ),
            },
            {
              key: "range",
              header: "النطاق",
              render: (row) =>
                row.min_value === null ? (
                  "—"
                ) : (
                  <span dir="ltr">
                    {row.min_value} – {row.max_value}
                  </span>
                ),
            },
            {
              key: "lock",
              header: "سبب القفل",
              render: (row) => row.locked_reason ?? "—",
            },
            {
              key: "action",
              header: "إجراء",
              render: (row) =>
                !row.locked_reason &&
                row.version !== null &&
                row.value_type === "number" && (
                  <button
                    className="btn btn-ghost btn-sm"
                    onClick={() =>
                      open({ kind: "config", row, value: String(row.value) })
                    }
                  >
                    تعديل
                  </button>
                ),
            },
          ]}
        />
      </PageState>

      <Dialog
        open={edit !== null}
        title="تأكيد التغيير"
        description="راجعي القيمة وأدخلي سببًا قبل الحفظ. يمكن تعديل القيمة مرة أخرى بعد حفظها."
        onClose={close}
      >
        {edit && (
          <form className="auth-form" onSubmit={submit}>
            <p dir="ltr">{edit.row.key}</p>
            {edit.kind === "flag" ? (
              <p>
                {edit.row.enabled ? "إيقاف" : "تفعيل"} في بيئة{" "}
                <b dir="ltr">{edit.row.environment}</b>
              </p>
            ) : (
              <div className="field">
                <label htmlFor="settings-value">القيمة الجديدة</label>
                <input
                  id="settings-value"
                  type="number"
                  step="1"
                  required
                  value={edit.value}
                  disabled={busy || pending !== null}
                  min={edit.row.min_value ?? undefined}
                  max={edit.row.max_value ?? undefined}
                  onChange={(event) =>
                    setEdit({ ...edit, value: event.target.value })
                  }
                />
              </div>
            )}
            <div className="field">
              <label htmlFor="settings-reason">السبب</label>
              <textarea
                id="settings-reason"
                required
                maxLength={500}
                value={reason}
                disabled={busy || pending !== null}
                onChange={(event) => setReason(event.target.value)}
              />
            </div>
            {failure && (
              <p className="alert alert-danger" role="alert">
                {failure}
              </p>
            )}
            <div className="auth-actions">
              <button
                className="btn btn-primary"
                disabled={busy || !reason.trim() || invalidNumber}
              >
                {busy ? "جارٍ الحفظ…" : pending ? "إعادة المحاولة" : "تأكيد"}
              </button>
              <button
                className="btn btn-ghost"
                type="button"
                disabled={busy}
                onClick={close}
              >
                إغلاق
              </button>
            </div>
          </form>
        )}
      </Dialog>
    </section>
  );
}
