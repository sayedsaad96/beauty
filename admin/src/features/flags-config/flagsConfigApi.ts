import { getAdminSupabaseClient } from "../../lib/supabase";

export interface FeatureFlag {
  id: string;
  key: string;
  environment: string;
  enabled: boolean;
  stage: string;
  locked_reason: string | null;
  version: number;
}

export interface AppConfig {
  key: string;
  value: unknown;
  value_type: string;
  description: string;
  min_value: number | null;
  max_value: number | null;
  locked_reason: string | null;
  version: number | null;
}

export interface FlagsConfig {
  flags: FeatureFlag[];
  config: AppConfig[];
}

export type SettingChange =
  | {
      command: "admin.setFlag";
      aggregate_id: string;
      payload: { enabled: boolean; reason_text: string };
    }
  | {
      command: "admin.setConfig";
      aggregate_id: null;
      payload: { key: string; value: number; reason_text: string };
    };

export type SettingCommand = SettingChange & {
  request_id: string;
  idempotency_key: string;
  expected_version: number;
};

export function makeSettingCommand(
  change: SettingChange,
  version: number,
): SettingCommand {
  return {
    ...change,
    expected_version: version,
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
  };
}

export async function loadFlagsConfig(): Promise<FlagsConfig> {
  const client = getAdminSupabaseClient();
  const [flags, config] = await Promise.all([
    client
      .from("v_admin_feature_flags")
      .select("id,key,environment,enabled,stage,locked_reason,version")
      .order("environment")
      .order("key"),
    client
      .from("v_admin_app_config")
      .select(
        "key,value,value_type,description,min_value,max_value,locked_reason,version",
      )
      .order("key"),
  ]);
  if (flags.error) throw flags.error;
  if (config.error) throw config.error;
  return {
    flags: (flags.data ?? []) as FeatureFlag[],
    config: (config.data ?? []) as AppConfig[],
  };
}

export class SettingCommandError extends Error {
  constructor(
    public readonly definitive: boolean,
    public readonly code?: string,
  ) {
    super(code ?? "COMMAND_FAILED");
  }
}

export async function sendFlagsCommand(command: SettingCommand): Promise<void> {
  const client = getAdminSupabaseClient();
  const { data: sessionData, error: sessionError } =
    await client.auth.getSession();
  if (sessionError || !sessionData.session) {
    throw new SettingCommandError(true, "SESSION_EXPIRED");
  }
  const { data, error } = await client.functions.invoke("ops-command", {
    body: command,
    headers: { Authorization: `Bearer ${sessionData.session.access_token}` },
  });
  if (error) {
    if ("context" in error && error.context instanceof Response) {
      const response = error.context;
      const body = await response
        .clone()
        .json()
        .catch(() => null);
      const retryable = body?.error?.retryable;
      const rejected =
        response.status >= 400 &&
        response.status < 500 &&
        response.status !== 408 &&
        response.status !== 429;
      throw new SettingCommandError(
        rejected && retryable !== true,
        body?.error?.code,
      );
    }
    throw new SettingCommandError(false);
  }
  if (data?.error)
    throw new SettingCommandError(
      data.error.retryable === false,
      data.error.code,
    );
}
