import { useId } from "react";

export interface ReasonOption {
  code: string;
  label: string;
}

export interface ReasonPickerProps {
  options: readonly ReasonOption[];
  reasonCode: string;
  reasonNote: string;
  onReasonCodeChange: (code: string) => void;
  onReasonNoteChange: (note: string) => void;
  disabled?: boolean;
}

/**
 * Reason picklist + mandatory free-text justification for audited admin actions.
 * Neither field is ever pre-filled.
 */
export function ReasonPicker({
  options,
  reasonCode,
  reasonNote,
  onReasonCodeChange,
  onReasonNoteChange,
  disabled = false,
}: ReasonPickerProps) {
  const selectId = useId();
  const noteId = useId();

  return (
    <div className="reason-picker">
      <div className="field">
        <label htmlFor={selectId}>رمز السبب</label>
        <select
          id={selectId}
          value={reasonCode}
          disabled={disabled}
          onChange={(e) => onReasonCodeChange(e.target.value)}
        >
          <option value="">اختاري السبب...</option>
          {options.map((opt) => (
            <option key={opt.code} value={opt.code}>
              {opt.label} ({opt.code})
            </option>
          ))}
        </select>
      </div>

      <div className="field">
        <label htmlFor={noteId}>تبرير الإجراء (إلزامي لسجل التدقيق)</label>
        <textarea
          id={noteId}
          rows={3}
          value={reasonNote}
          disabled={disabled}
          placeholder="اكتبي سبب الإجراء بوضوح بدون بيانات حساسة غير لازمة..."
          onChange={(e) => onReasonNoteChange(e.target.value)}
        />
      </div>
    </div>
  );
}
