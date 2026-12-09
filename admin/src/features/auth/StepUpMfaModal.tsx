import { useState, type FormEvent } from "react";
import { useAdminAuth } from "./useAdminAuth";
import type { AdminMfaErrorCode } from "./types";

export function StepUpMfaModal() {
  const { stepUpOpen, completeStepUpChallenge, cancelStepUpChallenge } =
    useAdminAuth();
  const [code, setCode] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [errorCode, setErrorCode] = useState<AdminMfaErrorCode | null>(null);

  if (!stepUpOpen) return null;

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const cleaned = code.replace(/\D/g, "");
    if (cleaned.length !== 6) {
      setErrorCode("INVALID_CODE");
      return;
    }
    setSubmitting(true);
    setErrorCode(null);
    const result = await completeStepUpChallenge(cleaned);
    setSubmitting(false);
    if (result.ok) {
      setCode("");
    } else {
      setErrorCode(result.error);
    }
  }

  return (
    <div className="modal-backdrop" role="dialog" aria-modal="true" aria-labelledby="stepup-title">
      <div className="auth-card modal-card" dir="rtl">
        <h2 id="stepup-title">إعادة تأكيد التحقق الثنائي</h2>
        <p className="intro">
          يتطلب هذا الإجراء الحساس تحققًا حديثًا خلال آخر ٥ دقائق. أدخلي رمز
          التحقق المكوّن من ٦ أرقام للمتابعة.
        </p>

        {errorCode && (
          <div className="alert alert-danger" role="alert">
            رمز التحقق غير صحيح. حاولي مجددًا.
          </div>
        )}

        <form className="auth-form" onSubmit={handleSubmit} noValidate>
          <div className="field">
            <label htmlFor="stepup-totp">رمز التحقق (٦ أرقام)</label>
            <input
              id="stepup-totp"
              type="text"
              inputMode="numeric"
              autoComplete="one-time-code"
              dir="ltr"
              maxLength={6}
              disabled={submitting}
              value={code}
              onChange={(e) => {
                setCode(e.target.value.replace(/\D/g, "").slice(0, 6));
                if (errorCode) setErrorCode(null);
              }}
            />
          </div>
          <div className="auth-actions">
            <button
              type="submit"
              className="btn btn-primary"
              disabled={submitting || code.length !== 6}
            >
              {submitting ? "جاري التحقق..." : "تأكيد ومتابعة"}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={submitting}
              onClick={() => {
                setCode("");
                setErrorCode(null);
                cancelStepUpChallenge();
              }}
            >
              إلغاء
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
