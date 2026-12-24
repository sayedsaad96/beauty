import { useRef, useState } from "react";
import { useAdminAuth } from "../auth/useAdminAuth";
import {
  OperationsCommandError,
  sendOperationsCommand,
  type OperationsCommand,
} from "./operationsApi";

export function useOperationsCommand() {
  const { requireRecentMfa } = useAdminAuth();
  const running = useRef(false);
  const [pending, setPending] = useState<OperationsCommand | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  function reset() {
    setPending(null);
    setError("");
  }

  async function execute(command: OperationsCommand) {
    if (running.current) return;
    running.current = true;
    setBusy(true);
    setError("");
    try {
      if (!(await requireRecentMfa())) return;
      const response = await sendOperationsCommand(command);
      setPending(null);
      return response;
    } catch (failure) {
      if (failure instanceof OperationsCommandError && failure.definitive) {
        setPending(null);
        setError(
          failure.code === "VERSION_CONFLICT"
            ? "السجل اتغيّر. حدّثي القائمة وراجعي حالته قبل المحاولة من جديد."
            : "تم رفض الإجراء. راجعي الحالة الحالية وصلاحية الجلسة.",
        );
      } else {
        setPending(command);
        setError("تعذّر تأكيد النتيجة. أعيدي إرسال نفس الطلب.");
      }
    } finally {
      running.current = false;
      setBusy(false);
    }
  }

  return { busy, pending, error, execute, reset };
}
