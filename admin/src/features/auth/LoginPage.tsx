import { useState, type FormEvent } from "react";
import { Navigate, useLocation } from "react-router-dom";
import { useAdminAuth } from "./useAdminAuth";
import type { AdminLoginErrorCode } from "./types";

function loginErrorMessage(code: AdminLoginErrorCode): string {
  switch (code) {
    case "INVALID_CREDENTIALS":
      return "بيانات الدخول غير صحيحة. تأكدي من البريد الإلكتروني وكلمة المرور.";
    case "RATE_LIMITED":
      return "تم تقييد محاولات الدخول مؤقتًا لكثرة المحاولات. يرجى الانتظار قبل إعادة المحاولة.";
    case "NETWORK_ERROR":
      return "تعذّر الاتصال بالخادم. تحققي من اتصال الشبكة وحاولي مجددًا.";
    case "UNKNOWN":
      return "حدث خطأ غير متوقع أثناء تسجيل الدخول. حاولي مرة أخرى.";
  }
}

export function LoginPage() {
  const { status, signIn } = useAdminAuth();
  const location = useLocation();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [errorCode, setErrorCode] = useState<AdminLoginErrorCode | null>(null);

  if (status === "authorized") {
    const target =
      typeof (location.state as { from?: unknown } | null)?.from === "string"
        ? (location.state as { from: string }).from
        : "/";
    return <Navigate to={target} replace />;
  }
  if (status === "needs_mfa_enroll" || status === "needs_mfa_challenge") {
    return <Navigate to="/mfa" replace />;
  }
  if (status === "forbidden") {
    return <Navigate to="/403" replace />;
  }

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (submitting || !email.trim() || !password) return;
    setSubmitting(true);
    setErrorCode(null);
    const result = await signIn(email, password);
    setSubmitting(false);
    if (!result.ok) {
      setErrorCode(result.error);
    }
  }

  const isLockedOut = errorCode === "RATE_LIMITED";

  return (
    <div className="auth-page" dir="rtl">
      <main className="auth-card">
        <header className="auth-header">
          <span className="auth-wordmark" lang="en" dir="ltr">
            BEAUTY STUDIO
          </span>
          <h1>دخول لوحة الإدارة الداخلية</h1>
          <p className="intro">
            الوصول مقتصر على الموظفين المصرح لهم مع التحقق الثنائي الإلزامي (TOTP).
          </p>
        </header>

        {errorCode && (
          <div className="alert alert-danger" role="alert">
            {loginErrorMessage(errorCode)}
          </div>
        )}

        <form className="auth-form" onSubmit={handleSubmit} noValidate>
          <div className="field">
            <label htmlFor="admin-email">البريد الإلكتروني</label>
            <input
              id="admin-email"
              name="email"
              type="email"
              dir="ltr"
              autoComplete="username"
              required
              disabled={submitting || isLockedOut}
              value={email}
              onChange={(e) => {
                setEmail(e.target.value);
                if (errorCode) setErrorCode(null);
              }}
            />
          </div>

          <div className="field">
            <label htmlFor="admin-password">كلمة المرور</label>
            <input
              id="admin-password"
              name="password"
              type="password"
              dir="ltr"
              autoComplete="current-password"
              required
              disabled={submitting || isLockedOut}
              value={password}
              onChange={(e) => {
                setPassword(e.target.value);
                if (errorCode) setErrorCode(null);
              }}
            />
          </div>

          <button
            type="submit"
            className="btn btn-primary"
            disabled={submitting || isLockedOut || !email.trim() || !password}
          >
            {submitting ? "جاري التحقق..." : "متابعة إلى التحقق الثنائي"}
          </button>
        </form>
      </main>
    </div>
  );
}
