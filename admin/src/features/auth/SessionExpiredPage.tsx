import { Link } from "react-router-dom";

export function SessionExpiredPage() {
  return (
    <div className="auth-page" dir="rtl">
      <main className="auth-card">
        <header className="auth-header">
          <h1>انتهت الجلسة</h1>
          <p className="intro">
            تم إنهاء الجلسة تلقائيًا بعد فترة عدم نشاط حفاظًا على أمان لوحة الإدارة.
            يرجى تسجيل الدخول مجددًا وإتمام التحقق الثنائي للمتابعة.
          </p>
        </header>

        <div className="auth-actions">
          <Link className="btn btn-primary" to="/login">
            تسجيل الدخول مجددًا
          </Link>
        </div>
      </main>
    </div>
  );
}
