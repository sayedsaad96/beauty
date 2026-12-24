import { useEffect, useState, type FormEvent } from "react";
import { Dialog, PageState } from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  downloadRestrictedExport,
  loadExportPreview,
  makeCommand,
  readExportLink,
  type ExportKind,
  type ExportLink,
  type ExportPreview,
} from "./operationsApi";
import { useOperationsCommand } from "./useOperationsCommand";

const fieldLabels: Record<string, string> = {
  date: "التاريخ",
  actor_kind: "نوع المنفّذ",
  action_code: "رمز الإجراء",
  reason_present: "هل السبب موثّق",
  metric: "المؤشر",
  total: "الإجمالي",
};

export function RestrictedExportPanel() {
  const { requireRecentMfa } = useAdminAuth();
  const [kind, setKind] = useState<ExportKind>("AUDIT");
  const [preview, setPreview] = useState<ExportPreview | null>(null);
  const [issueOpen, setIssueOpen] = useState(false);
  const [reason, setReason] = useState("");
  const [link, setLink] = useState<ExportLink | null>(null);
  const [previewError, setPreviewError] = useState(false);
  const [error, setError] = useState("");
  const [refresh, setRefresh] = useState(0);
  const [downloading, setDownloading] = useState(false);
  const command = useOperationsCommand();

  useEffect(() => {
    let active = true;
    loadExportPreview(kind)
      .then((result) => {
        if (active) {
          setPreview(result);
          setPreviewError(false);
        }
      })
      .catch(() => {
        if (active) setPreviewError(true);
      });
    return () => {
      active = false;
    };
  }, [kind, refresh]);

  function selectKind(value: ExportKind) {
    setKind(value);
    setPreview(null);
    setPreviewError(false);
    setLink(null);
    setError("");
  }

  function open() {
    setReason("");
    setError("");
    command.reset();
    setIssueOpen(true);
  }

  function close() {
    if (command.busy) return;
    setIssueOpen(false);
    command.reset();
  }

  async function issue(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!preview || !reason.trim()) return;
    const response = await command.execute(
      command.pending ??
        makeCommand({
          command: "admin.exportRestricted",
          aggregate_id: null,
          expected_version: null,
          payload: { kind, reason_text: reason.trim() },
        }),
    );
    if (!response) return;
    try {
      setLink(readExportLink(response.next_action));
    } catch {
      setError("اتسجل طلب التصدير وتعذّر قراءة رابط التنزيل.");
    }
    setIssueOpen(false);
  }

  async function download() {
    if (!link || downloading) return;
    if (Date.parse(link.expires_at) <= Date.now()) {
      setError("صلاحية الرابط انتهت. أصدري نسخة جديدة.");
      setLink(null);
      return;
    }
    setDownloading(true);
    setError("");
    try {
      if (await requireRecentMfa()) await downloadRestrictedExport(link);
    } catch {
      setError("تعذّر التنزيل. راجعي صلاحية الرابط والجلسة.");
    } finally {
      setDownloading(false);
    }
  }

  return (
    <section aria-labelledby="restricted-export-title">
      <h2 id="restricted-export-title">تصدير مقيد</h2>
      <div className="field">
        <label htmlFor="export-kind">نوع التصدير</label>
        <select
          id="export-kind"
          value={kind}
          onChange={(event) => selectKind(event.target.value as ExportKind)}
        >
          <option value="AUDIT">مقتطف من سجل التدقيق</option>
          <option value="COUNTS">أعداد مجمّعة</option>
        </select>
      </div>
      <PageState
        status={previewError ? "error" : preview ? "ready" : "loading"}
        onRetry={() => setRefresh((value) => value + 1)}
      >
        {preview && (
          <>
            <p>عدد الصفوف في المعاينة {preview.row_count}</p>
            <ul aria-label="حقول التصدير">
              {preview.fields.map((field) => (
                <li key={field}>{fieldLabels[field] ?? field}</li>
              ))}
            </ul>
            <button className="btn btn-ghost" onClick={open}>
              اعتماد تصدير
            </button>
          </>
        )}
      </PageState>
      {link && (
        <div className="auth-actions">
          <button
            className="btn btn-ghost"
            disabled={downloading}
            onClick={() => void download()}
          >
            تنزيل الملف
          </button>
          <p>
            صلاحية الرابط لحد{" "}
            <time dateTime={link.expires_at}>
              {new Date(link.expires_at).toLocaleTimeString("ar-EG")}
            </time>
          </p>
        </div>
      )}
      {error && <p role="alert">{error}</p>}
      <Dialog
        open={issueOpen}
        title="اعتماد التصدير المقيد"
        description="اكتبي الغرض من التصدير لاعتماده وإصدار رابط صالح لمدة عشر دقايق."
        onClose={close}
      >
        <form className="auth-form" onSubmit={(event) => void issue(event)}>
          <div className="field">
            <label htmlFor="export-reason">غرض التصدير</label>
            <textarea
              id="export-reason"
              maxLength={500}
              required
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
            {command.pending
              ? "إعادة إرسال طلب التصدير"
              : "تأكيد وإصدار الرابط"}
          </button>
        </form>
      </Dialog>
    </section>
  );
}
