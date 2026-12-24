import { useState } from "react";
import { StatusPill } from "../../design/components";

type SchedulingState = "DRAFT" | "IN_REVIEW" | "SCHEDULED" | "PUBLISHED";

interface ArchivedPolicyVersion {
  docType: string;
  version: number;
  archivedAt: string;
}

export function CmsSchedulingPanel({
  enabled = false,
  currentAdminId,
  authorId,
  initialStatus = "DRAFT",
  archivedPolicies = [],
  onSubmitForReview,
  onApproveSchedule,
}: {
  enabled?: boolean;
  currentAdminId: string;
  authorId: string;
  initialStatus?: SchedulingState;
  archivedPolicies?: readonly ArchivedPolicyVersion[];
  onSubmitForReview?: (scheduledAt: string) => void;
  onApproveSchedule?: (scheduledAt: string) => void;
}) {
  const [status, setStatus] = useState<SchedulingState>(initialStatus);
  const [scheduledAt, setScheduledAt] = useState("");
  const [error, setError] = useState("");

  if (!enabled) return null;

  const isAuthor = currentAdminId === authorId;

  function submitReview() {
    if (!scheduledAt.trim()) {
      setError("يرجى تحديد موعد النشر المجدول أولاً.");
      return;
    }
    setError("");
    setStatus("IN_REVIEW");
    onSubmitForReview?.(scheduledAt);
  }

  function approveSecondEditor() {
    if (isAuthor) {
      setError("لا يمكن لمؤلف المسودة اعتماد النشر المجدول لنفسه.");
      return;
    }
    if (!scheduledAt.trim()) {
      setError("يرجى تحديد موعد النشر المجدول أولاً.");
      return;
    }
    setError("");
    setStatus("SCHEDULED");
    onApproveSchedule?.(scheduledAt);
  }

  return (
    <section
      className="callout-panel"
      aria-label="الجدولة ومراجعة المحرر الثاني"
    >
      <h3>الجدولة ومراجعة المحرر الثاني (P1)</h3>
      <StatusPill
        enumCode={status}
        label={
          status === "IN_REVIEW"
            ? "قيد المراجعة"
            : status === "SCHEDULED"
              ? "مجدول"
              : status === "PUBLISHED"
                ? "منشور"
                : "مسودة"
        }
        tone={
          status === "SCHEDULED" || status === "PUBLISHED"
            ? "success"
            : "neutral"
        }
      />
      <div className="operations-filters">
        <label>
          موعد النشر المجدول
          <input
            type="datetime-local"
            value={scheduledAt}
            onChange={(e) => setScheduledAt(e.target.value)}
          />
        </label>
      </div>
      {error && <p role="alert">{error}</p>}
      <div className="operations-filters">
        <button type="button" onClick={submitReview}>
          إرسال للمراجعة الثانية
        </button>
        <button
          type="button"
          disabled={isAuthor || status !== "IN_REVIEW"}
          onClick={approveSecondEditor}
        >
          اعتماد المحرر الثاني وجدولة النشر
        </button>
      </div>
      {isAuthor && (
        <p>الموافقة الثانية تتطلب محررًا مختلفًا عن مؤلف المسودة.</p>
      )}
      {archivedPolicies.length > 0 && (
        <div>
          <h4>إصدارات السياسات القانونية المؤرشفة</h4>
          <ul>
            {archivedPolicies.map((p) => (
              <li key={`${p.docType}-${p.version}`}>
                {p.docType} — v{p.version} ({p.archivedAt})
              </li>
            ))}
          </ul>
        </div>
      )}
    </section>
  );
}
