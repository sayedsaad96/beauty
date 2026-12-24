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
import { loadAdminAreas, type AdminAreaRow } from "./referenceDataApi";

const LEVEL_LABELS: Record<AdminAreaRow["level"], string> = {
  GOVERNORATE: "محافظة",
  CITY: "مدينة",
  DISTRICT: "حي / منطقة",
};

export function AreasPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "CMS_PUBLISH");

  const [rows, setRows] = useState<AdminAreaRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);
  const [notice, setNotice] = useState("");

  const [open, setOpen] = useState(false);
  const [editing, setEditing] = useState<AdminAreaRow | null>(null);
  const [level, setLevel] = useState<AdminAreaRow["level"]>("DISTRICT");
  const [parentId, setParentId] = useState("");
  const [nameAr, setNameAr] = useState("");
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
    loadAdminAreas()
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

  function openForm(row?: AdminAreaRow) {
    setNotice("");
    cmd.reset();
    if (row) {
      setEditing(row);
      setLevel(row.level);
      setParentId(row.parent_id ?? "");
      setNameAr(row.name_ar);
      setSort(row.sort);
      setIsActive(row.is_active);
    } else {
      setEditing(null);
      setLevel("DISTRICT");
      setParentId("");
      setNameAr("");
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
    if (!nameAr.trim() || !reasonText.trim()) return;
    const request =
      cmd.pending ??
      makeAdminCommand({
        command: "admin.manageAreas",
        aggregate_id: editing?.id ?? null,
        expected_version: editing?.version ?? null,
        payload: {
          level,
          parent_id: level === "GOVERNORATE" ? null : parentId.trim() || null,
          name_ar: nameAr.trim(),
          sort,
          is_active: isActive,
          reason_text: reasonText.trim(),
        },
      });
    const result = await cmd.execute(request);
    if (!result) return;
    setNotice("تم حفظ بيانات المنطقة.");
    close();
    reload();
  }

  if (!allowed) return <PageState status="forbidden" />;

  const parentCandidates = (rows ?? []).filter((r) =>
    level === "CITY"
      ? r.level === "GOVERNORATE"
      : level === "DISTRICT"
        ? r.level === "CITY"
        : false,
  );

  return (
    <section className="operations-page" dir="rtl">
      <h1>المناطق</h1>
      <p className="intro">
        إدارة المحافظات والمدن والأحياء (إضافة، إعادة تسمية، تفعيل أو تعطيل).
      </p>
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
          إضافة منطقة
        </button>
      </div>
      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption="قائمة المناطق"
          rows={rows ?? []}
          rowKey={(row) => row.id}
          emptyMessage="لا توجد مناطق."
          columns={[
            { key: "name", header: "الاسم", render: (row) => row.name_ar },
            {
              key: "level",
              header: "المستوى",
              render: (row) => LEVEL_LABELS[row.level] ?? row.level,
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
        title={editing ? "تعديل منطقة" : "إضافة منطقة جديدة"}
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
              <label htmlFor="area-level">المستوى</label>
              <select
                id="area-level"
                value={level}
                onChange={(e) =>
                  setLevel(e.target.value as AdminAreaRow["level"])
                }
              >
                <option value="GOVERNORATE">محافظة</option>
                <option value="CITY">مدينة</option>
                <option value="DISTRICT">حي / منطقة</option>
              </select>
            </div>
            {level !== "GOVERNORATE" && (
              <div className="field">
                <label htmlFor="area-parent">المنطقة الأب</label>
                <select
                  id="area-parent"
                  value={parentId}
                  onChange={(e) => setParentId(e.target.value)}
                >
                  <option value="">اختاري...</option>
                  {parentCandidates.map((item) => (
                    <option key={item.id} value={item.id}>
                      {item.name_ar}
                    </option>
                  ))}
                </select>
              </div>
            )}
            <div className="field">
              <label htmlFor="area-name">الاسم بالعربية</label>
              <input
                id="area-name"
                value={nameAr}
                required
                onChange={(e) => setNameAr(e.target.value)}
              />
            </div>
            <div className="field">
              <label htmlFor="area-sort">الترتيب</label>
              <input
                id="area-sort"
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
              نشط
            </label>
            <div className="field">
              <label htmlFor="area-reason">سبب التعديل (إلزامي)</label>
              <textarea
                id="area-reason"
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
