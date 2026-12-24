import { CommandError } from "../_shared/errors.ts";
import { isRequestId } from "../_shared/request_id.ts";

export interface StaffAuthAdmin {
  invite(email: string, operationId: string): Promise<string>;
  deleteFactor(userId: string, factorId: string): Promise<void>;
}

export function staffAuthUnavailable(): CommandError {
  return new CommandError("CONFLICT_RETRY", "STAFF_AUTH_UNAVAILABLE", 503);
}

function trustedUrl(value: string): URL {
  const url = new URL(value);
  if (
    url.username || url.password || url.hash ||
    (url.protocol !== "https:" && !(url.protocol === "http:" &&
      ["127.0.0.1", "localhost", "[::1]"].includes(url.hostname)))
  ) {
    throw new Error("Invalid staff Auth URL");
  }
  return url;
}

export function createStaffAuthAdmin(
  projectUrl: string,
  apiKey: string,
  inviteRedirectUrl: string,
  fetcher = fetch,
): StaffAuthAdmin {
  const project = trustedUrl(projectUrl);
  const redirect = trustedUrl(inviteRedirectUrl);
  if (redirect.search) {
    throw new Error("Staff invite URL cannot contain a query");
  }
  const request = async (url: URL, init: RequestInit): Promise<Response> => {
    try {
      return await fetcher(url, {
        ...init,
        headers: { apikey: apiKey, "content-type": "application/json" },
        redirect: "error",
        signal: AbortSignal.timeout(5000),
      });
    } catch {
      throw staffAuthUnavailable();
    }
  };

  return {
    async invite(email, operationId) {
      if (!isRequestId(operationId)) throw staffAuthUnavailable();
      const url = new URL("/auth/v1/invite", project);
      url.searchParams.set("redirect_to", redirect.href);
      const response = await request(url, {
        method: "POST",
        body: JSON.stringify({
          email,
          data: { beauty_staff_invite_operation: operationId },
        }),
      });
      if (!response.ok) {
        await response.body?.cancel();
        throw staffAuthUnavailable();
      }
      const result: { id?: unknown } | null = await response.json().catch(
        () => {
          throw staffAuthUnavailable();
        },
      );
      if (!isRequestId(result?.id)) throw staffAuthUnavailable();
      return result.id;
    },
    async deleteFactor(userId, factorId) {
      if (!isRequestId(userId) || !isRequestId(factorId)) {
        throw staffAuthUnavailable();
      }
      const url = new URL(
        `/auth/v1/admin/users/${userId}/factors/${factorId}`,
        project,
      );
      const response = await request(url, { method: "DELETE" });
      await response.body?.cancel();
      // SQL confirms the persisted factor is absent before completing the reset.
      if (!response.ok && response.status !== 404) throw staffAuthUnavailable();
    },
  };
}
