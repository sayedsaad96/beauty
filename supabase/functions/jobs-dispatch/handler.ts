import { timingSafeEqual } from "node:crypto";
import {
  dispatchOutbox,
  type JobStore,
  type OutboxHandler,
} from "./dispatch.ts";

const encoder = new TextEncoder();
const headers = { "Cache-Control": "no-store" };

export function createJobsHandler(
  store: JobStore,
  secret: string,
  handlers: ReadonlyMap<string, OutboxHandler> = new Map(),
  log: (entry: Record<string, unknown>) => void = (entry) =>
    console.info(JSON.stringify(entry)),
  dispatchPush?: () => Promise<Record<string, number>>,
) {
  if (!/^[0-9a-f]{64}$/.test(secret)) {
    throw new Error("Invalid jobs secret configuration");
  }
  const expected = encoder.encode(secret);
  return async (request: Request): Promise<Response> => {
    if (request.method !== "POST") {
      return new Response(null, {
        status: 405,
        headers: { ...headers, Allow: "POST" },
      });
    }
    const supplied = /^Bearer ([0-9a-f]{64})$/i.exec(
      request.headers.get("authorization") ?? "",
    )?.[1];
    if (!supplied || !timingSafeEqual(expected, encoder.encode(supplied))) {
      return new Response(null, { status: 401, headers });
    }
    const job = request.headers.get("x-beauty-job");
    if (job !== "outbox" && job !== "sweep") {
      return new Response(null, { status: 400, headers });
    }
    try {
      const outbox = job === "outbox"
        ? await dispatchOutbox(store, handlers)
        : await store.sweep();
      const push = job === "outbox" && dispatchPush ? await dispatchPush() : {};
      const result = { ...outbox, ...push };
      log({ job, ...result });
      return Response.json(result, { headers });
    } catch {
      log({ job, status: "RETRY_REQUIRED" });
      return new Response(null, { status: 503, headers });
    }
  };
}
