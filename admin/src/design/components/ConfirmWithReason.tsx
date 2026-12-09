import { useState, type FormEvent } from "react";
import { Dialog } from "./Dialog";
import { ReasonPicker, type ReasonOption } from "./ReasonPicker";

export interface ConfirmWithReasonPayload {
  reasonCode: string;
  reasonNote: string;
}

export interface ConfirmWithReasonProps {
  open: boolean;
  title: string;
  description: string;
  confirmLabel: string;
  options: readonly ReasonOption[];
  destructive?: boolean;
  submitting?: boolean;
  onCancel: () => void;
  onConfirm: (payload: ConfirmWithReasonPayload) => void | Promise<void>;
}

export function ConfirmWithReason({
  open,
  title,
  description,
  confirmLabel,
  options,
  destructive = true,
  submitting = false,
  onCancel,
  onConfirm,
}: ConfirmWithReasonProps) {
  const [reasonCode, setReasonCode] = useState("");
  const [reasonNote, setReasonNote] = useState("");

  const canConfirm =
    !submitting && reasonCode.trim().length > 0 && reasonNote.trim().length > 0;

  function resetAndClose() {
    setReasonCode("");
    setReasonNote("");
    onCancel();
  }

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!canConfirm) return;
    const payload = {
      reasonCode: reasonCode.trim(),
      reasonNote: reasonNote.trim(),
    };
    setReasonCode("");
    setReasonNote("");
    await onConfirm(payload);
  }

  return (
    <Dialog
      open={open}
      title={title}
      description={description}
      onClose={resetAndClose}
    >
      <form className="auth-form" onSubmit={handleSubmit}>
        <ReasonPicker
          options={options}
          reasonCode={reasonCode}
          reasonNote={reasonNote}
          disabled={submitting}
          onReasonCodeChange={setReasonCode}
          onReasonNoteChange={setReasonNote}
        />
        <div className="auth-actions">
          <button
            type="submit"
            className={destructive ? "btn btn-danger" : "btn btn-primary"}
            disabled={!canConfirm}
          >
            {submitting ? "جاري التنفيذ..." : confirmLabel}
          </button>
          <button
            type="button"
            className="btn btn-ghost"
            disabled={submitting}
            onClick={resetAndClose}
          >
            إلغاء
          </button>
        </div>
      </form>
    </Dialog>
  );
}
