import { type Authenticate, requireMfa } from "../_shared/auth.ts";
import { corsHeaders } from "../_shared/cors.ts";
import {
  type connectCommandDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { CommandError } from "../_shared/errors.ts";
import { isRequestId } from "../_shared/request_id.ts";

export function createRestrictedExportHandler(
  sql: ReturnType<typeof connectCommandDatabase>,
  authenticate: Authenticate,
  allowedOrigins: readonly string[],
) {
  return async (request: Request): Promise<Response> => {
    const origin = request.headers.get("origin");
    const headers = corsHeaders(origin, allowedOrigins);
    headers.set("Cache-Control", "no-store");
    headers.set("Referrer-Policy", "no-referrer");
    headers.set("X-Content-Type-Options", "nosniff");
    if (origin && !headers.has("Access-Control-Allow-Origin")) {
      return new Response(null, { status: 403, headers });
    }
    if (headers.has("Access-Control-Allow-Origin")) {
      headers.set("Access-Control-Allow-Methods", "GET, OPTIONS");
    }
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers });
    }
    if (request.method !== "GET") {
      headers.set("Allow", "GET, OPTIONS");
      return new Response(null, { status: 405, headers });
    }
    try {
      const principal = await authenticate(request);
      if (principal.kind !== "authenticated") {
        throw new CommandError(
          "UNAUTHENTICATED",
          "USER_AUTHENTICATION_REQUIRED",
        );
      }
      requireMfa(principal, 300);
      const params = new URL(request.url).searchParams;
      const exportId = params.get("export");
      const signature = params.get("signature");
      if (
        params.size !== 2 || !isRequestId(exportId) || signature === null ||
        !/^[0-9a-f]{64}$/.test(signature)
      ) {
        throw new CommandError(
          "VALIDATION_ERROR",
          "INVALID_RESTRICTED_EXPORT_DOWNLOAD",
        );
      }
      const [row] = await runCommandTransaction(
        sql,
        { principal, scope: "admin.downloadRestrictedExport" },
        (tx) =>
          tx<
            { body: unknown }[]
          >`select command.admin_download_restricted_export(${exportId}::uuid,${signature}::text) as body`,
      );
      if (!row?.body) throw new Error("Missing restricted export");
      headers.set(
        "Content-Disposition",
        'attachment; filename="beauty-restricted-export.json"',
      );
      return Response.json(row.body, { headers });
    } catch (error) {
      if (error instanceof CommandError) {
        return Response.json({ error: { code: error.code } }, {
          status: error.status,
          headers,
        });
      }
      return Response.json({ error: { code: "CONFLICT_RETRY" } }, {
        status: 503,
        headers,
      });
    }
  };
}
