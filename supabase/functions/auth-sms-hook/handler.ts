import { isIP } from "node:net";
import { Webhook } from "npm:standardwebhooks@1.0.0";
import type { SmsProvider } from "../_shared/adapters/sms/provider.ts";
import { CommandError } from "../_shared/errors.ts";
import { readJsonText } from "../_shared/http_body.ts";

export interface OtpQuotaKeys {
  phoneKey: string;
  deviceKey: string | null;
  eventKey: string;
}

export type OtpOutcome = "SENT" | "FAILED" | "RATE_LIMITED";

interface SmsHookOptions {
  signingSecret: string;
  quotaSecret: string;
  provider?: SmsProvider;
  reserve?: (keys: OtpQuotaKeys) => Promise<void>;
  recordOutcome?: (eventKey: string, outcome: OtpOutcome) => Promise<void>;
  template?: string;
}

const defaultTemplate = "رمز التحقق في Beauty هو {otp}.";
const encoder = new TextEncoder();

export function smsHookError(status: number, message: string): Response {
  return Response.json({ error: { http_code: status, message } }, {
    status,
    headers: {
      "Cache-Control": "no-store",
      ...(status === 405 ? { Allow: "POST" } : {}),
    },
  });
}

function object(value: unknown): Record<string, unknown> | undefined {
  if (value !== null && typeof value === "object" && !Array.isArray(value)) {
    return value as Record<string, unknown>;
  }
}

function egyptianPhone(value: unknown): string | undefined {
  if (typeof value !== "string") return;
  // GoTrue can send its canonical digits without the E.164 plus sign.
  const phone = /^20[0-9]{10}$/.test(value) ? `+${value}` : value;
  if (/^\+20[0-9]{10}$/.test(phone)) return phone;
}

export function createSmsHook({
  signingSecret,
  quotaSecret,
  provider,
  reserve,
  recordOutcome,
  template = defaultTemplate,
}: SmsHookOptions): (request: Request) => Promise<Response> {
  if (
    template.length > 160 || template.split("{otp}").length !== 2 ||
    !/[\u0600-\u06ff]/.test(template)
  ) {
    throw new Error("Invalid Arabic OTP message template");
  }
  const verifier = new Webhook(signingSecret.replace(/^v1,/, ""));
  const quotaKey = crypto.subtle.importKey(
    "raw",
    encoder.encode(quotaSecret),
    {
      name: "HMAC",
      hash: "SHA-256",
    },
    false,
    ["sign"],
  );

  async function opaqueKey(kind: string, value: string): Promise<string> {
    const result = await crypto.subtle.sign(
      "HMAC",
      await quotaKey,
      encoder.encode(`${kind}:${value}`),
    );
    return Array.from(
      new Uint8Array(result),
      (byte) => byte.toString(16).padStart(2, "0"),
    ).join("");
  }

  return async (request) => {
    if (request.method !== "POST") {
      return smsHookError(405, "METHOD_NOT_ALLOWED");
    }
    const eventId = request.headers.get("webhook-id");
    const timestamp = request.headers.get("webhook-timestamp");
    const signature = request.headers.get("webhook-signature");
    if (
      !eventId || !/^[\w-]{1,128}$/.test(eventId) || !timestamp ||
      !/^[0-9]{1,13}$/.test(timestamp) || !signature
    ) {
      return smsHookError(401, "INVALID_SMS_HOOK_SIGNATURE");
    }

    let rawBody: string;
    try {
      rawBody = await readJsonText(request);
    } catch (error) {
      return smsHookError(
        error instanceof CommandError ? error.status : 400,
        "INVALID_SMS_HOOK_BODY",
      );
    }
    let event: Record<string, unknown> | undefined;
    try {
      event = object(
        verifier.verify(rawBody, Object.fromEntries(request.headers)),
      );
    } catch (error) {
      if (error instanceof SyntaxError) {
        return smsHookError(400, "INVALID_SMS_HOOK_BODY");
      }
      return smsHookError(401, "INVALID_SMS_HOOK_SIGNATURE");
    }

    const sms = object(event?.sms);
    const recipient = egyptianPhone(
      sms?.phone === undefined ? object(event?.user)?.phone : sms.phone,
    );
    const otp = sms?.otp;
    if (!recipient || typeof otp !== "string" || !/^[0-9]{6}$/.test(otp)) {
      return smsHookError(400, "INVALID_SMS_HOOK_PAYLOAD");
    }
    if (!provider || !reserve) {
      return smsHookError(503, "PROVIDER_NOT_CONFIGURED");
    }
    // Use the signed IP signal when GoTrue supplies it. A changing User-Agent
    // cannot reset the limit, and proxy headers do not become a device signal.
    const ip = object(event?.metadata)?.ip_address;
    let eventKey: string | undefined;
    async function record(outcome: OtpOutcome) {
      if (!eventKey || !recordOutcome) return;
      try {
        await recordOutcome(eventKey, outcome);
      } catch {
        console.warn("SMS outcome telemetry unavailable");
      }
    }
    try {
      if (provider.allowsRecipient?.(recipient) === false) {
        return smsHookError(403, "SMS_TEST_RECIPIENT_NOT_ALLOWED");
      }
      const [phoneKey, deviceKey, eventReference] = await Promise.all([
        opaqueKey("phone", recipient),
        typeof ip === "string" && isIP(ip)
          ? opaqueKey("device", ip.toLowerCase())
          : null,
        opaqueKey("event", eventId),
      ]);
      eventKey = eventReference;
      await reserve({ phoneKey, deviceKey, eventKey });
    } catch (error) {
      if (error instanceof CommandError && error.code === "RATE_LIMITED") {
        await record("RATE_LIMITED");
        return smsHookError(429, "OTP_RATE_LIMIT_EXCEEDED");
      }
      if (
        error instanceof CommandError &&
        error.messageKey === "SMS_EVENT_ALREADY_CLAIMED"
      ) {
        return smsHookError(409, "SMS_EVENT_ALREADY_CLAIMED");
      }
      await record("FAILED");
      return smsHookError(503, "SMS_QUOTA_UNAVAILABLE");
    }

    try {
      await provider.send(recipient, template.replace("{otp}", otp));
    } catch {
      await record("FAILED");
      return smsHookError(503, "SMS_DELIVERY_UNAVAILABLE");
    }
    await record("SENT");
    return Response.json({}, { headers: { "Cache-Control": "no-store" } });
  };
}
