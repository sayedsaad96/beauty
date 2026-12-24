import { timingSafeEqual } from "node:crypto";
import {
  resultFromSignals,
  type VerificationSignal,
} from "../_shared/adapters/verification/provider.ts";
import { CommandError } from "../_shared/errors.ts";
import { readJsonText } from "../_shared/http_body.ts";

export interface VerificationCallback {
  external_event_id: string;
  provider_session_id: string;
  liveness: VerificationSignal;
  face_match: VerificationSignal;
  reference_media_version: number;
  assurance_level?: string;
  evidence_ref?: string;
  checked_at: string;
}

export function callbackResult(callback: VerificationCallback) {
  return resultFromSignals(callback.liveness, callback.face_match);
}

export interface VerificationWebhookOptions {
  signingSecret: string;
  record(callback: VerificationCallback, payloadHash: string): Promise<void>;
  now?: () => number;
}

const timestampMaximumSkewSeconds = 5 * 60;
const encoder = new TextEncoder();

export function webhookError(status: number, message: string): Response {
  return Response.json({ error: { http_code: status, message } }, {
    status,
    headers: {
      "Cache-Control": "no-store",
      ...(status === 405 ? { Allow: "POST" } : {}),
    },
  });
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function parseCallback(value: unknown): VerificationCallback | undefined {
  if (
    !isRecord(value) || Object.keys(value).length < 3 ||
    Object.keys(value).some((key) =>
      ![
        "external_event_id",
        "provider_session_id",
        "liveness",
        "face_match",
        "reference_media_version",
        "assurance_level",
        "evidence_ref",
        "checked_at",
      ].includes(key)
    )
  ) return;
  const externalEventId = value.external_event_id;
  const providerSessionId = value.provider_session_id;
  const liveness = value.liveness;
  const faceMatch = value.face_match;
  const referenceMediaVersion = value.reference_media_version;
  const assuranceLevel = value.assurance_level;
  const evidenceRef = value.evidence_ref;
  const checkedAt = value.checked_at;
  if (
    typeof externalEventId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(externalEventId) ||
    typeof providerSessionId !== "string" ||
    !/^fake-local:[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(providerSessionId) ||
    (liveness !== "PASSED" && liveness !== "FAILED") ||
    (faceMatch !== "PASSED" && faceMatch !== "FAILED") ||
    (typeof referenceMediaVersion !== "number" ||
      !Number.isSafeInteger(referenceMediaVersion) ||
      referenceMediaVersion < 1 || referenceMediaVersion > 2_147_483_647) ||
    (assuranceLevel !== undefined &&
      (typeof assuranceLevel !== "string" ||
        !/^[A-Z0-9_]{1,64}$/.test(assuranceLevel))) ||
    (evidenceRef !== undefined &&
      (typeof evidenceRef !== "string" ||
        !/^[A-Za-z0-9._:-]{1,256}$/.test(evidenceRef))) ||
    (typeof checkedAt !== "string" ||
      !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|[+-]\d{2}:\d{2})$/
        .test(checkedAt))
  ) return;
  return {
    external_event_id: externalEventId,
    provider_session_id: providerSessionId,
    liveness,
    face_match: faceMatch,
    reference_media_version: referenceMediaVersion,
    ...(assuranceLevel === undefined
      ? {}
      : { assurance_level: assuranceLevel }),
    ...(evidenceRef === undefined ? {} : { evidence_ref: evidenceRef }),
    checked_at: checkedAt,
  };
}

function hex(bytes: ArrayBuffer): string {
  return Array.from(
    new Uint8Array(bytes),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
}

async function hmac(secret: string, value: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  return hex(await crypto.subtle.sign("HMAC", key, encoder.encode(value)));
}

async function hash(value: string): Promise<string> {
  return hex(await crypto.subtle.digest("SHA-256", encoder.encode(value)));
}

export function createVerificationWebhook(
  { signingSecret, record, now = () => Date.now() }: VerificationWebhookOptions,
): (request: Request) => Promise<Response> {
  if (!/^[a-f0-9]{64}$/i.test(signingSecret)) {
    throw new Error("Invalid verification webhook signing secret");
  }
  return async (request) => {
    if (request.method !== "POST") {
      return webhookError(405, "METHOD_NOT_ALLOWED");
    }
    const timestamp = request.headers.get("x-verification-timestamp");
    const signature = request.headers.get("x-verification-signature");
    if (
      !timestamp || !/^\d{10}$/.test(timestamp) || !signature ||
      !/^sha256=[a-f0-9]{64}$/i.test(signature) ||
      Math.abs(now() - Number(timestamp) * 1000) >
        timestampMaximumSkewSeconds * 1000
    ) {
      return webhookError(401, "INVALID_VERIFICATION_SIGNATURE");
    }
    let rawBody: string;
    try {
      rawBody = await readJsonText(request);
    } catch (error) {
      return webhookError(
        error instanceof CommandError ? error.status : 400,
        "INVALID_VERIFICATION_BODY",
      );
    }
    const expected = await hmac(signingSecret, `${timestamp}.${rawBody}`);
    const supplied = signature.slice("sha256=".length).toLowerCase();
    if (
      !timingSafeEqual(encoder.encode(expected), encoder.encode(supplied))
    ) return webhookError(401, "INVALID_VERIFICATION_SIGNATURE");
    let callback: VerificationCallback | undefined;
    try {
      callback = parseCallback(JSON.parse(rawBody));
    } catch {
      // Falls through to the uniform malformed payload response.
    }
    if (!callback) return webhookError(400, "INVALID_VERIFICATION_PAYLOAD");
    try {
      await record(callback, await hash(rawBody));
    } catch (error) {
      if (
        error instanceof CommandError &&
        (error.code === "CONFLICT_RETRY" || error.code === "NOT_FOUND")
      ) return webhookError(error.status, error.messageKey);
      if (error instanceof CommandError) {
        return webhookError(422, error.messageKey);
      }
      return webhookError(503, "VERIFICATION_RECORD_UNAVAILABLE");
    }
    return Response.json({}, { headers: { "Cache-Control": "no-store" } });
  };
}
