import { useEffect, useState, type FormEvent } from "react";
import { Link, useLocation, useNavigate } from "react-router-dom";
import {
  readStaffInviteToken,
  verifyStaffInvitation,
  type VerifiedStaffInvitation,
} from "./staffInvitation";
import { useAdminAuth } from "./useAdminAuth";

export function AcceptStaffInvitePage() {
  const { search, pathname } = useLocation();
  const navigate = useNavigate();
  const { signIn } = useAdminAuth();
  const [token, setToken] = useState(() => readStaffInviteToken(search));
  const [invite, setInvite] = useState<VerifiedStaffInvitation | null>(null);
  const [authorized, setAuthorized] = useState(false);
  const [password, setPassword] = useState("");
  const [confirmation, setConfirmation] = useState("");
  const [saved, setSaved] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    if (
      window.location.pathname === pathname &&
      (window.location.search || window.location.hash)
    ) {
      window.history.replaceState(window.history.state, "", pathname);
    }
  }, [pathname]);

  async function checkInvitation() {
    if (busy || (!token && !invite)) return;
    setBusy(true);
    setError("");
    try {
      const verified = invite ?? (await verifyStaffInvitation(token!));
      if (!verified) {
        setToken(null);
        setError(
          "رابط الدعوة غير صالح أو انتهت صلاحيته. تواصلي مع مالك الفريق للحصول على تعليمات الدخول.",
        );
        return;
      }
      setInvite(verified);
      setToken(null);
      if (!(await verified.hasActiveMembership())) {
        setError(
          "تعذّر تأكيد عضويتكِ في الفريق الآن. أعيدي التحقق أو تواصلي مع مالك الفريق.",
        );
        return;
      }
      setAuthorized(true);
    } catch {
      setError("تعذّر الاتصال للتحقق من الدعوة. حاولي مرة أخرى.");
    } finally {
      setBusy(false);
    }
  }

  async function savePassword(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busy || !invite || !authorized || !password) return;
    if (password !== confirmation) {
      setError("كلمتا المرور غير متطابقتين.");
      return;
    }
    setBusy(true);
    setError("");
    try {
      if (!(await invite.setPassword(password))) {
        setError(
          "تعذّر حفظ كلمة المرور. اختاري كلمة مرور قوية، وتأكدي من أن الدعوة ما زالت نشطة.",
        );
        return;
      }
      setSaved(true);
      setPassword("");
      setConfirmation("");
      if ((await signIn(invite.email, password)).ok) {
        navigate("/mfa", { replace: true });
      }
    } catch {
      setError("تعذّر الاتصال بالخادم. حاولي مرة أخرى.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="auth-page" dir="rtl">
      <main className="auth-card">
        <header className="auth-header">
          <span className="auth-wordmark" lang="en" dir="ltr">
            BEAUTY STUDIO
          </span>
          <h1>قبول دعوة الانضمام للفريق</h1>
          {authorized && invite && (
            <p className="intro">
              <bdi>{invite.email}</bdi>
            </p>
          )}
        </header>
        {error && (
          <div className="alert alert-danger" role="alert">
            {error}
          </div>
        )}
        {saved ? (
          <p role="status">
            تم حفظ كلمة المرور. سجّلي الدخول لإعداد التحقق الثنائي.
          </p>
        ) : authorized ? (
          <form className="auth-form" onSubmit={savePassword}>
            <p className="intro">
              اختاري كلمة مرور لحساب الإدارة، ثم أعدّي التحقق الثنائي.
            </p>
            <div className="field">
              <label htmlFor="invite-password">كلمة المرور الجديدة</label>
              <input
                id="invite-password"
                type="password"
                dir="ltr"
                autoComplete="new-password"
                required
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                disabled={busy}
              />
            </div>
            <div className="field">
              <label htmlFor="invite-confirmation">تأكيد كلمة المرور</label>
              <input
                id="invite-confirmation"
                type="password"
                dir="ltr"
                autoComplete="new-password"
                required
                value={confirmation}
                onChange={(event) => setConfirmation(event.target.value)}
                disabled={busy}
              />
            </div>
            <button className="btn btn-primary" type="submit" disabled={busy}>
              {busy ? "جاري الحفظ…" : "حفظ ومتابعة إلى التحقق الثنائي"}
            </button>
          </form>
        ) : token || invite ? (
          <button
            className="btn btn-primary"
            type="button"
            disabled={busy}
            onClick={() => void checkInvitation()}
          >
            {busy
              ? "جاري التحقق…"
              : invite
                ? "إعادة التحقق من العضوية"
                : "التحقق من الدعوة"}
          </button>
        ) : !error ? (
          <p className="intro">
            افتحي رابط الدعوة من رسالة البريد المرسلة من مالك الفريق.
          </p>
        ) : null}
        <div className="auth-actions">
          <Link to="/login">تسجيل الدخول</Link>
        </div>
      </main>
    </div>
  );
}
