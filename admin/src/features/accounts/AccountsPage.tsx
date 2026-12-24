import { useCallback, useEffect, useState, type FormEvent } from "react";
import { Link } from "react-router-dom";
import { hasAdminPermission } from "../../app/nav";
import {
  DataTable,
  PageState,
  StatusPill,
  type StatusTone,
} from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  searchAdminAccounts,
  type AccountStatus,
  type AdminAccountRow,
} from "./accountsApi";

const ROLE_LABELS: Record<string, string> = {
  CLIENT: "عميلة",
  MAKEUP_ARTIST: "ميك أب آرتست",
  BEAUTY_CENTER: "مركز تجميل",
  MODEL: "موديل",
};

const STATUS_META: Record<AccountStatus, { label: string; tone: StatusTone }> = {
  ACTIVE: { label: "نشط", tone: "success" },
  RESTRICTED: { label: "مقيّد", tone: "warning" },
  SUSPENDED: { label: "موقوف", tone: "danger" },
  DELETION_PENDING: { label: "بانتظار الحذف", tone: "warning" },
  DELETED: { label: "محذوف", tone: "neutral" },
};

export function AccountsPage() {
  const { adminMe } = useAdminAuth();
  const allowed = hasAdminPermission(adminMe, "ACCOUNT_RESTRICT");
  const [query, setQuery] = useState("");
  const [role, setRole] = useState("");
  const [status, setStatus] = useState("");
  const [applied, setApplied] = useState({ query: "", role: "", status: "" });
  const [rows, setRows] = useState<AdminAccountRow[] | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [refreshTick, setRefreshTick] = useState(0);

  const reload = useCallback(() => {
    setLoadError(false);
    setRows(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    searchAdminAccounts(applied)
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
  }, [allowed, applied, refreshTick]);

  function onSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setRows(null);
    setLoadError(false);
    setApplied({ query: query.trim(), role, status });
  }

  if (!allowed) return <PageState status="forbidden" />;

  return (
    <section className="operations-page" dir="rtl">
      <h1>الحسابات</h1>
      <p className="intro">
        البحث في الحسابات بالاسم أو المعرّف أو المنطقة مع إخفاء أرقام الهواتف
        افتراضيًا.
      </p>

      <form className="operations-filters" onSubmit={onSubmit}>
        <div className="field">
          <label htmlFor="accounts-query">بحث (الاسم، المعرّف، المنطقة)</label>
          <input
            id="accounts-query"
            type="search"
            value={query}
            placeholder="مثال: سارة أو UUID..."
            onChange={(e) => setQuery(e.target.value)}
          />
        </div>
        <div className="field">
          <label htmlFor="accounts-role">الدور</label>
          <select
            id="accounts-role"
            value={role}
            onChange={(e) => setRole(e.target.value)}
          >
            <option value="">جميع الأدوار</option>
            <option value="CLIENT">عميلة</option>
            <option value="MAKEUP_ARTIST">ميك أب آرتست</option>
            <option value="BEAUTY_CENTER">مركز تجميل</option>
            <option value="MODEL">موديل</option>
          </select>
        </div>
        <div className="field">
          <label htmlFor="accounts-status">الحالة</label>
          <select
            id="accounts-status"
            value={status}
            onChange={(e) => setStatus(e.target.value)}
          >
            <option value="">جميع الحالات</option>
            <option value="ACTIVE">نشط</option>
            <option value="RESTRICTED">مقيّد</option>
            <option value="SUSPENDED">موقوف</option>
            <option value="DELETION_PENDING">بانتظار الحذف</option>
          </select>
        </div>
        <button type="submit" className="btn btn-primary btn-sm">
          بحث
        </button>
      </form>

      <PageState
        status={loadError ? "error" : rows === null ? "loading" : "ready"}
        onRetry={reload}
      >
        <DataTable
          caption="دليل الحسابات"
          rows={rows ?? []}
          rowKey={(row) => row.id}
          emptyMessage="لا توجد حسابات مطابقة لمعايير البحث."
          columns={[
            {
              key: "name",
              header: "الاسم",
              sortValue: (row) => row.display_name ?? "",
              render: (row) => (
                <div>
                  <div>{row.display_name ?? "بدون اسم"}</div>
                  <code dir="ltr" className="status-pill-code">
                    {row.id}
                  </code>
                </div>
              ),
            },
            {
              key: "phone",
              header: "الهاتف (محجوب)",
              render: (row) => (
                <span dir="ltr">
                  {row.masked_phone ?? "—"} {row.phone_verified ? "✓" : ""}
                </span>
              ),
            },
            {
              key: "roles",
              header: "الأدوار",
              render: (row) =>
                row.roles.map((r) => ROLE_LABELS[r] ?? r).join("، ") || "—",
            },
            {
              key: "status",
              header: "الحالة",
              sortValue: (row) => row.account_status,
              render: (row) => {
                const meta = STATUS_META[row.account_status] ?? {
                  label: row.account_status,
                  tone: "neutral" as StatusTone,
                };
                return (
                  <StatusPill
                    label={meta.label}
                    enumCode={row.account_status}
                    tone={meta.tone}
                  />
                );
              },
            },
            {
              key: "actions",
              header: "التفاصيل",
              render: (row) => (
                <Link
                  className="btn btn-ghost btn-sm"
                  to={`/accounts/${row.id}`}
                >
                  عرض الحساب 360
                </Link>
              ),
            },
          ]}
        />
      </PageState>
    </section>
  );
}
