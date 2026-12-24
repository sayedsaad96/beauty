import { useCallback, useEffect, useState, type FormEvent } from "react";
import { Link, useParams } from "react-router-dom";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  Dialog,
  PageState,
  ReasonPicker,
  StatusPill,
  type StatusTone,
} from "../../design/components";
import {
  makeAdminCommand,
  parseNextAction,
  useAdminCommand,
} from "../../lib/opsCommand";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadAdminAccountDetail,
  type AdminAccountDetail,
  type AdminAccountRestriction,
  type RestrictionScope,
} from "./accountsApi";

type AccountTab =
  | "overview"
  | "brands"
  | "model"
  | "activity"
  | "moderation"
  | "audit";

const TABS: { id: AccountTab; label: string }[] = [
  { id: "overview", label: "نظرة عامة والقيود" },
  { id: "brands", label: "البراندات" },
  { id: "model", label: "الموديل" },
  { id: "activity", label: "الحجوزات والتعاون" },
  { id: "moderation", label: "سجل الإشراف" },
  { id: "audit", label: "سجل التدقيق" },
];

const RESTRICTION_SCOPES: { value: RestrictionScope; label: string }[] = [
  { value: "BOOKING_CREATE", label: "تقييد إنشاء الحجوزات" },
  { value: "MODEL_DIRECTORY", label: "تقييد دليل الموديلز" },
  { value: "CASTING_PUBLISH", label: "تقييد نشر الـ Castings" },
  { value: "CONTENT_PUBLISH", label: "تقييد نشر المحتوى" },
  { value: "COLLAB_CONFIRM", label: "تقييد تأكيد التعاون" },
  { value: "ACCOUNT", label: "إيقاف الحساب بالكامل" },
];

const RESTRICT_REASONS = [
  { code: "SAFETY_RISK", label: "مخاطرة على السلامة" },
  { code: "POLICY_VIOLATION", label: "مخالفة السياسات" },
  { code: "SPAM_ABUSE", label: "إساءة استخدام أو إزعاج" },
  { code: "FRAUD_SUSPICION", label: "اشتباه احتيال" },
];

const UNRESTRICT_REASONS = [
  { code: "APPEAL_REVERSED", label: "قبول الاستئناف" },
  { code: "REVIEW_CLEARED", label: "انتهاء المراجعة وتوضيح الموقف" },
  { code: "ADMIN_CORRECTION", label: "تصحيح إداري" },
];

const REVEAL_REASONS = [
  { code: "SAFETY_INVESTIGATION", label: "تحقيق سلامة" },
  { code: "DISPUTE_REVIEW", label: "مراجعة نزاع" },
  { code: "LEGAL_REQUEST", label: "طلب قانوني" },
];

interface RevealedPhoneState {
  value: string;
  expiresAtMs: number;
}

function isRestrictionActive(r: AdminAccountRestriction): boolean {
  if (!r.ends_at) return true;
  return new Date(r.ends_at).getTime() > Date.now();
}

