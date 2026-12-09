export type StatusTone = "neutral" | "success" | "warning" | "danger";

export interface StatusPillProps {
  label: string;
  enumCode: string;
  tone?: StatusTone;
}

/**
 * Renders an Arabic primary status label alongside its canonical enum code in
 * secondary monospace text (M9 specification).
 */
export function StatusPill({
  label,
  enumCode,
  tone = "neutral",
}: StatusPillProps) {
  return (
    <span className={`status-pill status-pill-${tone}`}>
      <span>{label}</span>
      <code className="status-pill-code" dir="ltr">
        {enumCode}
      </code>
    </span>
  );
}
