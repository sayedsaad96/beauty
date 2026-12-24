import { StatusPill } from "../../design/components";

interface FeaturedCandidate {
  id: string;
  brandName: string;
  status: "PENDING" | "APPROVED";
}

export function FeaturedPlacementApprovalPanel({
  enabled = false,
  candidates = [],
  onApprove,
}: {
  enabled?: boolean;
  candidates?: readonly FeaturedCandidate[];
  onApprove?: (id: string) => void;
}) {
  if (!enabled) {
    return (
      <section className="callout-panel">
        <StatusPill enumCode="FLAG_OFF" label="ميزة معطّلة" tone="neutral" />
        <p>
          ميزة <code>featured_placement</code> معطّلة افتراضيًا لحين اعتماد
          الاشتراكات (OD-13).
        </p>
      </section>
    );
  }

  return (
    <section aria-label="موافقة الظهور المميز">
      <h3>الظهور المميّز (مُروَّج / إعلان)</h3>
      <p>الظهور المموّل لا يغيّر ترتيب السلامة أو ترتيب التقييمات الموثّقة.</p>
      <ul>
        {candidates.map((c) => (
          <li key={c.id}>
            <span>{c.brandName} </span>
            <StatusPill
              enumCode={c.status}
              label={c.status === "APPROVED" ? "معتمد" : "قيد المراجعة"}
              tone={c.status === "APPROVED" ? "success" : "neutral"}
            />
            {c.status === "PENDING" && (
              <button type="button" onClick={() => onApprove?.(c.id)}>
                اعتماد كإعلان مُروَّج
              </button>
            )}
          </li>
        ))}
      </ul>
    </section>
  );
}
