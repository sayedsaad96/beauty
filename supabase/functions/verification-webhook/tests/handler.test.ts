import { equal } from "node:assert/strict";
import { callbackResult, createVerificationWebhook } from "../handler.ts";

const secret = "a".repeat(64);
const eventId = "90000000-0000-4000-8000-000000000001";
const sessionId = "fake-local:90000000-0000-4000-8000-000000000002";

async function signature(timestamp: string, body: string) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const result = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(`${timestamp}.${body}`),
  );
  return Array.from(
    new Uint8Array(result),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
}

async function request(
  body: object,
  options: { timestamp?: string; signature?: string } = {},
) {
  const raw = JSON.stringify(body);
  const timestamp = options.timestamp ?? String(Math.floor(Date.now() / 1000));
  const signed = options.signature ?? await signature(timestamp, raw);
  return new Request("http://localhost/verification-webhook", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-verification-timestamp": timestamp,
      "x-verification-signature": `sha256=${signed}`,
    },
    body: raw,
  });
}

function callback(overrides: Record<string, unknown> = {}) {
  return {
    external_event_id: eventId,
    provider_session_id: sessionId,
    liveness: "PASSED",
    face_match: "PASSED",
    reference_media_version: 1,
    assurance_level: "HIGH",
    checked_at: new Date().toISOString(),
    ...overrides,
  };
}

Deno.test("a signed fake callback records two passing signals only once", async () => {
  const recorded: unknown[] = [];
  const webhook = createVerificationWebhook({
    signingSecret: secret,
    record: (item, digest) => {
      recorded.push({ item, digest });
      return Promise.resolve();
    },
  });
  equal((await webhook(await request(callback()))).status, 200);
  equal(recorded.length, 1);
  equal(
    callbackResult(
      (recorded[0] as { item: Parameters<typeof callbackResult>[0] }).item,
    ),
    "PASSED",
  );
});

Deno.test("forged, stale, and unsigned callbacks have no record side effect", async () => {
  let count = 0;
  const webhook = createVerificationWebhook({
    signingSecret: secret,
    record: () => {
      count++;
      return Promise.resolve();
    },
  });
  const forged = await request(callback(), { signature: "b".repeat(64) });
  const stale = await request(callback(), {
    timestamp: String(Math.floor(Date.now() / 1000) - 301),
  });
  const unsigned = new Request("http://localhost/verification-webhook", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(callback()),
  });
  for (const item of [forged, stale, unsigned]) {
    equal((await webhook(item)).status, 401);
  }
  equal(count, 0);
});

Deno.test("fake callback requires both signed liveness and face-match signals", async () => {
  const recorded: Parameters<typeof callbackResult>[0][] = [];
  const webhook = createVerificationWebhook({
    signingSecret: secret,
    record: (item) => {
      recorded.push(item);
      return Promise.resolve();
    },
  });
  equal(
    (await webhook(await request(callback({ face_match: "FAILED" })))).status,
    200,
  );
  equal(recorded.length, 1);
  equal(callbackResult(recorded[0]), "FAILED");
  equal(
    (await webhook(await request(callback({ liveness: "CLIENT_PASSED" }))))
      .status,
    400,
  );
});

Deno.test("replayed callback stays a single provider-record operation", async () => {
  const seen = new Set<string>();
  const webhook = createVerificationWebhook({
    signingSecret: secret,
    record: (item) => {
      if (seen.has(item.external_event_id)) {
        return Promise.reject(new Error("deduplicated by database"));
      }
      seen.add(item.external_event_id);
      return Promise.resolve();
    },
  });
  const first = await request(callback());
  const second = await request(callback());
  equal((await webhook(first)).status, 200);
  equal((await webhook(second)).status, 503);
  equal(seen.size, 1);
});
