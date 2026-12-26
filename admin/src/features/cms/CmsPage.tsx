import { useCallback, useEffect, useMemo, useState, type FormEvent } from "react";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "../../design/components";
import { makeAdminCommand, useAdminCommand } from "../../lib/opsCommand";
import { useAdminFeatureFlag } from "../../lib/p1Flags";
import {
  loadCmsScheduleReviews,
  type CmsScheduleReviewRow,
} from "../../lib/p1Reads";
import { useAdminAuth } from "../auth/useAdminAuth";
import { useCurrentAdminUserId } from "../auth/useCurrentAdminUserId";
import "../audit-health/operations.css";
import {
  loadAdminAreas,
  type AdminAreaRow,
} from "../reference-data/referenceDataApi";
import {
  loadAdminEditorial,
  loadLicensedPortfolioItems,
  type AdminEditorialRow,
  type CmsItemType,
  type CmsPlacement,
  type EditorialItemInput,
  type LicensedPortfolioItem,
} from "./cmsApi";
import { CmsSchedulingPanel } from "./CmsSchedulingPanel";

const PLACEMENT_LABELS: Record<CmsPlacement, string> = {
  HOME_HERO: "الواجهة الرئيسية (Hero)",
  HOME_BANNER: "بانر الرئيسية",
  COLLECTION: "مجموعة مختارة",
};

