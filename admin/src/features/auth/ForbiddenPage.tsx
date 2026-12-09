import { useAdminAuth } from "./useAdminAuth";

export function ForbiddenPage() {
  const { forbiddenRequestId, signOut } = useAdminAuth();

  return (
    <div className="auth-page" dir="rtl">
      <main className="auth-card">
        <header className="auth-header">
          <span className="status-code" dir="ltr">
            403
          </span>
          <h1>غير مصرح بالوصول</h1>
          <p className="intro">
            لا يملك هذا الحساب صلاحية نشطة للوصول إلى لوحة الإدارة. إذا كنتِ
            تعتقدين أن هذا خطأ، تواصلي مع مسؤول المنصة مع تزويده برقم المرجع أدناه.
          </p>
        </header>

        {forbiddenRequestId && (
          <p className="request-ref">
            رقم المرجع: <code dir="ltr">{forbiddenRequestId}</code>
          </p>
        )}

        <div className="auth-actions">
          <button
            type="button"
            className="btn btn-primary"
            onClick={() => void signOut()}
          >
            تسجيل الخروج
          </button>
        </div>
      </main>
    </div>
  );
}
