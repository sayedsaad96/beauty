import { getAdminSupabaseClient } from "../../lib/supabase";

export type StaffRole = "OWNER_SUPERADMIN" | "TRUST_SAFETY";

export const ALLOWED_STAFF_PERMISSIONS = [
  "MODERATION_DECIDE",
  "CASTING_REVIEW",
  "ACCOUNT_RESTRICT",
  "AUDIT_READ",
  "RECOVERY_REVIEW",
  "SENSITIVE_REVEAL",
] as const;

export type StaffGrantablePermission =
  (typeof ALLOWED_STAFF_PERMISSIONS)[number];

export interface StaffMember {
  user_id: string;
  email: string | null;
  staff_role: StaffRole | string;
  status: string;
  version: number;
  permissions: string[];
  has_verified_totp: boolean;
  email_confirmed: boolean;
  last_sign_in_at: string | null;
}

export type StaffActionPayload =
  | {
      action: "invite";
      email: string;
      staff_role: "TRUST_SAFETY";
      reason_code: string;
    }
  | {
      action: "resetMfa";
      reason_code: string;
    }
  | {
      action: "suspend";
      reason_code: string;
    }
  | {
      action: "setRole";
      staff_role: StaffRole;
      reason_code: string;
    }
  | {
      action: "grantPermission" | "revokePermission";
      permission: StaffGrantablePermission;
      reason_code: string;
    };

export interface StaffCommand {
  command: "admin.manageStaff";
  request_id: string;
  idempotency_key: string;
  aggregate_id: string | null;
  expected_version: number | null;
  payload: StaffActionPayload;
}

export function makeCommand(
  payload: StaffActionPayload,
  member?: StaffMember,
): StaffCommand {
  return {
    command: "admin.manageStaff",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: member?.user_id ?? null,
    expected_version: member?.version ?? null,
    payload,
  };
}

export async function loadStaff(): Promise<StaffMember[]> {
  const { data, error } = await getAdminSupabaseClient()
    .from("v_admin_staff")
    .select(
      "user_id,email,staff_role,status,version,permissions,has_verified_totp,email_confirmed,last_sign_in_at",
    )
    .order("email");
  if (error) throw error;
  return (data ?? []) as StaffMember[];
}

export class StaffCommandError extends Error {
  constructor(
    public readonly definitive: boolean,
    public readonly code?: string,
  ) {
    super(code ?? "COMMAND_FAILED");
  }
}

export async function sendStaffCommand(command: StaffCommand): Promise<void> {
  const client = getAdminSupabaseClient();
  const { data: sessionData, error: sessionError } =
    await client.auth.getSession();
  if (sessionError || !sessionData.session)
    throw new StaffCommandError(true, "SESSION_EXPIRED");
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
      let code: string | undefined;
      let retryable: boolean | undefined;
      try {
        const body = await response.clone().json();
        code = body?.error?.code;
        retryable = body?.error?.retryable;
      } catch {
        /* The response body may be unreadable. */
      }
      throw new StaffCommandError(
        retryable === undefined
          ? response.status >= 400 &&
              response.status < 500 &&
              response.status !== 408 &&
              response.status !== 429
          : !retryable,
        code,
      );
    }
    throw new StaffCommandError(false);
  }
  if (data?.error)
    throw new StaffCommandError(
      data.error.retryable === false,
      data.error.code,
    );
}
