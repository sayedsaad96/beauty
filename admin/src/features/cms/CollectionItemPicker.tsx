import { useState } from "react";
import { StatusPill } from "../../design/components";

export type CollectionOccasion = "SOIREE" | "ENGAGEMENT" | "BRIDAL";

const OCCASION_LABELS: Record<CollectionOccasion, string> = {
  SOIREE: "سوارية",
  ENGAGEMENT: "خطوبة",
  BRIDAL: "عرائس",
};

export interface PickableCollectionCandidate {
  id: string;
  title: string;
  brandName: string;
  licensed: boolean;
  published: boolean;
  isClientUgc?: boolean;
}

export function CollectionItemPicker({
  candidates,
  selectedIds,
  onToggleItem,
}: {
  candidates: readonly PickableCollectionCandidate[];
  selectedIds: readonly string[];
  onToggleItem: (id: string, occasion: CollectionOccasion) => void;
}) {
  const [occasion, setOccasion] = useState<CollectionOccasion>("BRIDAL");

  return (
    <section aria-label="منتقي عناصر المجموعة التحريرية">
      <h3>منتقي عناصر المجموعات (مرخّصة فقط)</h3>
      <p>
        يسمح فقط بالعناصر المرخّصة والمنشورة، ويُمنع إدراج محتوى العميلات غير
        المرخّص.
      </p>
      <label>
        المناسبة
        <select
          value={occasion}
          onChange={(e) => setOccasion(e.target.value as CollectionOccasion)}
        >
          {Object.entries(OCCASION_LABELS).map(([k, v]) => (
            <option key={k} value={k}>
              {v}
            </option>
          ))}
        </select>
      </label>

      <ul>
        {candidates.map((item) => {
          const eligible = item.licensed && item.published && !item.isClientUgc;
          const selected = selectedIds.includes(item.id);
          return (
            <li key={item.id}>
              <span>
                {item.title} — {item.brandName}{" "}
              </span>
              <StatusPill
                enumCode={eligible ? "ELIGIBLE" : "BLOCKED"}
                label={eligible ? "مرخّص" : "غير مؤهل"}
                tone={eligible ? "success" : "danger"}
              />
              <button
                type="button"
                disabled={!eligible}
                onClick={() => onToggleItem(item.id, occasion)}
              >
                {selected ? "إزالة من المجموعة" : "إضافة للمجموعة"}
              </button>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
