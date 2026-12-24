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
  loadAdminCategories,
  type AdminCategoryRow,
} from "./referenceDataApi";

export function CategoriesPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "CMS_PUBLISH");

  const [rows, setRows] = useState<AdminCategoryRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  const [open, setOpen] = useState(false);
  const [editing, setEditing] = useState<AdminCategoryRow | null>(null);
  const [slug, setSlug] = useState("");
  const [nameAr, setNameAr] = useState("");
  const [iconKey, setIconKey] = useState("");
  const [sort, setSort] = useState(0);
  const [isActive, setIsActive] = useState(true);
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
    loadAdminCategories()
      .then((data) => {
        if (!active) return;
        setRows(data);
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

  function openForm(row?: AdminCategoryRow) {
    setNotice("");
    cmd.reset();
    if (row) {
      setEditing(row);
      setSlug(row.slug);
      setNameAr(row.name_ar);
      setIconKey(row.icon_key);
      setSort(row.sort);
      setIsActive(row.is_active);
    } else {
      setEditing(null);
      setSlug("");
      setNameAr("");
      setIconKey("");
      setSort(0);
      setIsActive(true);
    }
    setReasonText("");
    setOpen(true);
  }

  function close() {
    if (cmd.busy) return;
    setOpen(false);
    cmd.reset();
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!slug.trim() || !nameAr.trim() || !iconKey.trim() || !reasonText.trim())
      return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.manageCategories",
        aggregate_id: editing?.id ?? null,
        expected_version: editing?.version ?? null,
        payload: {
          slug: slug.trim(),
          name_ar: nameAr.trim(),
          icon_key: iconKey.trim(),
          sort,
          is_active: isActive,
          reason_text: reasonText.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم حفظ التصنيف وتحديث ترتيبه.");
    close();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section className="operations-page" dir="rtl">
      <h1>التصنيفات</h1>
      <p className="intro">إدارة تصنيفات الخدمات وترتيبها وحالة ظهورها.</p>
      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}
      <div className="auth-actions" style={{ marginBlock: "1rem" }}>
        <button
          type="button"
          className="btn btn-primary btn-sm"
          onClick={() => openForm()}
        >
          إضافة تصنيف
        </button>
      </div>
      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption="قائمة التصنيفات"
          rows={rows ?? []}
          rowKey={(row) => row.id}
          emptyMessage="لا توجد تصنيفات."
          columns={[
            { key: "name", header: "الاسم", render: (row) => row.name_ar },
            {
              key: "slug",
              header: "المعرّف النصي",
              render: (row) => <code dir="ltr">{row.slug}</code>,
            },
            {
              key: "sort",
              header: "الترتيب",
              sortValue: (row) => row.sort,
              render: (row) => row.sort,
            },
            {
              key: "status",
              header: "الحالة",
              render: (row) => (
                <StatusPill
                  label={row.is_active ? "نشط" : "معطّل"}
                  enumCode={row.is_active ? "ACTIVE" : "INACTIVE"}
                  tone={row.is_active ? "success" : "neutral"}
                />
              ),
            },
            {
              key: "actions",
              header: "الإجراء",
              render: (row) => (
                <button
                  type="button"
                  className="btn btn-ghost btn-sm"
                  onClick={() => openForm(row)}
                >
                  تعديل
                </button>
              ),
            },
          ]}
        />
      </PageState>

      <Dialog
        open={open}
        title={editing ? "تعديل تصنيف" : "إضافة تصنيف جديد"}
        onClose={close}
      >
        <form className="auth-form" onSubmit={(e) => void submit(e)}>
          {cmd.error && (
            <div className="alert alert-danger" role="alert">
              {cmd.error}
            </div>
          )}
          <fieldset disabled={cmd.busy || cmd.pending !== null}>
            <div className="field">
              <label htmlFor="cat-name">الاسم بالعربية</label>
              <input
                id="cat-name"
                value={nameAr}
                required
                onChange={(e) => setNameAr(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="cat-slug">المعرّف النصي (slug)</label>
              <input
                id="cat-slug"
                dir="ltr"
                value={slug}
                required
                onChange={(e) => setSlug(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="cat-icon">مفتاح الأيقونة (icon_key)</label>
              <input
                id="cat-icon"
                dir="ltr"
                value={iconKey}
                required
                onChange={(e) => setIconKey(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="cat-sort">الترتيب</label>
              <input
                id="cat-sort"
                type="number"
                min={0}
                value={sort}
                onChange={(e) => setSort(Number(e.target.value) || 0)}
              />
            </div>
            <label className="checkbox-item">
              <input
                type="checkbox"
                checked={isActive}
                onChange={(e) => setIsActive(e.target.checked)}
              />
              نشط وظاهر للمستخدمات
            </label>
            <div className="field">
              <label htmlFor="cat-reason">سبب التعديل (إلزامي)</label>
              <textarea
                id="cat-reason"
                rows={2}
                value={reasonText}
                required
                onChange={(e) => setReasonText(e.target.value)}
              />
            </div>
          </fieldset>
          <div className="auth-actions">
            <button type="submit" className="btn btn-primary" disabled={cmd.busy}>
              {cmd.pending ? "إعادة إرسال الطلب" : "حفظ"}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={cmd.busy}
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
