import { useCallback, useEffect, useState, type FormEvent } from "react";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import {
  makeAdminCommand,
  parseNextAction,
  useAdminCommand,
} from "../../lib/opsCommand";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadFounderBatches,
  loadFounderInvites,
  type FounderBatchRow,
  type FounderInviteRow,
  type FounderTargetRole,
} from "./invitesApi";

const ROLE_LABELS: Record<FounderTargetRole, string> = {
  MAKEUP_ARTIST: "ميك أب آرتست",
  BEAUTY_CENTER: "مركز تجميل",
  MODEL: "موديل",
};

function defaultExpiryLocal(): string {
  const d = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
  return d.toISOString().slice(0, 16);
}

export function FounderInvitesPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "INVITES_MANAGE");

  const [batches, setBatches] = useState<FounderBatchRow[] | null>(null);
  const [invites, setInvites] = useState<FounderInviteRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");
  const [issuedCode, setIssuedCode] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);

  // Issue dialog
  const [issueOpen, setIssueOpen] = useState(false);
  const [seatLimit, setSeatLimit] = useState(1);
  const [targetRole, setTargetRole] =
    useState<FounderTargetRole>("MAKEUP_ARTIST");
  const [expiresAt, setExpiresAt] = useState(defaultExpiryLocal);
  const [batchId, setBatchId] = useState("");
  const [campaignId, setCampaignId] = useState("");

  // Revoke dialog
  const [revokeTarget, setRevokeTarget] = useState<FounderInviteRow | null>(
    null,
  );
  const [reasonText, setReasonText] = useState("");

  const cmd = useAdminCommand();

  const reload = useCallback(() => {
    setLoadError(false);
    setBatches(null);
    setInvites(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    Promise.all([loadFounderBatches(), loadFounderInvites()])
      .then(([b, i]) => {
        if (!active) return;
        setBatches(b);
        setInvites(i);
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

  function openIssue() {
    setNotice("");
    setIssuedCode(null);
    setCopied(false);
    setSeatLimit(1);
    setTargetRole("MAKEUP_ARTIST");
    setExpiresAt(defaultExpiryLocal());
    setBatchId(crypto.randomUUID());
    setCampaignId("");
    cmd.reset();
    setIssueOpen(true);
  }

  function closeAll() {
    if (cmd.busy) return;
    setIssueOpen(false);
    setRevokeTarget(null);
    setReasonText("");
    cmd.reset();
  }

  async function submitIssue(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!batchId.trim() && !campaignId.trim()) return;
    const isoExpiry = new Date(expiresAt)
      .toISOString()
      .replace(/\.\d{3}Z$/, "Z");
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.issueFounderInvite",
        aggregate_id: null,
        expected_version: null,
        payload: {
          seat_limit: seatLimit,
          expires_at: isoExpiry,
          target_role: targetRole,
          ...(batchId.trim() ? { invitation_batch_id: batchId.trim() } : {}),
          ...(campaignId.trim() ? { campaign_id: campaignId.trim() } : {}),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    const parsed = parseNextAction<{ code?: string }>(result.next_action);
    if (parsed?.code) {
      setIssuedCode(parsed.code);
    }
    setNotice("تم إصدار دعوة المؤسسين بنجاح.");
    closeAll();
    reload();
  }

  async function submitRevoke(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!revokeTarget || !reasonText.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.revokeFounderInvite",
        aggregate_id: revokeTarget.id,
        expected_version: revokeTarget.version,
        payload: { reason_text: reasonText.trim() },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم إيقاف الدعوة مع بقاء المطالبات السابقة كما هي.");
    closeAll();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section className="operations-page" dir="rtl">
      <h1>دعوات المؤسسين</h1>
      <p className="intro">
        إصدار وإدارة دفعات دعوات المؤسسين الفردية وتتبع المقاعد (لا يدعم النظام
        الإرسال الجماعي من لوحة الإدارة).
      </p>

      <div className="alert alert-info" role="note">
        المطالبة بالدعوة لا تمنح Pro تلقائيًا؛ تُصدر المنح الترويجية بشكل منفصل
        من قسم منح Pro.
      </div>

      {issuedCode && (
        <div className="alert alert-danger" role="alert">
          <p>
            <strong>رمز الدعوة لمرة واحدة (يُحفظ مُشفّرًا ولن يظهر مجددًا):</strong>
          </p>
          <p className="code-block" dir="ltr">
            {issuedCode}
          </p>
          <button
            type="button"
            className="btn btn-ghost btn-sm"
            onClick={() => {
              void navigator.clipboard?.writeText(issuedCode);
              setCopied(true);
            }}
          >
            {copied ? "تم النسخ" : "نسخ الرمز"}
          </button>
        </div>
      )}

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <div className="auth-actions" style={{ marginBlock: "1rem" }}>
        <button
          type="button"
          className="btn btn-primary btn-sm"
          onClick={openIssue}
        >
          إصدار دعوة جديدة
        </button>
        <button
          type="button"
          className="btn btn-ghost btn-sm"
          onClick={reload}
        >
          تحديث
        </button>
      </div>

      <PageState
        status={
          loadError
            ? "error"
            : batches === null || invites === null
              ? "loading"
              : "ready"
        }
        onRetry={reload}
      >
        <div className="section-block">
          <h2>ملخص الدفعات</h2>
          <DataTable
            caption="دفعات دعوات المؤسسين"
            rows={batches ?? []}
            rowKey={(row) =>
              `${row.invitation_batch_id ?? "none"}-${row.campaign_id ?? "none"}-${row.target_role}`
            }
            emptyMessage="لا توجد دفعات دعوات بعد."
            columns={[
              {
                key: "batch",
                header: "الدفعة / الحملة",
                render: (row) => (
                  <code dir="ltr">
                    {row.invitation_batch_id ?? row.campaign_id ?? "—"}
                  </code>
                ),
              },
              {
                key: "role",
                header: "الدور المستهدف",
                render: (row) => ROLE_LABELS[row.target_role] ?? row.target_role,
              },
              { key: "issued", header: "صادرة", render: (row) => row.issued },
              {
                key: "claimed",
                header: "مطالب بها",
                render: (row) => row.claimed,
              },
              {
                key: "activated",
                header: "مفعّلة",
                render: (row) => row.activated,
              },
              {
                key: "granted",
                header: "ممنوحة",
                render: (row) => row.granted,
              },
              {
                key: "expired",
                header: "منتهية",
                render: (row) => row.expired,
              },
            ]}
          />
        </div>

        <div className="section-block">
          <h2>الدعوات الصادرة</h2>
          <DataTable
            caption="قائمة دعوات المؤسسين"
            rows={invites ?? []}
            rowKey={(row) => row.id}
            emptyMessage="لا توجد دعوات صادرة بعد."
            columns={[
              {
                key: "hint",
                header: "نهاية الرمز",
                render: (row) => <code dir="ltr">••••{row.code_hint}</code>,
              },
              {
                key: "role",
                header: "الدور",
                render: (row) => ROLE_LABELS[row.target_role] ?? row.target_role,
              },
              {
                key: "seats",
                header: "المقاعد",
                render: (row) => `${row.seats_claimed} / ${row.seat_limit}`,
              },
              {
                key: "status",
                header: "الحالة",
                render: (row) => (
                  <StatusPill
                    label={row.invite_status}
                    enumCode={row.invite_status}
                    tone={
                      row.invite_status === "ACTIVE"
                        ? "success"
                        : row.invite_status === "REVOKED"
                          ? "danger"
                          : "warning"
                    }
                  />
                ),
              },
              {
                key: "expires",
                header: "الانتهاء",
                render: (row) => (
                  <time dateTime={row.expires_at}>
                    {new Date(row.expires_at).toLocaleDateString("ar-EG")}
                  </time>
                ),
              },
              {
                key: "actions",
                header: "الإجراء",
                render: (row) =>
                  row.invite_status === "ACTIVE" ? (
                    <button
                      type="button"
                      className="btn btn-danger btn-sm"
                      onClick={() => {
                        setNotice("");
                        setReasonText("");
                        cmd.reset();
                        setRevokeTarget(row);
                      }}
                    >
                      إلغاء الدعوة
                    </button>
                  ) : (
                    "—"
                  ),
              },
            ]}
          />
        </div>
      </PageState>

      <Dialog
        open={issueOpen}
        title="إصدار دعوة مؤسس جديدة"
        description="يُعرض رمز الدعوة مرة واحدة فقط بعد الإصدار. يلزم تحقق ثنائي حديث."
        onClose={closeAll}
      >
        <form className="auth-form" onSubmit={(e) => void submitIssue(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <div className="field">
              <label htmlFor="inv-role">الدور المستهدف</label>
              <select
                id="inv-role"
                value={targetRole}
                onChange={(e) =>
                  setTargetRole(e.target.value as FounderTargetRole)
                }
              >
                <option value="MAKEUP_ARTIST">ميك أب آرتست</option>
                <option value="BEAUTY_CENTER">مركز تجميل</option>
                <option value="MODEL">موديل</option>
              </select>
            </div>
            <div className="field">
              <label htmlFor="inv-seats">عدد المقاعد</label>
              <input
                id="inv-seats"
                type="number"
                min={1}
                value={seatLimit}
                required
                onChange={(e) =>
                  setSeatLimit(Math.max(1, Number(e.target.value) || 1))
                }
              />
            </div>
            <div className="field">
              <label htmlFor="inv-expires">تاريخ الانتهاء</label>
              <input
                id="inv-expires"
                type="datetime-local"
                dir="ltr"
                value={expiresAt}
                required
                onChange={(e) => setExpiresAt(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="inv-batch">معرّف الدفعة (UUID)</label>
              <input
                id="inv-batch"
                dir="ltr"
                value={batchId}
                onChange={(e) => setBatchId(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="inv-campaign">معرّف الحملة (اختياري UUID)</label>
              <input
                id="inv-campaign"
                dir="ltr"
                value={campaignId}
                onChange={(e) => setCampaignId(e.target.value)}
              />
            </div>
          </fieldset>
          <div className="auth-actions">
            <button
              type="submit"
              className="btn btn-primary"
              disabled={
                cmd.busy ||
                (!cmd.pending && !batchId.trim() && !campaignId.trim())
              }
            >
              {cmd.pending ? "إعادة إرسال الطلب" : "إصدار الرمز"}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={cmd.busy}
              onClick={closeAll}
            >
              إلغاء
            </button>
          </div>
        </form>
      </Dialog>

      <Dialog
        open={revokeTarget !== null}
        title="إلغاء دعوة المؤسس"
        description={`سيتم إيقاف الدعوة (••••${revokeTarget?.code_hint ?? ""}) دون المساس بالمطالبات السابقة.`}
        onClose={closeAll}
      >
        <form className="auth-form" onSubmit={(e) => void submitRevoke(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <div className="field">
              <label htmlFor="inv-revoke-reason">سبب الإلغاء (إلزامي)</label>
              <textarea
                id="inv-revoke-reason"
                rows={3}
                value={reasonText}
                required
                onChange={(e) => setReasonText(e.target.value)}
              />
            </div>
          </fieldset>
          <div className="auth-actions">
            <button
              type="submit"
              className="btn btn-danger"
              disabled={cmd.busy || (!cmd.pending && !reasonText.trim())}
            >
              {cmd.pending ? "إعادة إرسال الطلب" : "تأكيد الإلغاء"}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={cmd.busy}
              onClick={closeAll}
            >
              رجوع
            </button>
          </div>
        </form>
      </Dialog>
    </section>
  );
}
