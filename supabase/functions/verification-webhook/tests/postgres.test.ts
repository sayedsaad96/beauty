import { equal } from "node:assert/strict";
import { createFakeVerificationProvider } from "../../_shared/adapters/verification/fake.ts";
import type { CommandDependencies } from "../../_shared/command.ts";
import {
  connectCommandDatabase,
  connectVerificationDatabase,
} from "../../_shared/db.ts";
import { createVerificationCommandCaller } from "../../verification-command/db.ts";
import { createVerificationCommandHandler } from "../../verification-command/handler.ts";
import { createVerificationResultRecorder } from "../db.ts";
import { createVerificationWebhook } from "../handler.ts";

const commandVariable = "TEST_VERIFICATION_COMMAND_DB_URL";
const verificationVariable = "TEST_VERIFICATION_EDGE_DB_URL";
const commandUrl =
  Deno.permissions.querySync({ name: "env", variable: commandVariable })
      .state === "granted"
    ? Deno.env.get(commandVariable)
    : undefined;
const verificationUrl =
  Deno.permissions.querySync({ name: "env", variable: verificationVariable })
      .state === "granted"
    ? Deno.env.get(verificationVariable)
    : undefined;
const model = "60500000-0000-4000-8000-000000000001";
const secret = "a".repeat(64);

async function signature(timestamp: string, body: string) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const bytes = new Uint8Array(
    await crypto.subtle.sign(
      "HMAC",
      key,
      new TextEncoder().encode(`${timestamp}.${body}`),
    ),
  );
  return Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join(
    "",
  );
}

Deno.test({
  name:
    "M6-09: local fake start and signed replayed webhook use isolated database roles",
  ignore: !commandUrl || !verificationUrl,
  async fn() {
    const commandEndpoint = new URL(commandUrl!);
    const verificationEndpoint = new URL(verificationUrl!);
    for (const endpoint of [commandEndpoint, verificationEndpoint]) {
      if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
        throw new Error("Expected disposable loopback databases");
      }
    }
    const commandDb = connectCommandDatabase(commandEndpoint.href);
    const verificationDb = connectVerificationDatabase(
      verificationEndpoint.href,
    );
    const authenticate: CommandDependencies["authenticate"] = () =>
      Promise.resolve({
        kind: "authenticated",
        actorId: model,
        aal: "aal1",
      });
    const start = createVerificationCommandHandler({
      authenticate,
      callCommand: createVerificationCommandCaller(
        commandDb,
        createFakeVerificationProvider({
          deploymentEnvironment: "local",
          syntheticFixtures: "true",
          projectUrl: "http://127.0.0.1:54321",
          databaseUrl: commandEndpoint.href,
        }),
      ),
      allowedOrigins: [],
      log: () => {},
    });
    const webhook = createVerificationWebhook({
      signingSecret: secret,
      record: createVerificationResultRecorder(verificationDb),
    });
    const request = {
      command: "verification.start",
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: null,
      expected_version: null,
      payload: {},
    };
    try {
      const startResponse = await start(
        new Request("https://local.example.invalid/verification", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: "Bearer model",
          },
          body: JSON.stringify(request),
        }),
      );
      const started = await startResponse.json();
      equal(startResponse.status, 200, started.error?.message_key);
      equal(started.state, "PENDING");
      const session = JSON.parse(started.next_action);
      const body = JSON.stringify({
        external_event_id: crypto.randomUUID(),
        provider_session_id: session.provider_session_id,
        reference_media_version:
          session.provider_payload.reference_media_version,
        liveness: "PASSED",
        face_match: "PASSED",
        assurance_level: "LOCAL_SYNTHETIC",
        evidence_ref: "fake_synthetic_gateway",
        checked_at: new Date().toISOString(),
      });
      const timestamp = String(Math.floor(Date.now() / 1000));
      const signed = await signature(timestamp, body);
      const callback = () =>
        new Request("http://127.0.0.1/verification-webhook", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            "x-verification-timestamp": timestamp,
            "x-verification-signature": `sha256=${signed}`,
          },
          body,
        });
      equal((await webhook(callback())).status, 200);
      equal((await webhook(callback())).status, 200);
      const forged = new Request("http://127.0.0.1/verification-webhook", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          "x-verification-timestamp": timestamp,
          "x-verification-signature": `sha256=${"b".repeat(64)}`,
        },
        body,
      });
      equal((await webhook(forged)).status, 401);
    } finally {
      await Promise.all([
        commandDb.end({ timeout: 2 }),
        verificationDb.end({ timeout: 2 }),
      ]);
    }
  },
});
