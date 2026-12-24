import { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { PageState } from "../../design/components";
import { hasAdminPermission } from "../../app/nav";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadOwnerOverview,
  type AdminOverviewSnapshot,
} from "./overviewApi";

const ROLE_LABELS: Record<string, string> = {
  CLIENT: "العميلات",
  MAKEUP_ARTIST: "ميك أب آرتست",
  BEAUTY_CENTER: "مراكز التجميل",
  MODEL: "الموديلز",
};

const SEVERITY_LABELS: Record<string, string> = {
  CRITICAL: "حرج",
  HIGH: "عالٍ",
  MEDIUM: "متوسط",
  NORMAL: "عادي",
  LOW: "منخفض",
};

const BRAND_STATUS_LABELS: Record<string, string> = {
  DRAFT: "مسودة",
  PUBLISHED: "منشور",
  PAUSED: "متوقف مؤقتًا",
  RESTRICTED: "مقيّد",
};

const ELIGIBILITY_LABELS: Record<string, string> = {
  ELIGIBLE: "مؤهلة",
  PENDING_POLICY: "بانتظار السياسة (OD-01)",
  PENDING_AGE_CHECK: "بانتظار التحقق من العمر",
  INELIGIBLE: "غير مؤهلة",
  BLOCKED: "محظورة",
};

const TRUST_SAFETY_LINKS = [
  { to: "/safety/reports", label: "البلاغات", permission: "MODERATION_DECIDE" as const },
  {
    to: "/safety/first-casting",
    label: "مراجعة أول Casting",
    permission: "CASTING_REVIEW" as const,
  },
  { to: "/safety/brand-trust", label: "ثقة البراندات", permission: "MODERATION_DECIDE" as const },
  { to: "/safety/disputes", label: "النزاعات", permission: "MODERATION_DECIDE" as const },
  { to: "/safety/appeals", label: "الاستئنافات", permission: "MODERATION_DECIDE" as const },
  { to: "/safety/recovery", label: "استرداد الملكية", permission: "RECOVERY_REVIEW" as const },
  { to: "/system/audit", label: "سجل التدقيق", permission: "AUDIT_READ" as const },
];

function RecordRows({
  data,
  labels,
  emptyText = "لا توجد سجلات",
}: {
  data: Record<string, number>;
  labels?: Record<string, string>;
  emptyText?: string;
}) {
  const entries = Object.entries(data);
  if (entries.length === 0) {
    return <p className="intro">{emptyText}</p>;
  }
  return (
    <ul className="stat-list">
      {entries.map(([key, count]) => (
        <li key={key}>
          <span>{labels?.[key] ?? key}</span>
          <span className="stat-value">{count}</span>
        </li>
      ))}
    </ul>
  );
}

