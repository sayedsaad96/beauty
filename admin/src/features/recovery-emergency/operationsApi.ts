import {
  getAdminSupabaseClient,
  getAdminSupabaseConfig,
} from "../../lib/supabase";

export type RecoveryReason =
  | "EVIDENCE_VERIFIED"
  | "INSUFFICIENT_EVIDENCE"
  | "IDENTITY_UNCONFIRMED"
  | "OWNER_CHANGED";
export type ReviewStep = "FIRST" | "SECOND";

export interface RecoveryCase {
  id: string;
  brand_id: string;
  case_id: string;
  status: string;
  version: number;
  first_recommendation: "APPROVE" | "REJECT" | null;
  review_step: ReviewStep | null;
  can_review: boolean;
  evidence_types: string[];
  created_at: string;
}

export type EmergencyAction =
  | "WITHDRAW_FOUNDER_BATCH"
  | "REVOKE_FOUNDER_INVITE"
  | "REVOKE_PROMO_GRANT"
  | "PAUSE_CMS_PLACEMENT"
  | "RESUME_CMS_PLACEMENT"
  | "DISABLE_FLAG";

export interface EmergencyTarget {
  id: string;
  action: EmergencyAction;
  label: string;
  version: number | null;
  status: string;
}

export type ExportKind = "AUDIT" | "COUNTS";

export interface ExportPreview {
  kind: ExportKind;
  row_count: number;
  fields: string[];
}

export interface ExportLink {
  download_path: string;
  expires_at: string;
}

type CommandInput =
  | {
      command: "admin.reviewRecovery";
      aggregate_id: string;
      expected_version: number;
      payload: {
        step: ReviewStep;
        decision: "APPROVE" | "REJECT";
        reason_code: RecoveryReason;
      };
    }
  | {
      command: "admin.emergencyWithdraw";
      aggregate_id: string;
      expected_version: number | null;
      payload: { action: EmergencyAction; reason_text: string };
    }
  | {
      command: "admin.exportRestricted";
      aggregate_id: null;
      expected_version: null;
      payload: { kind: ExportKind; reason_text: string };
    };

export type OperationsCommand = CommandInput & {
  request_id: string;
  idempotency_key: string;
};

export function makeCommand(input: CommandInput): OperationsCommand {
  return {
    ...input,
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
  };
}

export async function loadRecoveryQueue(): Promise<RecoveryCase[]> {
  const { data, error } = await getAdminSupabaseClient()
    .from("v_admin_recovery_review_queue")
    .select(
      "id,brand_id,case_id,status,version,first_recommendation,review_step,can_review,evidence_types,created_at",
    )
    .order("created_at", { ascending: false });
  if (error) throw error;
  return (data ?? []) as RecoveryCase[];
}

export async function loadEmergencyTargets(): Promise<EmergencyTarget[]> {
  const { data, error } = await getAdminSupabaseClient()
    .from("v_admin_emergency_targets")
    .select("id,action,label,version,status")
    .order("action")
    .order("id");
  if (error) throw error;
  return (data ?? []) as EmergencyTarget[];
}

export async function loadExportPreview(
  kind: ExportKind,
): Promise<ExportPreview> {
  const { data, error } = await getAdminSupabaseClient().rpc(
    "admin_restricted_export_preview",
    { p_kind: kind },
  );
  if (error || !data) throw error ?? new Error("EXPORT_PREVIEW_UNAVAILABLE");
  return data as ExportPreview;
}

export class OperationsCommandError extends Error {
  constructor(
    public readonly definitive: boolean,
    public readonly code?: string,
  ) {
    super(code ?? "COMMAND_FAILED");
  }
}

async function accessToken() {
  const { data, error } = await getAdminSupabaseClient().auth.getSession();
  if (error || !data.session)
    throw new OperationsCommandError(true, "SESSION_EXPIRED");
  return data.session.access_token;
}

export async function sendOperationsCommand(
  command: OperationsCommand,
): Promise<{ next_action: string | null }> {
  const token = await accessToken();
  const { data, error } = await getAdminSupabaseClient().functions.invoke(
    "ops-command",
    {
      body: command,
      headers: { Authorization: `Bearer ${token}` },
    },
  );
  if (error) {
    if ("context" in error && error.context instanceof Response) {
      const response = error.context;
      const body = await response
        .clone()
        .json()
        .catch(() => null);
      const definitive =
        response.status >= 400 &&
        response.status < 500 &&
        response.status !== 408 &&
        response.status !== 429 &&
        body?.error?.retryable !== true;
      throw new OperationsCommandError(definitive, body?.error?.code);
    }
    throw new OperationsCommandError(false);
  }
  if (data?.error)
    throw new OperationsCommandError(
      data.error.retryable === false,
      data.error.code,
    );
  if (
    !data ||
    (data.next_action !== null && typeof data.next_action !== "string")
  )
    throw new OperationsCommandError(false);
  return { next_action: data.next_action };
}

export function readExportLink(value: string | null): ExportLink {
  const parsed: unknown = value ? JSON.parse(value) : null;
  if (
    !parsed ||
    typeof parsed !== "object" ||
    !("download_path" in parsed) ||
    !("expires_at" in parsed) ||
    typeof parsed.download_path !== "string" ||
    typeof parsed.expires_at !== "string" ||
    !/^\/functions\/v1\/ops-command\?export=[\da-f]{8}-[\da-f]{4}-[\da-f]{4}-[\da-f]{4}-[\da-f]{12}&signature=[\da-f]{64}$/.test(
      parsed.download_path,
    ) ||
    !Number.isFinite(Date.parse(parsed.expires_at))
  ) {
    throw new Error("INVALID_EXPORT_LINK");
  }
  return { download_path: parsed.download_path, expires_at: parsed.expires_at };
}

export async function downloadRestrictedExport(
  link: ExportLink,
): Promise<void> {
  const { url, publishableKey } = getAdminSupabaseConfig();
  const validated = readExportLink(JSON.stringify(link));
  const endpoint = new URL(validated.download_path, url);
  const token = await accessToken();
  const response = await fetch(endpoint, {
    headers: { apikey: publishableKey, Authorization: `Bearer ${token}` },
    referrerPolicy: "no-referrer",
    cache: "no-store",
    redirect: "error",
  });
  if (
    !response.ok ||
    !response.headers.get("content-type")?.startsWith("application/json")
  ) {
    throw new Error("EXPORT_DOWNLOAD_FAILED");
  }
  const blobUrl = URL.createObjectURL(await response.blob());
  const anchor = document.createElement("a");
  anchor.href = blobUrl;
  anchor.download = "beauty-restricted-export.json";
  anchor.click();
  setTimeout(() => URL.revokeObjectURL(blobUrl), 1000);
}
