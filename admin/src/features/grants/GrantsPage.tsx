import { useCallback, useEffect, useState, type FormEvent } from "react";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
  type StatusTone,
} from "../../design/components";
import {
  makeAdminCommand,
  mapAdminCommandError,
  useAdminCommand,
} from "../../lib/opsCommand";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadApprovedProBundles,
  loadPromoGrantDetail,
  loadPromoGrants,
  previewPromoGrant,
  type ApprovedProBundle,
  type PromoGrantDetail,
  type PromoGrantPreview,
  type PromoGrantRow,
} from "./grantsApi";

const STATUS_TONE: Record<string, StatusTone> = {
  ACTIVE: "success",
  EXPIRING_SOON: "warning",
  SCHEDULED: "neutral",
  EXPIRED: "neutral",
  REVOKED: "danger",
};

function toIsoNoMs(localValue: string): string {
  return new Date(localValue).toISOString().replace(/\.\d{3}Z$/, "Z");
}

function defaultWindow() {
  const start = new Date();
  const end = new Date(Date.now() + 90 * 24 * 60 * 60 * 1000);
  return {
    start: start.toISOString().slice(0, 16),
    end: end.toISOString().slice(0, 16),
  };
}

export function GrantsPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "GRANTS_MANAGE");

  const [grants, setGrants] = useState<PromoGrantRow[] | null>(null);
  const [bundles, setBundles] = useState<ApprovedProBundle[]>([]);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  // Composer state
  const [composeOpen, setComposeOpen] = useState(false);
  const [brandId, setBrandId] = useState("");
  const [selectedBundleKey, setSelectedBundleKey] = useState("");
  const [startsAt, setStartsAt] = useState(() => defaultWindow().start);
  const [expiresAt, setExpiresAt] = useState(() => defaultWindow().end);
  const [inviteClaimId, setInviteClaimId] = useState("");
  const [reasonText, setReasonText] = useState("");
  const [preview, setPreview] = useState<PromoGrantPreview | null>(null);
  const [previewError, setPreviewError] = useState("");

  // Detail state
  const [detail, setDetail] = useState<PromoGrantDetail | null>(null);
  const [detailError, setDetailError] = useState(false);
  const [actionKind, setActionKind] = useState<"extend" | "revoke" | null>(
    null,
  );
  const [extendTo, setExtendTo] = useState("");
  const [actionReason, setActionReason] = useState("");

  const cmd = useAdminCommand();

  const reload = useCallback(() => {
    setLoadError(false);
    setGrants(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    Promise.all([loadPromoGrants(), loadApprovedProBundles()])
      .then(([g, b]) => {
        if (!active) return;
        setGrants(g);
        setBundles(b);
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

  function openComposer() {
    const win = defaultWindow();
    setNotice("");
    setBrandId("");
    setSelectedBundleKey(bundles[0] ? `${bundles[0].id}:${bundles[0].version}` : "");
    setStartsAt(win.start);
    setExpiresAt(win.end);
    setInviteClaimId("");
    setReasonText("");
    setPreview(null);
    setPreviewError("");
    cmd.reset();
    setComposeOpen(true);
  }

  async function openDetail(row: PromoGrantRow) {
    setNotice("");
    setDetail(null);
    setDetailError(false);
    setActionKind(null);
    setActionReason("");
    setExtendTo(new Date(row.expires_at).toISOString().slice(0, 16));
    cmd.reset();
    try {
      const loaded = await loadPromoGrantDetail(row.id);
      setDetail(loaded);
    } catch {
      setDetailError(true);
    }
  }

  function closeAll() {
    if (cmd.busy) return;
    setComposeOpen(false);
    setDetail(null);
    setDetailError(false);
    setActionKind(null);
    setPreview(null);
    setPreviewError("");
    cmd.reset();
  }

  async function runPreview() {
    setPreviewError("");
    setPreview(null);
    const [bundleId, versionRaw] = selectedBundleKey.split(":");
    if (!brandId.trim() || !bundleId || !versionRaw) {
      setPreviewError("اختاري البراند وحزمة Pro المعتمدة أولًا.");
      return;
    }
    try {
      const result = await previewPromoGrant({
        brandId: brandId.trim(),
        bundleId,
        bundleVersion: Number(versionRaw),
        startsAt: toIsoNoMs(startsAt),
        expiresAt: toIsoNoMs(expiresAt),
        inviteClaimId: inviteClaimId.trim() || undefined,
      });
      setPreview(result);
    } catch (err) {
      const msg = err instanceof Error ? err.message : undefined;
      setPreviewError(mapAdminCommandError(msg));
    }
  }

  async function confirmGrant(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const [bundleId, versionRaw] = selectedBundleKey.split(":");
    if (!brandId.trim() || !bundleId || !versionRaw || !reasonText.trim())
      return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.grantPromo",
        aggregate_id: brandId.trim(),
        expected_version: null,
        payload: {
          benefit_bundle_id: bundleId,
          bundle_version: Number(versionRaw),
          starts_at: toIsoNoMs(startsAt),
          expires_at: toIsoNoMs(expiresAt),
          reason_text: reasonText.trim(),
          ...(inviteClaimId.trim()
            ? { invite_claim_id: inviteClaimId.trim() }
            : {}),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم إصدار منحة Pro الترويجية بنجاح.");
    closeAll();
    reload();
  }

  async function submitDetailAction(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!detail || !actionKind || !actionReason.trim()) return;
    const request =
      cmd.pending ??
      (actionKind === "extend"
        ? makeAdminCommand({
            command: "admin.extendPromo",
            aggregate_id: detail.id,
            expected_version: detail.version,
            payload: {
              expires_at: toIsoNoMs(extendTo),
              reason_text: actionReason.trim(),
            },
          })
        : makeAdminCommand({
            command: "admin.revokePromo",
            aggregate_id: detail.id,
            expected_version: detail.version,
            payload: { reason_text: actionReason.trim() },
          }));
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice(
      actionKind === "extend"
        ? "تم تمديد مدة المنحة وتحديث السجل."
        : "تم إلغاء المنحة وتوثيق السبب.",
    );
    closeAll();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section className="operations-page" dir="rtl">
      <h1>منح Pro</h1>
      <p className="intro">
        إصدار وتتبع المنح الترويجية الفردية للبراندات المؤهلة (لا يدعم النظام
        المنح الجماعية).
      </p>

      <div className="alert alert-info" role="note">
        0 ج.م — ليست إيرادًا ولا يوجد خصم أو تجديد تلقائي. تمنح للبراندات فقط
        إلى حين اعتماد حزمة مستخدمين مستقلة (DOC-17).
      </div>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <div className="auth-actions" style={{ marginBlock: "1rem" }}>
        <button
          type="button"
          className="btn btn-primary btn-sm"
          onClick={openComposer}
        >
          إصدار منحة Pro فردية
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
        status={loadError ? "error" : grants === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption="سجل منح Pro الترويجية"
          rows={grants ?? []}
          rowKey={(row) => row.id}
          emptyMessage="لا توجد منح ترويجية مسجلة."
          columns={[
            {
              key: "brand",
              header: "البراند",
              render: (row) => (
                <div>
                  <div>{row.brand_name ?? "—"}</div>
                  <code dir="ltr" className="status-pill-code">
                    {row.brand_id}
                  </code>
                </div>
              ),
            },
            {
              key: "bundle",
              header: "الإصدار والمصدر",
              render: (row) => `v${row.bundle_version} · ${row.source}`,
            },
            {
              key: "status",
              header: "الحالة الفعلية",
              render: (row) => (
                <StatusPill
                  label={
                    row.effective_status === "EXPIRING_SOON"
                      ? "تنتهي قريبًا"
                      : row.effective_status
                  }
                  enumCode={row.effective_status}
                  tone={STATUS_TONE[row.effective_status] ?? "neutral"}
                />
              ),
            },
            {
              key: "period",
              header: "الفترة",
              render: (row) =>
                `${new Date(row.starts_at).toLocaleDateString("ar-EG")} → ${new Date(row.expires_at).toLocaleDateString("ar-EG")}`,
            },
            {
              key: "actions",
              header: "التفاصيل",
              render: (row) => (
                <button
                  type="button"
                  className="btn btn-ghost btn-sm"
                  onClick={() => void openDetail(row)}
                >
                  عرض السجل
                </button>
              ),
            },
          ]}
        />
      </PageState>

      <Dialog
        open={composeOpen}
        title="إصدار منحة Pro ترويجية (هدف واحد)"
        description="لا يمكن منح حساب مستخدم/موديل مسمى Professional Pro (DOC-17)."
        onClose={closeAll}
      >
        <form className="auth-form" onSubmit={(e) => void confirmGrant(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          {previewError && (
            <div className="alert alert-danger" role="alert">
              {previewError}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <div className="field">
              <label htmlFor="grant-target-type">نوع الهدف</label>
              <select id="grant-target-type" value="BRAND" disabled>
                <option value="BRAND">براند مؤهل (BRAND)</option>
                <option value="USER" disabled>
                  مستخدم / موديل (معطّل — DOC-17)
                </option>
              </select>
            </div>
            <div className="field">
              <label htmlFor="grant-brand">معرّف البراند (UUID)</label>
              <input
                id="grant-brand"
                dir="ltr"
                value={brandId}
                required
                onChange={(e) => setBrandId(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="grant-bundle">حزمة Pro المعتمدة</label>
              <select
                id="grant-bundle"
                value={selectedBundleKey}
                onChange={(e) => setSelectedBundleKey(e.target.value)}
              >
                <option value="">اختاري حزمة...</option>
                {bundles.map((b) => (
                  <option key={`${b.id}:${b.version}`} value={`${b.id}:${b.version}`}>
                    PRO v{b.version}
                  </option>
                ))}
              </select>
            </div>
            <div className="field">
              <label htmlFor="grant-start">تاريخ البداية</label>
              <input
                id="grant-start"
                type="datetime-local"
                dir="ltr"
                value={startsAt}
                required
                onChange={(e) => setStartsAt(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="grant-end">تاريخ الانتهاء</label>
              <input
                id="grant-end"
                type="datetime-local"
                dir="ltr"
                value={expiresAt}
                required
                onChange={(e) => setExpiresAt(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="grant-claim">
                معرّف مطالبة دعوة المؤسس (اختياري UUID)
              </label>
              <input
                id="grant-claim"
                dir="ltr"
                value={inviteClaimId}
                onChange={(e) => setInviteClaimId(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="grant-reason">سبب الإصدار (إلزامي)</label>
              <textarea
                id="grant-reason"
                rows={2}
                value={reasonText}
                required
                onChange={(e) => setReasonText(e.target.value)}
              />
            </div>
          </fieldset>

          <div className="auth-actions">
            <button
              type="button"
              className="btn btn-ghost btn-sm"
              disabled={cmd.busy || cmd.pending !== null}
              onClick={() => void runPreview()}
            >
              معاينة المنحة قبل التأكيد
            </button>
          </div>

          {preview && (
            <div
              className={`alert ${preview.overlap ? "alert-danger" : "alert-info"}`}
            >
              <p>
                <strong>
                  0 ج.م — ليست إيرادًا ولا يوجد خصم تلقائي (الإصدار v
                  {preview.bundle_version})
                </strong>
              </p>
              {preview.overlap && (
                <p>تحذير: توجد منحة نشطة متداخلة مع هذه الفترة.</p>
              )}
              <pre className="code-block" dir="ltr">
                {JSON.stringify(preview.limits, null, 2)}
              </pre>
            </div>
          )}

          <div className="auth-actions">
            <button
              type="submit"
              className="btn btn-primary"
              disabled={
                cmd.busy ||
                (!cmd.pending &&
                  (!brandId.trim() ||
                    !selectedBundleKey ||
                    !reasonText.trim() ||
                    preview?.overlap === true))
              }
            >
              {cmd.pending ? "إعادة إرسال الطلب" : "تأكيد وإصدار المنحة"}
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
        open={detailError || detail !== null}
        title="تفاصيل المنحة والسجل غير القابل للتعديل"
        onClose={closeAll}
      >
        {detailError && (
          <div className="alert alert-danger" role="alert">
            تعذّر تحميل تفاصيل المنحة.
          </div>
        )}
        {detail && (
          <div className="section-block" style={{ marginBlock: 0 }}>
            <dl className="detail-dl">
              <div>
                <dt>البراند</dt>
                <dd>{detail.brand_name ?? detail.brand_id}</dd>
              </div>
              <div>
                <dt>الحالة</dt>
                <dd>{detail.effective_status}</dd>
              </div>
              <div>
                <dt>الإصدار</dt>
                <dd>v{detail.bundle_version}</dd>
              </div>
            </dl>

            <div>
              <strong>سجل التعديلات (للقراءة فقط):</strong>
              <ul className="stat-list">
                {detail.history.map((h) => (
                  <li key={h.id}>
                    <code dir="ltr">{h.action_code}</code>
                    <span>{h.reason_text ?? "—"}</span>
                  </li>
                ))}
              </ul>
            </div>

            {detail.grant_status === "ACTIVE" && (
              <div className="auth-actions">
                <button
                  type="button"
                  className="btn btn-ghost btn-sm"
                  onClick={() => {
                    setActionKind("extend");
                    setActionReason("");
                    cmd.reset();
                  }}
                >
                  تمديد الفترة
                </button>
                <button
                  type="button"
                  className="btn btn-danger btn-sm"
                  onClick={() => {
                    setActionKind("revoke");
                    setActionReason("");
                    cmd.reset();
                  }}
                >
                  إلغاء المنحة
                </button>
              </div>
            )}

            {actionKind && (
              <form
                className="auth-form"
                onSubmit={(e) => void submitDetailAction(e)}
              >
                {cmd.error && (
                  <div className="alert alert-danger" role="alert">
                    {cmd.error}
                  </div>
                )}
                <fieldset disabled={cmd.busy || cmd.pending !== null}>
                  {actionKind === "extend" && (
                    <div className="field">
                      <label htmlFor="grant-extend-to">
                        تاريخ الانتهاء الجديد
                      </label>
                      <input
                        id="grant-extend-to"
                        type="datetime-local"
                        dir="ltr"
                        value={extendTo}
                        required
                        onChange={(e) => setExtendTo(e.target.value)}
                      />
                    </div>
                  )}
                  <div className="field">
                    <label htmlFor="grant-action-reason">السبب (إلزامي)</label>
                    <textarea
                      id="grant-action-reason"
                      rows={2}
                      value={actionReason}
                      required
                      onChange={(e) => setActionReason(e.target.value)}
                    />
                  </div>
                </fieldset>
                <button
                  type="submit"
                  className={
                    actionKind === "revoke"
                      ? "btn btn-danger"
                      : "btn btn-primary"
                  }
                  disabled={cmd.busy || (!cmd.pending && !actionReason.trim())}
                >
                  {cmd.pending ? "إعادة إرسال الطلب" : "تأكيد الإجراء"}
                </button>
              </form>
            )}
          </div>
        )}
      </Dialog>
    </section>
  );
}