export function OverviewPage() {
  const { adminMe } = useAdminAuth();
  const canRead = hasAdminPermission(adminMe, "AUDIT_READ");
  const isOwner = adminMe?.role === "OWNER_SUPERADMIN";
  const [snapshot, setSnapshot] = useState<AdminOverviewSnapshot | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [bookingWindow, setBookingWindow] = useState<"7d" | "30d">("7d");
  const [refreshTick, setRefreshTick] = useState(0);

  const reload = useCallback(() => {
    setLoadError(false);
    setSnapshot(null);
    setRefreshTick((v) => v + 1);
  }, []);

  useEffect(() => {
    if (!canRead || !isOwner) return;
    let active = true;
    loadOwnerOverview()
      .then((data) => {
        if (!active) return;
        setSnapshot(data);
        setLoadError(false);
      })
      .catch(() => {
        if (!active) return;
        setLoadError(true);
      });
    return () => {
      active = false;
    };
  }, [canRead, isOwner, refreshTick]);

  if (!canRead) return <PageState status="forbidden" />;

  if (!isOwner) {
    const allowedLinks = TRUST_SAFETY_LINKS.filter((item) =>
      hasAdminPermission(adminMe, item.permission),
    );
    return (
      <section className="operations-page" dir="rtl">
        <h1>نظرة عامة</h1>
        <p className="intro">
          ملخص الوصول السريع لطوابير الثقة والسلامة المتاحة حسب صلاحياتكِ.
        </p>
        <div className="alert alert-info">
          بيانات الاختبار مستبعدة (is_test) من جميع القوائم التشغيلية. لوحة
          المؤشرات التنفيذية الكاملة متاحة للمالك الأعلى فقط.
        </div>
        <div className="card-grid">
          {allowedLinks.map((item) => (
            <article key={item.to} className="stat-card">
              <h2>{item.label}</h2>
              <Link className="btn btn-ghost btn-sm" to={item.to}>
                فتح القائمة
              </Link>
            </article>
          ))}
        </div>
      </section>
    );
  }

  const metrics = snapshot?.metrics;

  return (
    <section className="operations-page" dir="rtl">
      <h1>نظرة عامة</h1>
      <p className="intro">
        مؤشرات التشغيل الفورية عبر الأدوار والطوابير (قراءة فقط).
      </p>

      <div className="auth-actions" style={{ marginBlock: "1rem" }}>
        <button
          type="button"
          className="btn btn-ghost btn-sm"
          onClick={reload}
        >
          تحديث المؤشرات
        </button>
        {snapshot && (
          <span className="scope-indicator">
            المصدر: <code dir="ltr">v_admin_overview</code> · آخر تحديث:{" "}
            <time dateTime={snapshot.refreshed_at}>
              {new Date(snapshot.refreshed_at).toLocaleString("ar-EG")}
            </time>
          </span>
        )}
      </div>

      <div className="alert alert-info" role="note">
        تم استبعاد بيانات الاختبار (<code dir="ltr">is_test</code>) من جميع
        الأرقام المعروضة.
      </div>

      <PageState
        status={loadError ? "error" : snapshot ? "ready" : "loading"}
        onRetry={reload}
      >
        {metrics && (
          <>
            <div className="card-grid">
              <article className="stat-card">
                <h2>الحسابات حسب الدور</h2>
                {Object.keys(metrics.accounts).length === 0 ? (
                  <p className="intro">لا توجد حسابات</p>
                ) : (
                  <ul className="stat-list">
                    {Object.entries(metrics.accounts).map(([role, counts]) => (
                      <li key={role}>
                        <span>{ROLE_LABELS[role] ?? role}</span>
                        <span className="stat-value">
                          {counts.registered} مسجّل · {counts.activated} مفعّل
                        </span>
                      </li>
                    ))}
                  </ul>
                )}
                <Link className="btn btn-ghost btn-sm" to="/accounts">
                  عرض الحسابات
                </Link>
              </article>

              <article className="stat-card">
                <h2>البراندات والفروع</h2>
                <RecordRows
                  data={metrics.brands}
                  labels={BRAND_STATUS_LABELS}
                  emptyText="لا توجد براندات"
                />
                <h3>الفروع</h3>
                <RecordRows
                  data={metrics.branches}
                  emptyText="لا توجد فروع"
                />
              </article>

              <article className="stat-card">
                <h2>أهلية الموديلز</h2>
                <RecordRows
                  data={metrics.models}
                  labels={ELIGIBILITY_LABELS}
                  emptyText="لا توجد حسابات موديلز"
                />
              </article>

              <article className="stat-card">
                <h2>طلبات الحجز</h2>
                <div className="tabs-bar" role="tablist" aria-label="فترة الحجوزات">
                  <button
                    type="button"
                    role="tab"
                    aria-selected={bookingWindow === "7d"}
                    className="tab-btn"
                    onClick={() => setBookingWindow("7d")}
                  >
                    آخر 7 أيام
                  </button>
                  <button
                    type="button"
                    role="tab"
                    aria-selected={bookingWindow === "30d"}
                    className="tab-btn"
                    onClick={() => setBookingWindow("30d")}
                  >
                    آخر 30 يومًا
                  </button>
                </div>
                <RecordRows
                  data={
                    bookingWindow === "7d"
                      ? metrics.bookings_7d
                      : metrics.bookings_30d
                  }
                  emptyText="لا توجد حجوزات في هذه الفترة"
                />
              </article>

              <article className="stat-card">
                <h2>الـ Castings</h2>
                <ul className="stat-list">
                  <li>
                    <span>مفتوحة ومنشورة</span>
                    <span className="stat-value">{metrics.castings.open}</span>
                  </li>
                  <li>
                    <span>بانتظار مراجعة أولى</span>
                    <span className="stat-value">
                      {metrics.castings.first_review_pending}
                    </span>
                  </li>
                </ul>
                <Link
                  className="btn btn-ghost btn-sm"
                  to="/safety/first-casting"
                >
                  مراجعة أول Casting
                </Link>
              </article>

              <article className="stat-card">
                <h2>البلاغات المفتوحة</h2>
                <RecordRows
                  data={metrics.open_reports}
                  labels={SEVERITY_LABELS}
                  emptyText="لا توجد بلاغات مفتوحة"
                />
                <Link className="btn btn-ghost btn-sm" to="/safety/reports">
                  فتح طابور البلاغات
                </Link>
              </article>

              <article className="stat-card">
                <h2>رسائل OTP (آخر 24 ساعة)</h2>
                <ul className="stat-list">
                  <li>
                    <span>تم الإرسال</span>
                    <span className="stat-value">{metrics.otp_24h.sent}</span>
                  </li>
                  <li>
                    <span>فشل الإرسال</span>
                    <span className="stat-value">{metrics.otp_24h.failed}</span>
                  </li>
                  <li>
                    <span>تجاوز الحد</span>
                    <span className="stat-value">
                      {metrics.otp_24h.rate_limited}
                    </span>
                  </li>
                </ul>
              </article>

              <article className="stat-card">
                <h2>صندوق الصادر (Outbox)</h2>
                <ul className="stat-list">
                  <li>
                    <span>جاهز للمعالجة</span>
                    <span className="stat-value">{metrics.outbox.ready}</span>
                  </li>
                  <li>
                    <span>رسائل متوقفة (DEAD)</span>
                    <span className="stat-value">{metrics.outbox.dead}</span>
                  </li>
                  <li>
                    <span>التأخير (ثوانٍ)</span>
                    <span className="stat-value">
                      {metrics.outbox.lag_seconds}
                    </span>
                  </li>
                </ul>
                <Link className="btn btn-ghost btn-sm" to="/system/health">
                  صحة النظام
                </Link>
              </article>

              <article className="stat-card">
                <h2>منح Pro الترويجية</h2>
                <ul className="stat-list">
                  <li>
                    <span>نشطة</span>
                    <span className="stat-value">{metrics.grants.active}</span>
                  </li>
                  <li>
                    <span>تنتهي قريبًا (14 يومًا)</span>
                    <span className="stat-value">
                      {metrics.grants.expiring}
                    </span>
                  </li>
                </ul>
                <Link className="btn btn-ghost btn-sm" to="/pro-grants">
                  إدارة المنح
                </Link>
              </article>

              <article className="stat-card">
                <h2>دعوات المؤسسين</h2>
                <ul className="stat-list">
                  <li>
                    <span>صادرة</span>
                    <span className="stat-value">
                      {metrics.founder_invites.issued}
                    </span>
                  </li>
                  <li>
                    <span>مطالب بها</span>
                    <span className="stat-value">
                      {metrics.founder_invites.claimed}
                    </span>
                  </li>
                  <li>
                    <span>مفعّلة</span>
                    <span className="stat-value">
                      {metrics.founder_invites.activated}
                    </span>
                  </li>
                  <li>
                    <span>ممنوحة</span>
                    <span className="stat-value">
                      {metrics.founder_invites.granted}
                    </span>
                  </li>
                  <li>
                    <span>منتهية</span>
                    <span className="stat-value">
                      {metrics.founder_invites.expired}
                    </span>
                  </li>
                </ul>
                <Link className="btn btn-ghost btn-sm" to="/founder-invites">
                  دعوات المؤسسين
                </Link>
              </article>
            </div>
          </>
        )}
      </PageState>
    </section>
  );
}