export function Account360Page() {
  const { accountId } = useParams<{ accountId: string }>();
  const { adminMe } = useAdminAuth();
  const canRestrict = hasAdminPermission(adminMe, "ACCOUNT_RESTRICT");
  const canReveal = hasAdminPermission(adminMe, "SENSITIVE_REVEAL");

  const [detail, setDetail] = useState<AdminAccountDetail | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [activeTab, setActiveTab] = useState<AccountTab>("overview");
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  // Restrict dialog
  const [restrictOpen, setRestrictOpen] = useState(false);
  const [scope, setScope] = useState<RestrictionScope>("CONTENT_PUBLISH");
  const [endsAt, setEndsAt] = useState("");
  const [reasonCode, setReasonCode] = useState("");
  const [reasonNote, setReasonNote] = useState("");

  // Unrestrict dialog
  const [liftTarget, setLiftTarget] = useState<AdminAccountRestriction | null>(
    null,
  );

  // Sensitive reveal
  const [revealOpen, setRevealOpen] = useState(false);
  const [revealed, setRevealed] = useState<RevealedPhoneState | null>(null);
  const [secondsLeft, setSecondsLeft] = useState(0);

  const cmd = useAdminCommand();

  const reload = useCallback(() => {
    setLoadError(false);
    setDetail(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!canRestrict || !accountId) return;
    let active = true;
    loadAdminAccountDetail(accountId)
      .then((data) => {
        if (!active) return;
        setDetail(data);
        setLoadError(false);
      })
      .catch(() => {
        if (!active) return;
        setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [canRestrict, accountId, refreshTick]);

  useEffect(() => {
    if (!revealed) return;
    const tick = () => {
      const remaining = Math.max(
        0,
        Math.ceil((revealed.expiresAtMs - Date.now()) / 1000),
      );
      setSecondsLeft(remaining);
      if (remaining === 0) setRevealed(null);
    };
    tick();
    const timer = window.setInterval(tick, 1000);
    return () => window.clearInterval(timer);
  }, [revealed]);

  function closeDialogs() {
    if (cmd.busy) return;
    setRestrictOpen(false);
    setLiftTarget(null);
    setRevealOpen(false);
    setReasonCode("");
    setReasonNote("");
    setEndsAt("");
    cmd.reset();
  }

  async function submitRestrict(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!detail || !reasonCode || !reasonNote.trim()) return;
    const isoEndsAt = endsAt
      ? new Date(endsAt).toISOString().replace(/\.\d{3}Z$/, "Z")
      : null;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.restrictAccount",
        aggregate_id: detail.account.id,
        expected_version: detail.account.version,
        payload: {
          scope,
          reason_code: reasonCode,
          reason_text: reasonNote.trim(),
          ends_at: isoEndsAt,
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم تطبيق القيد وتسجيله في سجل التدقيق.");
    closeDialogs();
    reload();
  }

  async function submitUnrestrict(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!detail || !liftTarget || !reasonCode || !reasonNote.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.unrestrictAccount",
        aggregate_id: detail.account.id,
        expected_version: detail.account.version,
        payload: {
          restriction_id: liftTarget.id,
          reason_code: reasonCode,
          reason_text: reasonNote.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم رفع القيد وإشعار صاحبة الحساب.");
    closeDialogs();
    reload();
  }

  async function submitReveal(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!detail || !canReveal || !reasonCode || !reasonNote.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.revealSensitive",
        aggregate_id: detail.account.id,
        expected_version: null,
        payload: {
          kind: "ACCOUNT_PHONE",
          reason_code: reasonCode,
          reason_text: reasonNote.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    const parsed = parseNextAction<{ value?: string; expires_at?: string }>(
      result.next_action,
    );
    if (parsed?.value && parsed?.expires_at) {
      setRevealed({
        value: parsed.value,
        expiresAtMs: new Date(parsed.expires_at).getTime(),
      });
    }
    setNotice("تم كشف رقم الهاتف بشكل مؤقت ومُسجّل في سجل التدقيق.");
    closeDialogs();
  }

  if (!canRestrict) return <PageState status="forbidden" />;

  const account = detail?.account;

  return (
    <section className="operations-page" dir="rtl">
      <div className="auth-actions" style={{ marginBottom: "0.75rem" }}>
        <Link className="btn btn-ghost btn-sm" to="/accounts">
          العودة إلى دليل الحسابات
        </Link>
      </div>
      <h1>ملف الحساب 360</h1>
      <p className="intro">
        عرض شامل للقراءة فقط مع إجراءات التقييد والرفع المُدقّقة (بدون انتحال
        هوية أو تعديل حجوزات أو مدفوعات).
      </p>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <PageState
        status={loadError ? "error" : detail === null ? "loading" : "ready"}
        onRetry={reload}
      >
        {detail && account && (
          <>
            <article className="stat-card" style={{ marginBlock: "1rem" }}>
              <dl className="detail-dl">
                <div>
                  <dt>الاسم</dt>
                  <dd>{account.display_name ?? "بدون اسم"}</dd>
                </div>
                <div>
                  <dt>المعرّف</dt>
                  <dd>
                    <code dir="ltr">{account.id}</code>
                  </dd>
                </div>
                <div>
                  <dt>الحالة</dt>
                  <dd>
                    <StatusPill
                      label={account.account_status}
                      enumCode={account.account_status}
                      tone={
                        account.account_status === "ACTIVE"
                          ? "success"
                          : account.account_status === "SUSPENDED"
                            ? "danger"
                            : "warning"
                      }
                    />
                  </dd>
                </div>
                <div>
                  <dt>رقم الهاتف</dt>
                  <dd dir="ltr">
                    {revealed ? (
                      <span>
                        {revealed.value} (ينتهي خلال {secondsLeft} ثانية)
                      </span>
                    ) : (
                      <span>{account.masked_phone ?? "—"}</span>
                    )}
                  </dd>
                </div>
              </dl>
              <div className="auth-actions">
                <button
                  type="button"
                  className="btn btn-danger btn-sm"
                  onClick={() => {
                    setNotice("");
                    cmd.reset();
                    setReasonCode("");
                    setReasonNote("");
                    setRestrictOpen(true);
                  }}
                >
                  تقييد أو إيقاف الحساب
                </button>
                {canReveal && (
                  <button
                    type="button"
                    className="btn btn-ghost btn-sm"
                    onClick={() => {
                      setNotice("");
                      cmd.reset();
                      setReasonCode("");
                      setReasonNote("");
                      setRevealOpen(true);
                    }}
                  >
                    كشف الرقم (مُدقّق)
                  </button>
                )}
              </div>
              <p className="scope-indicator">
                مسار الاستئناف متاح لصاحبة الحساب من داخل التطبيق عند أي قرار
                تقييد أو إيقاف.
              </p>
            </article>

            <div className="tabs-bar" role="tablist" aria-label="أقسام الحساب">
              {TABS.map((tab) => (
                <button
                  key={tab.id}
                  type="button"
                  role="tab"
                  aria-selected={activeTab === tab.id}
                  className="tab-btn"
                  onClick={() => setActiveTab(tab.id)}
                >
                  {tab.label}
                </button>
              ))}
            </div>

            {activeTab === "overview" && (
              <div className="section-block">
                <h2>القيود المسجّلة</h2>
                <DataTable
                  caption="قيود الحساب"
                  rows={detail.restrictions}
                  rowKey={(r) => r.id}
                  emptyMessage="لا توجد قيود مسجلة على هذا الحساب."
                  columns={[
                    {
                      key: "scope",
                      header: "النطاق",
                      render: (r) => (
                        <StatusPill label={r.scope} enumCode={r.scope} />
                      ),
                    },
                    {
                      key: "reason",
                      header: "رمز السبب",
                      render: (r) => <code dir="ltr">{r.reason_code}</code>,
                    },
                    {
                      key: "window",
                      header: "المدة",
                      render: (r) =>
                        r.ends_at
                          ? `حتى ${new Date(r.ends_at).toLocaleString("ar-EG")}`
                          : "دائم",
                    },
                    {
                      key: "actions",
                      header: "الإجراء",
                      render: (r) =>
                        isRestrictionActive(r) ? (
                          <button
                            type="button"
                            className="btn btn-ghost btn-sm"
                            onClick={() => {
                              setNotice("");
                              cmd.reset();
                              setReasonCode("");
                              setReasonNote("");
                              setLiftTarget(r);
                            }}
                          >
                            رفع القيد
                          </button>
                        ) : (
                          "منتهي"
                        ),
                    },
                  ]}
                />
              </div>
            )}

            {activeTab === "brands" && (
              <div className="section-block">
                <h2>البراندات المرتبطة</h2>
                <DataTable
                  caption="براندات الحساب"
                  rows={detail.brands}
                  rowKey={(b) => b.id}
                  emptyMessage="لا توجد براندات مرتبطة بهذا الحساب."
                  columns={[
                    {
                      key: "name",
                      header: "البراند",
                      render: (b) => b.name,
                    },
                    {
                      key: "role",
                      header: "الدور",
                      render: (b) => <code dir="ltr">{b.member_role}</code>,
                    },
                    {
                      key: "status",
                      header: "الحالة",
                      render: (b) => (
                        <StatusPill label={b.status} enumCode={b.status} />
                      ),
                    },
                    {
                      key: "trust",
                      header: "الثقة",
                      render: (b) => (
                        <StatusPill
                          label={b.trust_status}
                          enumCode={b.trust_status}
                        />
                      ),
                    },
                    {
                      key: "counts",
                      header: "الفروع والخدمات",
                      render: (b) => `${b.branches} فرع · ${b.services} خدمة`,
                    },
                    {
                      key: "grant",
                      header: "المزايا",
                      render: (b) => b.benefit_source ?? "FREE",
                    },
                  ]}
                />
              </div>
            )}

            {activeTab === "model" && (
              <div className="section-block">
                <h2>حالة الموديل (ملخص الأهلية والتحقق فقط)</h2>
                {detail.model ? (
                  <article className="stat-card">
                    <dl className="detail-dl">
                      <div>
                        <dt>حالة الملف</dt>
                        <dd>{detail.model.status}</dd>
                      </div>
                      <div>
                        <dt>الأهلية</dt>
                        <dd>{detail.model.eligibility}</dd>
                      </div>
                      <div>
                        <dt>حالة التحقق</dt>
                        <dd>{detail.model.verification_status ?? "لا يوجد"}</dd>
                      </div>
                      <div>
                        <dt>الظهور في الدليل</dt>
                        <dd>{detail.model.directory_visible ? "نعم" : "لا"}</dd>
                      </div>
                    </dl>
                  </article>
                ) : (
                  <p className="intro">هذا الحساب لا يملك ملف موديل.</p>
                )}
              </div>
            )}

            {activeTab === "activity" && (
              <div className="card-grid">
                <article className="stat-card">
                  <h2>ملخص الحجوزات (قراءة فقط)</h2>
                  <ul className="stat-list">
                    {Object.entries(detail.booking_counts).map(
                      ([state, count]) => (
                        <li key={state}>
                          <span>{state}</span>
                          <span className="stat-value">{count}</span>
                        </li>
                      ),
                    )}
                  </ul>
                  {Object.keys(detail.booking_counts).length === 0 && (
                    <p className="intro">لا توجد حجوزات.</p>
                  )}
                </article>
                <article className="stat-card">
                  <h2>ملخص التعاون (قراءة فقط)</h2>
                  <ul className="stat-list">
                    {Object.entries(detail.collaboration_counts).map(
                      ([state, count]) => (
                        <li key={state}>
                          <span>{state}</span>
                          <span className="stat-value">{count}</span>
                        </li>
                      ),
                    )}
                  </ul>
                  {Object.keys(detail.collaboration_counts).length === 0 && (
                    <p className="intro">لا توجد اتفاقيات تعاون.</p>
                  )}
                </article>
              </div>
            )}

            {activeTab === "moderation" && (
              <div className="section-block">
                <h2>سجل حالات الإشراف</h2>
                <DataTable
                  caption="حالات الإشراف"
                  rows={detail.moderation}
                  rowKey={(m) => m.id}
                  emptyMessage="لا توجد حالات إشراف مرتبطة."
                  columns={[
                    {
                      key: "code",
                      header: "رمز الحالة",
                      render: (m) => <code dir="ltr">{m.case_code}</code>,
                    },
                    {
                      key: "category",
                      header: "التصنيف",
                      render: (m) => m.category,
                    },
                    {
                      key: "severity",
                      header: "الخطورة",
                      render: (m) => {
                        const tone: StatusTone =
                          m.severity === "CRITICAL" || m.severity === "HIGH"
                            ? "danger"
                            : "warning";
                        return (
                          <StatusPill
                            label={m.severity}
                            enumCode={m.severity}
                            tone={tone}
                          />
                        );
                      },
                    },
                    {
                      key: "decision",
                      header: "القرار",
                      render: (m) => m.decision_code ?? m.case_status,
                    },
                  ]}
                />
              </div>
            )}

            {activeTab === "audit" && (
              <div className="section-block">
                <h2>سجل التدقيق</h2>
                <DataTable
                  caption="تدقيق الحساب"
                  rows={detail.audit}
                  rowKey={(a) => a.id}
                  emptyMessage="لا توجد أحداث تدقيق."
                  columns={[
                    {
                      key: "action",
                      header: "الإجراء",
                      render: (a) => <code dir="ltr">{a.action_code}</code>,
                    },
                    {
                      key: "reason",
                      header: "رمز السبب",
                      render: (a) => (
                        <code dir="ltr">{a.reason_code ?? "—"}</code>
                      ),
                    },
                    {
                      key: "created_at",
                      header: "التاريخ",
                      render: (a) => (
                        <time dateTime={a.created_at}>
                          {new Date(a.created_at).toLocaleString("ar-EG")}
                        </time>
                      ),
                    },
                  ]}
                />
              </div>
            )}
          </>
        )}
      </PageState>

      <Dialog
        open={restrictOpen}
        title="تقييد أو إيقاف الحساب"
        description="يتطلب هذا الإجراء تحققًا ثنائيًا حديثًا وسببًا واضحًا يُسجل في التدقيق."
        onClose={closeDialogs}
      >
        <form className="auth-form" onSubmit={(e) => void submitRestrict(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <div className="field">
              <label htmlFor="restrict-scope">نطاق التقييد</label>
              <select
                id="restrict-scope"
                value={scope}
                onChange={(e) => setScope(e.target.value as RestrictionScope)}
              >
                {RESTRICTION_SCOPES.map((item) => (
                  <option key={item.value} value={item.value}>
                    {item.label} ({item.value})
                  </option>
                ))}
              </select>
            </div>
            <div className="field">
              <label htmlFor="restrict-ends-at">
                تاريخ الانتهاء (اتركيه فارغًا لقيد دائم)
              </label>
              <input
                id="restrict-ends-at"
                type="datetime-local"
                dir="ltr"
                value={endsAt}
                onChange={(e) => setEndsAt(e.target.value)}
              />
            </div>
            <ReasonPicker
              options={RESTRICT_REASONS}
              reasonCode={reasonCode}
              reasonNote={reasonNote}
              onReasonCodeChange={setReasonCode}
              onReasonNoteChange={setReasonNote}
            />
          </fieldset>
          <div className="auth-actions">
            <button
              type="submit"
              className="btn btn-danger"
              disabled={
                cmd.busy ||
                (!cmd.pending && (!reasonCode || reasonNote.trim().length < 3))
              }
            >
              {cmd.pending ? "إعادة إرسال الطلب" : "تأكيد التقييد"}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={cmd.busy}
              onClick={closeDialogs}
            >
              إلغاء
            </button>
          </div>
        </form>
      </Dialog>

      <Dialog
        open={liftTarget !== null}
        title="رفع القيد"
        description={`رفع قيد ${liftTarget?.scope ?? ""} مع إشعار صاحبة الحساب.`}
        onClose={closeDialogs}
      >
        <form className="auth-form" onSubmit={(e) => void submitUnrestrict(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <ReasonPicker
              options={UNRESTRICT_REASONS}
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
                (!cmd.pending && (!reasonCode || reasonNote.trim().length < 3))
              }
            >
              {cmd.pending ? "إعادة إرسال الطلب" : "تأكيد رفع القيد"}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={cmd.busy}
              onClick={closeDialogs}
            >
              إلغاء
            </button>
          </div>
        </form>
      </Dialog>

      <Dialog
        open={revealOpen}
        title="كشف رقم الهاتف (مُدقّق)"
        description="سيُعرض الرقم لمدة 60 ثانية فقط ويُحفظ سبب الكشف في سجل التدقيق."
        onClose={closeDialogs}
      >
        <form className="auth-form" onSubmit={(e) => void submitReveal(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <ReasonPicker
              options={REVEAL_REASONS}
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
                (!cmd.pending && (!reasonCode || reasonNote.trim().length < 3))
              }
            >
              {cmd.pending ? "إعادة إرسال الطلب" : "كشف مؤقت"}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={cmd.busy}
              onClick={closeDialogs}
            >
              إلغاء
            </button>
          </div>
        </form>
      </Dialog>
    </section>
  );
}