export function CmsPage({
  cmsSchedulingEnabled,
  envName,
}: {
  cmsSchedulingEnabled?: boolean;
  envName?: string;
}) {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "CMS_PUBLISH");
  const schedulingFlag = useAdminFeatureFlag(
    "cms_scheduling",
    cmsSchedulingEnabled,
    envName,
  );
  const currentAdminId = useCurrentAdminUserId();
  const [selectedReviewCollectionId, setSelectedReviewCollectionId] =
    useState("");
  const [pendingScheduleReviewId, setPendingScheduleReviewId] = useState("");
  const [scheduleReviews, setScheduleReviews] = useState<
    CmsScheduleReviewRow[]
  >([]);

  const [rows, setRows] = useState<AdminEditorialRow[] | null>(null);
  const [licensed, setLicensed] = useState<LicensedPortfolioItem[]>([]);
  const [areas, setAreas] = useState<AdminAreaRow[]>([]);
  const [loadError, setLoadError] = useState(false);
  const [placementFilter, setPlacementFilter] = useState<"" | CmsPlacement>("");
  const [statusFilter, setStatusFilter] = useState("");
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  // Editor state
  const [editorOpen, setEditorOpen] = useState(false);
  const [editing, setEditing] = useState<AdminEditorialRow | null>(null);
  const [title, setTitle] = useState("");
  const [subtitle, setSubtitle] = useState("");
  const [placement, setPlacement] = useState<CmsPlacement>("HOME_HERO");
  const [coverPortfolioId, setCoverPortfolioId] = useState("");
  const [coverMediaId, setCoverMediaId] = useState("");
  const [areaScope, setAreaScope] = useState<string[]>([]);
  const [sort, setSort] = useState(0);
  const [items, setItems] = useState<EditorialItemInput[]>([]);
  const [newItemType, setNewItemType] = useState<CmsItemType>("BRAND");
  const [newItemId, setNewItemId] = useState("");

  // Publish / Archive / Toggle dialog
  const [actionTarget, setActionTarget] = useState<{
    kind: "publish" | "archive" | "toggle";
    row: AdminEditorialRow;
  } | null>(null);
  const [rightsVerified, setRightsVerified] = useState(false);
  const [reasonText, setReasonText] = useState("");

  const cmd = useAdminCommand();

  const reload = useCallback(() => {
    setLoadError(false);
    setRows(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    Promise.all([
      loadAdminEditorial(),
      loadLicensedPortfolioItems().catch(() => []),
      loadAdminAreas().catch(() => []),
      schedulingFlag.enabled
        ? loadCmsScheduleReviews().catch(() => [])
        : Promise.resolve([]),
    ])
      .then(([editorial, lic, areaList, reviews]) => {
        if (!active) return;
        setRows(editorial);
        setLicensed(lic);
        setAreas(areaList);
        setScheduleReviews(reviews);
        setLoadError(false);
      })
      .catch(() => {
        if (!active) return;
        setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [allowed, refreshTick, schedulingFlag.enabled]);

  const filtered = useMemo(() => {
    if (!rows) return [];
    return rows.filter((row) => {
      if (placementFilter && row.placement !== placementFilter) return false;
      if (statusFilter && row.status !== statusFilter) return false;
      return true;
    });
  }, [rows, placementFilter, statusFilter]);

  function openEditor(row?: AdminEditorialRow) {
    setNotice("");
    cmd.reset();
    if (row) {
      setEditing(row);
      setTitle(row.title);
      setSubtitle(row.subtitle ?? "");
      setPlacement(row.placement);
      setCoverPortfolioId(row.cover_portfolio_item_id ?? "");
      setCoverMediaId(row.cover_media_id ?? "");
      setAreaScope(row.area_scope ?? []);
      setSort(row.sort);
      setItems(row.items ?? []);
    } else {
      setEditing(null);
      setTitle("");
      setSubtitle("");
      setPlacement("HOME_HERO");
      setCoverPortfolioId("");
      setCoverMediaId("");
      setAreaScope([]);
      setSort(0);
      setItems([]);
    }
    setNewItemId("");
    setEditorOpen(true);
  }

  function closeAll() {
    if (cmd.busy) return;
    setEditorOpen(false);
    setActionTarget(null);
    setRightsVerified(false);
    setReasonText("");
    cmd.reset();
  }

  function addItem() {
    const id = newItemId.trim();
    if (!id) return;
    setItems((prev) => [
      ...prev,
      { item_type: newItemType, item_id: id, sort: prev.length },
    ]);
    setNewItemId("");
  }

  async function saveDraft(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!title.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.upsertEditorial",
        aggregate_id: editing?.id ?? null,
        expected_version: editing?.version ?? null,
        payload: {
          title: title.trim(),
          subtitle: subtitle.trim() ? subtitle.trim() : null,
          placement,
          cover_media_id: coverPortfolioId ? null : coverMediaId.trim() || null,
          cover_portfolio_item_id: coverPortfolioId || null,
          area_scope: areaScope,
          items,
          sort,
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم حفظ مسودة المحتوى التحريري.");
    closeAll();
    reload();
  }

  async function submitAction(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!actionTarget || !reasonText.trim()) return;
    const { kind, row } = actionTarget;
    let request = cmd.pending;
    if (!request) {
      if (kind === "publish") {
        request = makeAdminCommand({
          command: "admin.publishEditorial",
          aggregate_id: row.id,
          expected_version: row.version,
          payload: {
            rights_verified: rightsVerified,
            reason_text: reasonText.trim(),
          },
        });
      } else if (kind === "archive") {
        request = makeAdminCommand({
          command: "admin.archiveEditorial",
          aggregate_id: row.id,
          expected_version: row.version,
          payload: { reason_text: reasonText.trim() },
        });
      } else {
        request = makeAdminCommand({
          command: "admin.upsertEditorial",
          aggregate_id: row.id,
          expected_version: row.version,
          payload: {
            visible: !row.visible,
            reason_text: reasonText.trim(),
          },
        });
      }
    }
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice(
      kind === "publish"
        ? "تم نشر العنصر وسيظهر في الرئيسية بعد التحديث."
        : kind === "archive"
          ? "تمت أرشفة العنصر."
          : "تم تحديث حالة الظهور.",
    );
    closeAll();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  const selectedCoverLabel = coverPortfolioId
    ? licensed.find((item) => item.id === coverPortfolioId)?.title ??
      "صورة مرخّصة مختارة"
    : coverMediaId.trim()
      ? "وسائط منصة"
      : "بدون غلاف محدد";

  return (
    <section className="operations-page" dir="rtl">
      <h1>CMS</h1>
      <p className="intro">
        إدارة محتوى الصفحة الرئيسية والمجموعات الأساسية مع التحقق من حقوق الصور
        ومعاينة RTL ثابتة لتطبيق Android.
      </p>

      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}

      <div className="operations-filters">
        <div className="field">
          <label htmlFor="cms-placement">الموضع</label>
          <select
            id="cms-placement"
            value={placementFilter}
            onChange={(e) =>
              setPlacementFilter(e.target.value as "" | CmsPlacement)
            }
          >
            <option value="">الكل</option>
            <option value="HOME_HERO">الواجهة الرئيسية</option>
            <option value="HOME_BANNER">بانر الرئيسية</option>
            <option value="COLLECTION">مجموعة مختارة</option>
          </select>
        </div>
        <div className="field">
          <label htmlFor="cms-status">الحالة</label>
          <select
            id="cms-status"
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
          >
            <option value="">الكل</option>
            <option value="DRAFT">مسودة</option>
            <option value="PUBLISHED">منشور</option>
            <option value="ARCHIVED">مؤرشف</option>
          </select>
        </div>
        <button
          type="button"
          className="btn btn-primary btn-sm"
          onClick={() => openEditor()}
        >
          إنشاء محتوى جديد
        </button>
      </div>

      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption="قائمة عناصر المحتوى التحريري"
          rows={filtered}
          rowKey={(row) => row.id}
          emptyMessage="لا توجد عناصر محتوى بعد."
          columns={[
            {
              key: "title",
              header: "العنوان",
              render: (row) => (
                <div>
                  <div>{row.title}</div>
                  {row.subtitle && (
                    <span className="scope-indicator">{row.subtitle}</span>
                  )}
                </div>
              ),
            },
            {
              key: "placement",
              header: "الموضع",
              render: (row) => PLACEMENT_LABELS[row.placement] ?? row.placement,
            },
            {
              key: "status",
              header: "الحالة والحقوق",
              render: (row) => (
                <StatusPill
                  label={row.status}
                  enumCode={
                    row.rights_verified ? "RIGHTS_VERIFIED" : "RIGHTS_PENDING"
                  }
                  tone={row.status === "PUBLISHED" ? "success" : "warning"}
                />
              ),
            },
            {
              key: "sort",
              header: "الترتيب / الظهور",
              sortValue: (row) => row.sort,
              render: (row) => `${row.sort} · ${row.visible ? "ظاهر" : "مخفي"}`,
            },
            {
              key: "actions",
              header: "الإجراءات",
              render: (row) => (
                <div className="auth-actions">
                  {row.status === "DRAFT" && (
                    <button
                      type="button"
                      className="btn btn-ghost btn-sm"
                      onClick={() => openEditor(row)}
                    >
                      تعديل
                    </button>
                  )}
                  {row.status !== "PUBLISHED" && (
                    <button
                      type="button"
                      className="btn btn-primary btn-sm"
                      onClick={() => {
                        setNotice("");
                        cmd.reset();
                        setRightsVerified(false);
                        setReasonText("");
                        setActionTarget({ kind: "publish", row });
                      }}
                    >
                      نشر
                    </button>
                  )}
                  {row.status === "PUBLISHED" && (
                    <button
                      type="button"
                      className="btn btn-ghost btn-sm"
                      onClick={() => {
                        setNotice("");
                        cmd.reset();
                        setReasonText("");
                        setActionTarget({ kind: "toggle", row });
                      }}
                    >
                      {row.visible ? "إخفاء" : "إظهار"}
                    </button>
                  )}
                  {row.status !== "ARCHIVED" && (
                    <button
                      type="button"
                      className="btn btn-danger btn-sm"
                      onClick={() => {
                        setNotice("");
                        cmd.reset();
                        setReasonText("");
                        setActionTarget({ kind: "archive", row });
                      }}
                    >
                      أرشفة
                    </button>
                  )}
                </div>
              ),
            },
          ]}
        />
      </PageState>

      <div className="operations-filters">
        {schedulingFlag.enabled && (
          <>
            <div className="field">
              <label htmlFor="cms-schedule-collection">
                معرّف المجموعة للجدولة
              </label>
              <input
                id="cms-schedule-collection"
                dir="ltr"
                value={selectedReviewCollectionId}
                placeholder="UUID"
                onChange={(e) => setSelectedReviewCollectionId(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="cms-schedule-review">
                معرّف المراجعة للاعتماد الثاني
              </label>
              <input
                id="cms-schedule-review"
                dir="ltr"
                value={pendingScheduleReviewId}
                placeholder="UUID"
                onChange={(e) => setPendingScheduleReviewId(e.target.value)}
              />
            </div>
          </>
        )}
      </div>

      <CmsSchedulingPanel
        enabled={schedulingFlag.enabled}
        currentAdminId={currentAdminId}
        authorId={
          scheduleReviews.find((r) => r.id === pendingScheduleReviewId.trim())
            ?.submitted_by ?? ""
        }
        onSubmitForReview={(scheduledAt) => {
          const collectionId = selectedReviewCollectionId.trim();
          if (!collectionId) return;
          void cmd
            .execute(
              makeAdminCommand({
                command: "admin.cmsSubmitReview",
                aggregate_id: collectionId,
                expected_version: null,
                payload: {
                  scheduled_publish_at: new Date(scheduledAt).toISOString(),
                  reason_text: "إرسال للمراجعة الثانية وجدولة النشر",
                },
              }),
            )
            .then((res) => {
              if (res?.entity_id) {
                setPendingScheduleReviewId(res.entity_id);
                setNotice(`تم إنشاء مراجعة الجدولة (${res.entity_id}).`);
              }
            });
        }}
        onApproveSchedule={() => {
          const reviewId = pendingScheduleReviewId.trim();
          if (!reviewId) return;
          void cmd
            .execute(
              makeAdminCommand({
                command: "admin.cmsApproveSchedule",
                aggregate_id: reviewId,
                expected_version: null,
                payload: {
                  reason_text: "اعتماد المحرر الثاني وجدولة النشر",
                },
              }),
            )
            .then((res) => {
              if (res) setNotice(`تم اعتماد الجدولة (${reviewId}).`);
            });
        }}
      />

      <Dialog
        open={editorOpen}
        title={editing ? "تعديل مسودة المحتوى" : "إنشاء محتوى تحريري جديد"}
        description="لا يتضمن إصدار P0 جدولة زمنية أو مراجعات متعددة المراحل."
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
              <label htmlFor="cms-title">العنوان</label>
              <input
                id="cms-title"
                value={title}
                maxLength={160}
                required
                onChange={(e) => setTitle(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="cms-subtitle">الوصف المختصر</label>
              <input
                id="cms-subtitle"
                value={subtitle}
                maxLength={400}
                onChange={(e) => setSubtitle(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="cms-editor-placement">الموضع</label>
              <select
                id="cms-editor-placement"
                value={placement}
                onChange={(e) => setPlacement(e.target.value as CmsPlacement)}
              >
                <option value="HOME_HERO">الواجهة الرئيسية (HOME_HERO)</option>
                <option value="HOME_BANNER">بانر الرئيسية (HOME_BANNER)</option>
                <option value="COLLECTION">مجموعة مختارة (COLLECTION)</option>
              </select>
            </div>
            <div className="field">
              <label htmlFor="cms-sort">ترتيب العرض</label>
              <input
                id="cms-sort"
                type="number"
                min={0}
                value={sort}
                onChange={(e) => setSort(Number(e.target.value) || 0)}
              />
            </div>
            <div className="field">
              <label htmlFor="cms-cover-portfolio">
                غلاف من أعمال مرخّصة للبراندات
              </label>
              <select
                id="cms-cover-portfolio"
                value={coverPortfolioId}
                onChange={(e) => setCoverPortfolioId(e.target.value)}
              >
                <option value="">بدون</option>
                {licensed.map((item) => (
                  <option key={item.id} value={item.id}>
                    {item.title}
                  </option>
                ))}
              </select>
            </div>
            {!coverPortfolioId && (
              <div className="field">
                <label htmlFor="cms-cover-media">
                  أو معرّف وسائط منصة (UUID)
                </label>
                <input
                  id="cms-cover-media"
                  dir="ltr"
                  value={coverMediaId}
                  onChange={(e) => setCoverMediaId(e.target.value)}
                  placeholder="UUID"
                />
              </div>
            )}

            {areas.length > 0 && (
              <div className="field">
                <label>نطاق المناطق (اختياري)</label>
                <div className="checkbox-list">
                  {areas.slice(0, 40).map((area) => (
                    <label key={area.id} className="checkbox-item">
                      <input
                        type="checkbox"
                        checked={areaScope.includes(area.id)}
                        onChange={(e) =>
                          setAreaScope((prev) =>
                            e.target.checked
                              ? [...prev, area.id]
                              : prev.filter((id) => id !== area.id),
                          )
                        }
                      />
                      {area.name_ar}
                    </label>
                  ))}
                </div>
              </div>
            )}

            <div className="field">
              <label>عناصر المجموعة ({items.length})</label>
              <div className="auth-actions">
                <select
                  aria-label="نوع العنصر"
                  value={newItemType}
                  onChange={(e) => setNewItemType(e.target.value as CmsItemType)}
                >
                  <option value="BRAND">براند</option>
                  <option value="PORTFOLIO_ITEM">عمل بورتفوليو</option>
                  <option value="CATEGORY">تصنيف</option>
                  <option value="PLATFORM_MEDIA">وسائط منصة</option>
                </select>
                <input
                  dir="ltr"
                  aria-label="معرّف العنصر"
                  value={newItemId}
                  placeholder="UUID"
                  onChange={(e) => setNewItemId(e.target.value)}
                />
                <button
                  type="button"
                  className="btn btn-ghost btn-sm"
                  onClick={addItem}
                >
                  إضافة
                </button>
              </div>
            </div>
          </fieldset>

          <aside className="mobile-preview" aria-label="معاينة Android RTL">
            <span className="mobile-preview-badge">
              معاينة RTL · {PLACEMENT_LABELS[placement]}
            </span>
            <div className="mobile-preview-cover">
              <span className="scope-indicator">{selectedCoverLabel}</span>
              <strong>{title || "عنوان البطاقة الرئيسية"}</strong>
              <span>{subtitle || "وصف مختصر يظهر للمستخدمات"}</span>
            </div>
            <span className="scope-indicator">
              العناصر: {items.length} · المناطق:{" "}
              {areaScope.length === 0 ? "جميع المناطق" : areaScope.length}
            </span>
          </aside>

          <div className="auth-actions">
            <button
              type="submit"
              className="btn btn-primary"
              disabled={cmd.busy || (!cmd.pending && !title.trim())}
            >
              {cmd.pending ? "إعادة إرسال الحفظ" : "حفظ المسودة"}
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
          actionTarget?.kind === "publish"
            ? "نشر المحتوى"
            : actionTarget?.kind === "archive"
              ? "أرشفة المحتوى"
              : "تغيير ظهور المحتوى"
        }
        description={actionTarget?.row.title}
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
              {actionTarget.kind === "publish" && (
                <label className="checkbox-item">
                  <input
                    type="checkbox"
                    checked={rightsVerified}
                    onChange={(e) => setRightsVerified(e.target.checked)}
                  />
                  أؤكد التحقق من حقوق نشر الغلاف والعناصر (rights_verified)
                </label>
              )}
              <div className="field">
                <label htmlFor="cms-reason">سبب الإجراء (إلزامي)</label>
                <textarea
                  id="cms-reason"
                  rows={3}
                  value={reasonText}
                  onChange={(e) => setReasonText(e.target.value)}
                />
              </div>
            </fieldset>
            <div className="auth-actions">
              <button
                type="submit"
                className={
                  actionTarget.kind === "archive"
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
    </section>
  );
}
