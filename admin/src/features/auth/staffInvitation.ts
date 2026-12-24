import { createClient } from "@supabase/supabase-js";
import { getAdminSupabaseConfig } from "../../lib/supabase";

export interface VerifiedStaffInvitation {
  email: string;
  hasActiveMembership: () => Promise<boolean>;
  setPassword: (password: string) => Promise<boolean>;
}

export function readStaffInviteToken(search: string): string | null {
  const params = new URLSearchParams(search);
  const token = params.get("token_hash");
  return params.get("type") === "invite" &&
    token &&
    /^[a-zA-Z0-9_-]{1,512}$/.test(token)
    ? token
    : null;
}

export async function verifyStaffInvitation(
  token: string,
): Promise<VerifiedStaffInvitation | null> {
  const { url, publishableKey } = getAdminSupabaseConfig();
  // Keep the invite session separate from the administration session already in the browser.
  const client = createClient(url, publishableKey, {
    auth: {
      storageKey: "beauty-admin-staff-invite",
      detectSessionInUrl: false,
      persistSession: false,
      autoRefreshToken: false,
    },
  });
  const { data, error } = await client.auth.verifyOtp({
    type: "invite",
    token_hash: token,
  });
  const invitee = data.user;
  const email = invitee?.email;
  if (error || !data.session || !invitee || !email) return null;

  async function hasActiveMembership() {
    const { data, error } = await client
      .from("v_my_staff_invitation")
      .select("user_id")
      .maybeSingle();
    return !error && data?.user_id === invitee?.id;
  }

  return {
    email,
    hasActiveMembership,
    async setPassword(password) {
      if (!(await hasActiveMembership())) return false;
      const { data, error } = await client.auth.updateUser({ password });
      if (error || data.user?.id !== invitee.id) return false;
      // Revoke this temporary session before the invitee begins a normal sign-in.
      await client.auth.signOut({ scope: "local" }).catch(() => undefined);
      return true;
    },
  };
}
