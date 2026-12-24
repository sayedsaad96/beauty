import { useRef, useState } from "react";
import { useAdminAuth } from "../features/auth/useAdminAuth";
import { getAdminSupabaseClient } from "./supabase";

export interface AdminCommandEnvelope<
  TCommand extends string = string,
  TPayload extends Record<string, unknown> = Record<string, unknown>,
> {
  command: TCommand;
  request_id: string;
  idempotency_key: string;
  aggregate_id: string | null;
  expected_version: number | null;
  payload: TPayload;
}

export interface AdminCommandResult {
  request_id?: string;
  entity_id?: string;
  state?: string;
  version?: number;
  next_action?: string | null;
  audit_event_id?: string;
}

export function makeAdminCommand<
  TCommand extends string,
  TPayload extends Record<string, unknown>,
>(input: {
  command: TCommand;
  aggregate_id: string | null;
  expected_version: number | null;
  payload: TPayload;
}): AdminCommandEnvelope<TCommand, TPayload> {
  return {
    ...input,
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
  };
}

export class AdminCommandError extends Error {
  constructor(
    public readonly definitive: boolean,
    public readonly code?: string,
  ) {
    super(code ?? "COMMAND_FAILED");
  }
}

const ERROR_MESSAGES: Record<string, string> = {
  SESSION_EXPIRED: "انتهت الجلسة. يُرجى تسجيل الدخول مجددًا.",
  VERSION_CONFLICT:
    "تغيّرت بيانات السجل أثناء المراجعة. حدّثي القائمة وراجعي أحدث حالة.",
  FORBIDDEN_SCOPE: "ليس لديكِ صلاحية لتنفيذ هذا الإجراء على هذا السجل.",
  CONTENT_RIGHTS_DENIED:
    "تعذّر النشر لأن حقوق استخدام الغلاف أو العناصر غير مؤكدة أو منتهية.",
  GRANT_OVERLAP: "توجد منحة نشطة متداخلة مع نفس الفترة لهذا البراند.",
  SELF_GRANT_FORBIDDEN: "لا يمكن إصدار منحة ترويجية لبراند تملكينه بنفسكِ.",
  PROMO_BRAND_NOT_ELIGIBLE:
    "البراند غير مؤهل لمنحة Pro (يجب أن يكون منشورًا وغير مقيد).",
  FOUNDER_CLAIM_NOT_ELIGIBLE: "مطالبة دعوة المؤسس غير مؤهلة لهذا البراند.",
  FOUNDER_CLAIM_ALREADY_GRANTED: "تم إصدار منحة مسبقًا لهذه المطالبة.",
  OD11_APPROVAL_REQUIRED:
    "اعتماد حزمة Pro يتطلب سجل موافقة OD-11 مطابقًا للحدود والمرجع.",
  BENEFIT_BUNDLE_IMMUTABLE: "لا يمكن تعديل حزمة معتمدة؛ أنشئي إصدار مسودة جديد.",
  BENEFIT_BUNDLE_MAPPED:
    "لا يمكن إيقاف حزمة مرتبطة حاليًا بخطة تسعير نشطة.",
  MODERATION_INDEPENDENT_REVIEW_REQUIRED:
    "يجب أن يتولى مراجع مختلف قرار الاستئناف أو المراجعة الثانية.",
  MODERATION_TARGET_CONFLICT: "لا يمكن البت في حالة تتضمن تعارض مصالح مع حسابكِ.",
  DISPUTE_PARTY_CANNOT_DECIDE: "لا يمكن لأحد أطراف النزاع إصدار قرار فيه.",
  REFUND_NOT_DUE: "لا يوجد عربون متحقق منه مستحق للاسترداد لهذا الحجز.",
  ACCOUNT_SCOPE_ALREADY_RESTRICTED: "هذا النطاق مقيد بالفعل على هذا الحساب.",
  ACCOUNT_MODERATION_TARGET_PROTECTED:
    "لا يمكن تقييد هذا الحساب أو تقييد حسابكِ الشخصي.",
  SENSITIVE_REVEAL_EXPIRED: "انتهت صلاحية عرض البيانات الحساسة (60 ثانية).",
  RATE_LIMITED: "تم تجاوز الحد المسموح مؤقتًا. انتظري قليلًا ثم حاولي مجددًا.",
  VALIDATION_ERROR: "تحققي من جميع الحقول المطلوبة ثم حاولي مجددًا.",
  ILLEGAL_TRANSITION: "لا تسمح الحالة الحالية للسجل بتنفيذ هذا الإجراء.",
};

export function mapAdminCommandError(code?: string): string {
  if (code && ERROR_MESSAGES[code]) return ERROR_MESSAGES[code];
  return "تم رفض الإجراء. راجعي الحالة الحالية وصلاحية الجلسة.";
}

export function parseNextAction<T>(
  raw: string | null | undefined,
): T | null {
  if (!raw) return null;
  try {
    return JSON.parse(raw) as T;
  } catch {
    return null;
  }
}

export async function sendOpsCommand(
  command: AdminCommandEnvelope,
): Promise<AdminCommandResult> {
  const client = getAdminSupabaseClient();
  const { data: sessionData, error: sessionError } =
    await client.auth.getSession();
  if (sessionError || !sessionData.session) {
    throw new AdminCommandError(true, "SESSION_EXPIRED");
  }
  const { data, error } = await client.functions.invoke("ops-command", {
    body: command,
    headers: { Authorization: `Bearer ${sessionData.session.access_token}` },
  });
  if (error) {
    const response =
      "context" in error && error.context instanceof Response
        ? error.context
        : null;
    if (response) {
      const body = await response
        .clone()
        .json()
        .catch(() => null);
      const code =
        typeof body?.error?.code === "string" ? body.error.code : undefined;
      const retryable = body?.error?.retryable;
      const rejected =
        response.status >= 400 &&
        response.status < 500 &&
        response.status !== 408 &&
        response.status !== 429;
      throw new AdminCommandError(
        retryable === undefined ? rejected : retryable === false,
        code,
      );
    }
    throw new AdminCommandError(false);
  }
  if (data?.error) {
    throw new AdminCommandError(
      data.error.retryable === false,
      typeof data.error.code === "string" ? data.error.code : undefined,
    );
  }
  return (data ?? {}) as AdminCommandResult;
}

export function useAdminCommand() {
  const { requireRecentMfa } = useAdminAuth();
  const running = useRef(false);
  const [pending, setPending] = useState<AdminCommandEnvelope | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [errorCode, setErrorCode] = useState<string | null>(null);

  function reset() {
    setPending(null);
    setError("");
    setErrorCode(null);
  }

  async function execute(
    command: AdminCommandEnvelope,
  ): Promise<AdminCommandResult | undefined> {
    if (running.current) return undefined;
    running.current = true;
    setBusy(true);
    setError("");
    setErrorCode(null);
    try {
      if (!(await requireRecentMfa())) return undefined;
      const response = await sendOpsCommand(command);
      setPending(null);
      return response;
    } catch (failure) {
      if (failure instanceof AdminCommandError && failure.definitive) {
        setPending(null);
        setErrorCode(failure.code ?? null);
        setError(mapAdminCommandError(failure.code));
      } else {
        setPending(command);
        setErrorCode(null);
        setError(
          "تعذّر تأكيد النتيجة. أعيدي إرسال نفس الطلب لتجنب التكرار.",
        );
      }
      return undefined;
    } finally {
      running.current = false;
      setBusy(false);
    }
  }

  return { busy, pending, error, errorCode, execute, reset };
}
