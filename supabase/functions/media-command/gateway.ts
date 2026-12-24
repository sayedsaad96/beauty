import { timingSafeEqual } from "node:crypto";

const tokenPattern = /^[0-9a-f]{64}$/;
const cleanupPath = /\/(?:functions\/v1\/)?media-command\/cleanup$/;
const encoder = new TextEncoder();

export function createMediaGateway(
  handleCommand: (request: Request) => Promise<Response>,
  cleanup: () => Promise<number>,
  cleanupToken?: string,
): (request: Request) => Promise<Response> {
  if (cleanupToken !== undefined && !tokenPattern.test(cleanupToken)) {
    throw new Error("Invalid media cleanup token configuration");
  }
  const expectedToken = cleanupToken && encoder.encode(cleanupToken);

  return async (request) => {
    if (!cleanupPath.test(new URL(request.url).pathname)) {
      return await handleCommand(request);
    }

    const headers = { "Cache-Control": "no-store" };
    if (request.method !== "POST") {
      return new Response(null, {
        status: 405,
        headers: { ...headers, Allow: "POST" },
      });
    }
    const suppliedToken = /^Bearer ([0-9a-f]{64})$/i.exec(
      request.headers.get("authorization") ?? "",
    )?.[1];
    if (
      !expectedToken || !suppliedToken ||
      !timingSafeEqual(expectedToken, encoder.encode(suppliedToken))
    ) {
      return new Response(null, { status: 401, headers });
    }

    try {
      return Response.json({ completed: await cleanup() }, { headers });
    } catch {
      return new Response(null, { status: 503, headers });
    }
  };
}
