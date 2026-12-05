import { CommandError } from "./errors.ts";

export function anonymousRateLimit(
  maxRequests: number,
  windowMs: number,
  now: () => number = Date.now,
): () => void {
  let resetsAt = 0;
  let requests = 0;
  return () => {
    const current = now();
    if (current >= resetsAt) {
      resetsAt = current + windowMs;
      requests = 0;
    }
    if (requests >= maxRequests) {
      throw new CommandError("RATE_LIMITED", "RATE_LIMITED");
    }
    requests++;
  };
}
