import { useEffect, useState, type FormEvent } from "react";
import { Navigate } from "react-router-dom";
import { useAdminAuth } from "./useAdminAuth";
import type { AdminMfaErrorCode, TotpEnrollment } from "./types";

function mfaErrorMessage(code: AdminMfaErrorCode): string {
  switch (code) {
    case "INVALID_CODE":
      return "رمز التحقق غير صحيح. تأكدي من الأرقام الستة من تطبيق المصادقة وحاولي مجددًا.";
    case "RATE_LIMITED":
      return "تم تقييد المحاولات مؤقتًا. يرجى الانتظار قبل إعادة المحاولة.";
    case "ENROLL_FAILED":
      return "تعذّر بدء إعداد التحقق الثنائي الآن. حاولي إعادة التحميل.";
    case "NETWORK_ERROR":
      return "تعذّر الاتصال بالخادم. تحققي من الشبكة وحاولي مجددًا.";
    case "UNKNOWN":
      return "حدث خطأ غير متوقع أثناء التحقق الثنائي.";
  }
}

export function MfaPage() {
  const { status, verifiedFactorId, startTotpEnrollment, verifyTotp, signOut } =
    useAdminAuth();

  const [enrollment, setEnrollment] = useState<TotpEnrollment | null>(null);
  const [enrolling, setEnrolling] = useState(false);
  const [code, setCode] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [errorCode, setErrorCode] = useState<AdminMfaErrorCode | null>(null);
  const [showLostDeviceHelp, setShowLostDeviceHelp] = useState(false);
  const [enrollmentAttempt, setEnrollmentAttempt] = useState(0);

  const isEnrollmentMode = status === "needs_mfa_enroll";

  useEffect(() => {
    if (!isEnrollmentMode) return;
    let active = true;
    Promise.resolve().then(async () => {
      if (!active) return;
      setEnrolling(true);
      const result = await startTotpEnrollment();
      if (!active) return;
      setEnrolling(false);
      if (result.ok) {
        setEnrollment(result.data);
      } else {
        setErrorCode(result.error);
      }
    });
    return () => {
      active = false;
    };
  }, [enrollmentAttempt, isEnrollmentMode, startTotpEnrollment]);

  if (status === "authorized") {
    return <Navigate to="/" replace />;
  }
  if (status === "unauthenticated") {
    return <Navigate to="/login" replace />;
  }
  if (status === "forbidden") {
    return <Navigate to="/403" replace />;
  }
  if (status === "session_expired") {
    return <Navigate to="/session-expired" replace />;
  }

  const activeFactorId = isEnrollmentMode
    ? (enrollment?.factorId ?? null)
    : verifiedFactorId;

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const cleaned = code.replace(/\D/g, "");
    if (submitting || !activeFactorId || cleaned.length !== 6) {
      setErrorCode("INVALID_CODE");
      return;
    }
    setSubmitting(true);
    setErrorCode(null);
    const result = await verifyTotp(activeFactorId, cleaned);
    setSubmitting(false);
    if (!result.ok) {
      setErrorCode(result.error);
    }
  }

  return (
    <div className="auth-page" dir="rtl">
      <main className="auth-card">
        <header className="auth-header">
          <span className="auth-wordmark" lang="en" dir="ltr">
            BEAUTY STUDIO
          </span>
          <h1>
            {isEnrollmentMode
              ? "إعداد التحقق الثنائي (TOTP)"
              : "التحقق الثنائي للجلسة (aal2)"}
          </h1>
          <p className="intro">
            {isEnrollmentMode
              ? "امسحي رمز QR عبر تطبيق المصادقة (مثل Authenticator) ثم أدخلي الرمز المكوّن من ٦ أرقام."
              : "أدخلي الرمز المكوّن من ٦ أرقام من تطبيق المصادقة للوصول إلى لوحة الإدارة."}
          </p>
        </header>

        {errorCode && (
          <div className="alert alert-danger" role="alert">
            {mfaErrorMessage(errorCode)}
          </div>
        )}

        {isEnrollmentMode && (
          <section className="mfa-enroll-box" aria-label="بيانات ربط المصادقة">
            {enrolling && <p>جاري تجهيز رمز الربط...</p>}
            {!enrolling && errorCode === "ENROLL_FAILED" && (
              <button
                className="btn btn-secondary"
                type="button"
                onClick={() => {
                  setErrorCode(null);
                  setEnrollmentAttempt((attempt) => attempt + 1);
                }}
              >
                إعادة تجهيز رمز الربط
              </button>
            )}
            {enrollment && (
              <>
                <div className="qr-frame">
                  <img
                    src={enrollment.qrCodeSvg}
                    alt="رمز QR لإعداد التحقق الثنائي"
                    width={196}
                    height={196}
                  />
                </div>
                <div className="secret-box">
                  <span className="secret-label">
                    المفتاح اليدوي الاحتياطي:
                  </span>
                  <code dir="ltr">{enrollment.secret}</code>
                </div>
              </>
            )}
          </section>
        )}

        <form className="auth-form" onSubmit={handleSubmit} noValidate>
          <div className="field">
            <label htmlFor="admin-totp">رمز التحقق (٦ أرقام)</label>
            <input
              id="admin-totp"
              name="totp"
              type="text"
              inputMode="numeric"
              autoComplete="one-time-code"
              dir="ltr"
              maxLength={6}
              disabled={submitting || !activeFactorId}
              value={code}
              onChange={(e) => {
                setCode(e.target.value.replace(/\D/g, "").slice(0, 6));
                if (errorCode) setErrorCode(null);
              }}
            />
          </div>

          <button
            type="submit"
            className="btn btn-primary"
            disabled={submitting || !activeFactorId || code.length !== 6}
          >
            {submitting ? "جاري التحقق..." : "تأكيد الرمز"}
          </button>
        </form>

        <div className="auth-actions">
          <button
            type="button"
            className="btn btn-ghost"
            onClick={() => setShowLostDeviceHelp((prev) => !prev)}
          >
            فقدتِ جهاز المصادقة؟
          </button>
          <button
            type="button"
            className="btn btn-ghost"
            onClick={() => void signOut()}
          >
            تسجيل الخروج
          </button>
        </div>

        {showLostDeviceHelp && (
          <div className="alert alert-info" role="note">
            لإعادة ضبط التحقق الثنائي بعد فقدان الجهاز، تواصلي مع المالك الأعلى
            (Owner) لتنفيذ إجراء إعادة الضبط الموثّق في سجل التدقيق عبر إدارة
            الموظفين. لا يمكن تجاوز التحقق الثنائي ذاتيًا.
          </div>
        )}
      </main>
    </div>
  );
}
