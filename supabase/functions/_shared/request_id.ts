const UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export function isRequestId(candidate: unknown): candidate is string {
  return typeof candidate === "string" && candidate.length === 36 &&
    UUID.test(candidate);
}

export function requestId(candidate: string | null | undefined): string {
  return isRequestId(candidate) ? candidate : crypto.randomUUID();
}
