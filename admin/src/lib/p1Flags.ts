import { useEffect, useState } from "react";
import { getAdminSupabaseClient } from "./supabase";

export function resolveFlagEnvironment(
  envName?: string,
): "dev" | "staging" | "prod" {
  const value = (envName ?? import.meta.env.VITE_ENV_NAME ?? "dev")
    .trim()
    .toLowerCase();
  if (value === "prod" || value === "production") return "prod";
  if (value === "staging") return "staging";
  return "dev";
}

export async function loadAdminFeatureFlags(
  envName?: string,
): Promise<Record<string, boolean>> {
  const environment = resolveFlagEnvironment(envName);
  try {
    const client = getAdminSupabaseClient();
    const { data, error } = await client
      .from("v_admin_feature_flags")
      .select("key,enabled,environment")
      .eq("environment", environment);
    if (error || !Array.isArray(data)) return {};
    const map: Record<string, boolean> = {};
    for (const row of data) {
      if (typeof row?.key === "string") {
        map[row.key] = row.enabled === true;
      }
    }
    return map;
  } catch {
    return {};
  }
}

export function useAdminFeatureFlag(
  flagKey: string,
  overrideEnabled?: boolean,
  envName?: string,
): { enabled: boolean; loading: boolean } {
  const [liveState, setLiveState] = useState<{
    key: string;
    env: string;
    enabled: boolean;
    loaded: boolean;
  }>({ key: "", env: "", enabled: false, loaded: false });

  const env = resolveFlagEnvironment(envName);

  useEffect(() => {
    if (overrideEnabled !== undefined) return;
    let active = true;
    loadAdminFeatureFlags(env)
      .then((flags) => {
        if (!active) return;
        setLiveState({
          key: flagKey,
          env,
          enabled: flags[flagKey] === true,
          loaded: true,
        });
      })
      .catch(() => {
        if (!active) return;
        setLiveState({ key: flagKey, env, enabled: false, loaded: true });
      });
    return () => {
      active = false;
    };
  }, [flagKey, env, overrideEnabled]);

  if (overrideEnabled !== undefined) {
    return { enabled: overrideEnabled, loading: false };
  }
  const matches = liveState.key === flagKey && liveState.env === env;
  return {
    enabled: matches ? liveState.enabled : false,
    loading: !matches || !liveState.loaded,
  };
}
