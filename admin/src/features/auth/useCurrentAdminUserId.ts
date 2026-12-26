import { useEffect, useState } from "react";
import { getAdminSupabaseClient } from "../../lib/supabase";

export async function getCurrentAdminUserId(): Promise<string> {
  try {
    const client = getAdminSupabaseClient();
    const { data, error } = await client.auth.getUser();
    if (error || !data.user) return "";
    return data.user.id;
  } catch {
    return "";
  }
}

export function useCurrentAdminUserId(overrideId?: string): string {
  const [userId, setUserId] = useState(overrideId ?? "");

  useEffect(() => {
    if (overrideId !== undefined) return;
    let active = true;
    getCurrentAdminUserId()
      .then((id) => {
        if (active && id) setUserId(id);
      })
      .catch(() => {
        // Leave empty when unavailable.
      });
    return () => {
      active = false;
    };
  }, [overrideId]);

  return overrideId !== undefined ? overrideId : userId;
}
