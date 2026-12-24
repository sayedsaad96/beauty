import { useCallback, useEffect, useState, type FormEvent } from "react";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { makeAdminCommand, useAdminCommand } from "../../lib/opsCommand";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadBenefitBundleImpact,
  loadBenefitBundles,
  loadPricingPlans,
  type AdminBenefitBundleRow,
  type AdminPricingPlanRow,
  type BundleCode,
  type BundleImpactPreview,
  type InsightsLevel,
} from "./plansApi";

export function PlansPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "GRANTS_MANAGE");

  const [plans, setPlans] = useState<AdminPricingPlanRow[] | null>(null);
  const [bundles, setBundles] = useState<AdminBenefitBundleRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  // Draft editor
  const [draftOpen, setDraftOpen] = useState(false);
  const [editing, setEditing] = useState<AdminBenefitBundleRow | null>(null);
  const [code, setCode] = useState<BundleCode>("PRO");
  const [portfolioMax, setPortfolioMax] = useState(20);
  const [branchesMax, setBranchesMax] = useState(3);
  const [managersMax, setManagersMax] = useState(5);
  const [castingsMax, setCastingsMax] = useState(10);
  const [insightsLevel, setInsightsLevel] =
    useState<InsightsLevel>("EXTENDED_90D");
  const [reasonText, setReasonText] = useState("");

  // Approve / Retire
  const [actionTarget, setActionTarget] = useState<{
    kind: "approve" | "retire";
    row: AdminBenefitBundleRow;
  } | null>(null);
  const [applyToPlan, setApplyToPlan] = useState(true);
  const [approvalRef, setApprovalRef] = useState("");

  // Impact preview
  const [impact, setImpact] = useState<BundleImpactPreview | null>(null);
  const [impactError, setImpactError] = useState(false);

  const cmd = useAdminCommand();

  const reload = useCallback(() => {
    setLoadError(false);
    setPlans(null);
    setBundles(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    Promise.all([loadPricingPlans(), loadBenefitBundles()])
      .then(([p, b]) => {
        if (!active) return;
        setPlans(p);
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

  function openDraft(row?: AdminBenefitBundleRow) {
    setNotice("");
    cmd.reset();
    if (row) {
      setEditing(row);
      setCode(row.code);
      setPortfolioMax(row.limits.portfolio_published_max);
      setBranchesMax(row.limits.branches_max);
      setManagersMax(row.limits.managers_max);
      setCastingsMax(row.limits.castings_published_per_month);
      setInsightsLevel(row.limits.insights_level);
    } else {
      setEditing(null);
      setCode("PRO");
      setPortfolioMax(20);
      setBranchesMax(3);
      setManagersMax(5);
      setCastingsMax(10);
      setInsightsLevel("EXTENDED_90D");
    }
    setReasonText("");
    setDraftOpen(true);
  }

  async function openImpact(row: AdminBenefitBundleRow) {
    setImpact(null);
    setImpactError(false);
    try {
      const result = await loadBenefitBundleImpact(row.id);
      setImpact(result);
    } catch {
      setImpactError(true);
    }
  }

  function closeAll() {
    if (cmd.busy) return;
    setDraftOpen(false);
    setActionTarget(null);
    setImpact(null);
    setImpactError(false);
    setReasonText("");
    setApprovalRef("");
    cmd.reset();
  }

  async function saveDraft(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!reasonText.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.upsertBenefitBundleDraft",
        aggregate_id: editing?.id ?? null,
        expected_version: editing?.revision ?? null,
        payload: {
          code,
          limits: {
            portfolio_published_max: portfolioMax,
            branches_max: branchesMax,
            managers_max: managersMax,
            castings_published_per_month: castingsMax,
            insights_level: insightsLevel,
          },
          reason_text: reasonText.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم حفظ مسودة حزمة المزايا بنجاح.");
    closeAll();
    reload();
  }

  async function submitAction(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!actionTarget || !reasonText.trim()) return;
    const { kind, row } = actionTarget;
    const request =
      cmd.pending ??
      (kind === "approve"
        ? makeAdminCommand({
            command: "admin.approveBenefitBundle",
            aggregate_id: row.id,
            expected_version: row.revision,
            payload: {
              apply_to_plan: applyToPlan,
              ...(approvalRef.trim()
                ? { approval_ref: approvalRef.trim() }
                : {}),
              reason_text: reasonText.trim(),
            },
          })
        : makeAdminCommand({
            command: "admin.retireBenefitBundle",
            aggregate_id: row.id,
            expected_version: row.revision,
            payload: { reason_text: reasonText.trim() },
          }));
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice(
      kind === "approve"
        ? "تم اعتماد الحزمة كإصدار غير قابل للتعديل."
        : "تم إيقاف الإصدار مع احتفاظ المنح القائمة بمزاياها المثبتة.",
    );
    closeAll();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section className="operations-page" dir="rtl">
      <h1>الخطط والمزايا</h1>
      <p className="intro">
        إدارة إصدارات حزم المزايا المرتبطة بالخطط (الأسعار التجارية المعروضة في
        الوثائق فرضيات غير نهائية وليست قابلة للتحرير هنا).
      </p>

      <div className="alert alert-danger" role="note">
        <strong>الفوترة معطّلة (Billing OFF)</strong> — لا توجد مدفوعات رقمية أو
        اشتراكات مدفوعة مفعّلة في إصدار V1.
      </div>

      <article className="stat-card" style={{ marginBlock: "1rem" }}>
        <div className="field">
          <label htmlFor="trial-duration-disabled">
            مدة الفترة التجريبية (OD-13)
          </label>
          <input
            id="trial-duration-disabled"
            value="معطّل حتى قرار OD-13"
            disabled
            readOnly
          />
        </div>
        <span className="scope-indicator">
          فرضية تسعيرية غير نهائية: لا يمكن تعديل أو تفعيل أسعار نهائية من هذه
          الشاشة.
        </span>
      </article>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <div className="auth-actions" style={{ marginBlock: "1rem" }}>
        <button
          type="button"
          className="btn btn-primary btn-sm"
          onClick={() => openDraft()}
        >
          إنشاء مسودة إصدار جديد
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
            : plans === null || bundles === null
              ? "loading"
              : "ready"
        }
        onRetry={reload}
      >
        <div className="section-block">
          <h2>الخطط المرتبطة</h2>
          <DataTable
            caption="خطط التسعير"
            rows={plans ?? []}
            rowKey={(p) => p.id}
            emptyMessage="لا توجد خطط."
            columns={[
              {
                key: "code",
                header: "الخطة",
                render: (p) => <code dir="ltr">{p.code}</code>,
              },
              {
                key: "bundle",
                header: "الإصدار المرتبط",
                render: (p) =>
                  p.bundle_version
                    ? `v${p.bundle_version} (${p.bundle_status ?? ""})`
                    : "غير مرتبط",
              },
              {
                key: "billing",
                header: "حالة الفوترة",
                render: (p) => (
                  <StatusPill
                    label={p.billing_enabled ? "مفعّلة" : "معطّلة"}
                    enumCode={p.billing_enabled ? "ON" : "BILLING_OFF"}
                    tone={p.billing_enabled ? "warning" : "neutral"}
                  />
                ),
              },
            ]}
          />
        </div>

        <div className="section-block">
          <h2>إصدارات حزم المزايا</h2>
          <DataTable
            caption="حزم المزايا"
            rows={bundles ?? []}
            rowKey={(b) => b.id}
            emptyMessage="لا توجد حزم مزايا."
            columns={[
              {
                key: "version",
                header: "الحزمة والإصدار",
                render: (b) => `${b.code} v${b.version} (rev ${b.revision})`,
              },
              {
                key: "status",
                header: "الحالة",
                render: (b) => (
                  <StatusPill
                    label={b.status}
                    enumCode={b.status}
                    tone={
                      b.status === "APPROVED"
                        ? "success"
                        : b.status === "DRAFT"
                          ? "warning"
                          : "neutral"
                    }
                  />
                ),
              },
              {
                key: "limits",
                header: "الحدود",
                render: (b) =>
                  `أعمال: ${b.limits.portfolio_published_max} · فروع: ${b.limits.branches_max} · مديرون: ${b.limits.managers_max} · Castings/شهر: ${b.limits.castings_published_per_month} · ${b.limits.insights_level}`,
              },
              {
                key: "actions",
                header: "الإجراءات",
                render: (b) => (
                  <div className="auth-actions">
                    <button
                      type="button"
                      className="btn btn-ghost btn-sm"
                      onClick={() => void openImpact(b)}
                    >
                      معاينة الأثر
                    </button>
                    {b.status === "DRAFT" && (
                      <>
                        <button
                          type="button"
                          className="btn btn-ghost btn-sm"
                          onClick={() => openDraft(b)}
                        >
                          تعديل المسودة
                        </button>
                        <button
                          type="button"
                          className="btn btn-primary btn-sm"
                          onClick={() => {
                            setNotice("");
                            setReasonText("");
                            setApprovalRef("");
                            setApplyToPlan(true);
                            cmd.reset();
                            setActionTarget({ kind: "approve", row: b });
                          }}
                        >
                          اعتماد
                        </button>
                      </>
                    )}
                    {b.status !== "RETIRED" && (
                      <button
                        type="button"
                        className="btn btn-danger btn-sm"
                        onClick={() => {
                          setNotice("");
                          setReasonText("");
                          cmd.reset();
                          setActionTarget({ kind: "retire", row: b });
                        }}
                      >
                        إيقاف
                      </button>
                    )}
                  </div>
                ),
              },
            ]}
          />
        </div>
      </PageState>

      <Dialog
        open={draftOpen}
        title={
          editing
            ? `تعديل مسودة ${editing.code} v${editing.version}`
            : "إنشاء مسودة حزمة مزايا"
        }
        description="المفاتيح الخمسة ثابتة؛ التعديل متاح للمسودات فقط."
        onClose={closeAll}
      >
        <form className="auth-form" onSubmit={(e) => void saveDraft(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <div className="field">
              <label htmlFor="bundle-code">رمز الحزمة</label>
              <select
                id="bundle-code"
                value={code}
                disabled={editing !== null}
                onChange={(e) => setCode(e.target.value as BundleCode)}
              >
                <option value="FREE">FREE</option>
                <option value="PRO">PRO</option>
              </select>
            </div>
            <div className="field">
              <label htmlFor="lim-portfolio">حد الأعمال المنشورة</label>
              <input
                id="lim-portfolio"
                type="number"
                min={0}
                value={portfolioMax}
                onChange={(e) => setPortfolioMax(Number(e.target.value) || 0)}
              />
            </div>
            <div className="field">
              <label htmlFor="lim-branches">حد الفروع</label>
              <input
                id="lim-branches"
                type="number"
                min={0}
                value={branchesMax}
                onChange={(e) => setBranchesMax(Number(e.target.value) || 0)}
              />
            </div>
            <div className="field">
              <label htmlFor="lim-managers">حد المديرين</label>
              <input
                id="lim-managers"
                type="number"
                min={0}
                value={managersMax}
                onChange={(e) => setManagersMax(Number(e.target.value) || 0)}
              />
            </div>
            <div className="field">
              <label htmlFor="lim-castings">حد Castings شهريًا</label>
              <input
                id="lim-castings"
                type="number"
                min={0}
                value={castingsMax}
                onChange={(e) => setCastingsMax(Number(e.target.value) || 0)}
              />
            </div>
            <div className="field">
              <label htmlFor="lim-insights">مستوى التحليلات</label>
              <select
                id="lim-insights"
                value={insightsLevel}
                onChange={(e) =>
                  setInsightsLevel(e.target.value as InsightsLevel)
                }
              >
                <option value="BASIC">BASIC (30 يومًا)</option>
                <option value="EXTENDED_90D">EXTENDED_90D (90 يومًا)</option>
              </select>
            </div>
            <div className="field">
              <label htmlFor="bundle-reason">سبب التعديل (إلزامي)</label>
              <textarea
                id="bundle-reason"
                rows={2}
                value={reasonText}
                required
                onChange={(e) => setReasonText(e.target.value)}
              />
            </div>
          </fieldset>
          <div className="auth-actions">
            <button
              type="submit"
              className="btn btn-primary"
              disabled={cmd.busy || (!cmd.pending && !reasonText.trim())}
            >
              {cmd.pending ? "إعادة إرسال الطلب" : "حفظ المسودة"}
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
        open={actionTarget !== null}
        title={
          actionTarget?.kind === "approve"
            ? `اعتماد ${actionTarget.row.code} v${actionTarget.row.version}`
            : `إيقاف ${actionTarget?.row.code ?? ""} v${actionTarget?.row.version ?? ""}`
        }
        description={
          actionTarget?.kind === "approve"
            ? "بعد الاعتماد يصبح الإصدار غير قابل للتعديل. اعتماد PRO يتطلب مرجع OD-11 مسجلًا."
            : "المنح القائمة تحتفظ بنسختها المثبتة دون حذف."
        }
        onClose={closeAll}
      >
        {actionTarget && (
          <form className="auth-form" onSubmit={(e) => void submitAction(e)}>
            {cmd.error && (
              <div className="alert alert-danger" role="alert">
                {cmd.error}
              </div>
            )}
            <fieldset disabled={cmd.busy || cmd.pending !== null}>
              {actionTarget.kind === "approve" && (
                <>
                  <label className="checkbox-item">
                    <input
                      type="checkbox"
                      checked={applyToPlan}
                      onChange={(e) => setApplyToPlan(e.target.checked)}
                    />
                    ربط الإصدار مباشرةً بالخطة النشطة
                  </label>
                  <div className="field">
                    <label htmlFor="bundle-approval-ref">
                      مرجع موافقة OD-11 (إلزامي لحزمة PRO)
                    </label>
                    <input
                      id="bundle-approval-ref"
                      value={approvalRef}
                      onChange={(e) => setApprovalRef(e.target.value)}
                    />
                  </div>
                </>
              )}
              <div className="field">
                <label htmlFor="bundle-action-reason">السبب (إلزامي)</label>
                <textarea
                  id="bundle-action-reason"
                  rows={2}
                  value={reasonText}
                  required
                  onChange={(e) => setReasonText(e.target.value)}
                />
              </div>
            </fieldset>
            <div className="auth-actions">
              <button
                type="submit"
                className={
                  actionTarget.kind === "retire"
                    ? "btn btn-danger"
                    : "btn btn-primary"
                }
                disabled={cmd.busy || (!cmd.pending && !reasonText.trim())}
              >
                {cmd.pending ? "إعادة إرسال الطلب" : "تأكيد"}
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
        )}
      </Dialog>

      <Dialog
        open={impactError || impact !== null}
        title="معاينة أثر حدود الحزمة"
        description="لا تُحذف بيانات البراندات الحالية التي تتجاوز الحدود الجديدة."
        onClose={closeAll}
      >
        {impactError && (
          <div className="alert alert-danger" role="alert">
            تعذّر حساب الأثر حاليًا.
          </div>
        )}
        {impact && (
          <div className="section-block" style={{ marginBlock: 0 }}>
            <p>
              إجمالي البراندات التي تتجاوز أي حد:{" "}
              <strong>{impact.brands_above_any_limit}</strong>
            </p>
            <ul className="stat-list">
              {Object.entries(impact.over_limit_counts).map(([key, count]) => (
                <li key={key}>
                  <code dir="ltr">{key}</code>
                  <span className="stat-value">{count}</span>
                </li>
              ))}
            </ul>
            <button type="button" className="btn btn-ghost" onClick={closeAll}>
              إغلاق
            </button>
          </div>
        )}
      </Dialog>
    </section>
  );
}
