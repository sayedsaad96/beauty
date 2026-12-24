import { Buffer } from "node:buffer";
import { deepEqual, equal, rejects } from "node:assert/strict";
import {
  createPushTokenProtector,
  createPushTokenReader,
} from "../../../account-command/push_token.ts";
import { FakePush } from "./FakePush.ts";
import { FcmHttpV1 } from "./FcmHttpV1.ts";

Deno.test("the verifier reads registered tokens and rejects the wrong fingerprint", async () => {
  const key = "ab".repeat(32);
  const protector = createPushTokenProtector(key);
  const read = createPushTokenReader(key);
  const result = await protector("synthetic device token");
  equal(
    await read(result.token_ciphertext, result.token_fingerprint),
    "synthetic device token",
  );
  await rejects(() => read(result.token_ciphertext, "ab".repeat(32)));
});

Deno.test("FCM uses service account OAuth, caches access tokens and recognizes only explicit unregistration", async () => {
  const keys = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: Uint8Array.of(1, 0, 1),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  ) as CryptoKeyPair;
  const privateBytes = await crypto.subtle.exportKey("pkcs8", keys.privateKey);
  const serviceAccount = JSON.stringify({
    project_id: "beauty-test",
    client_email: "fixture@beauty-test.iam.gserviceaccount.com",
    private_key: "-----BEGIN PRIVATE KEY-----\n" +
      Buffer.from(privateBytes).toString("base64") +
      "\n-----END PRIVATE KEY-----\n",
  });
  let oauthCalls = 0;
  const deviceMessage = {
    token: "synthetic",
    title: "بيوتي",
    body: "لديك تحديث جديد",
    notificationId: crypto.randomUUID(),
  };
  const request: typeof fetch = async (url, init) => {
    if (url === "https://oauth2.googleapis.com/token") {
      oauthCalls++;
      const params = init?.body as URLSearchParams;
      const [header, claims, signature] = params.get("assertion")!.split(".");
      const parsed = JSON.parse(Buffer.from(claims, "base64url").toString());
      equal(parsed.aud, url);
      equal(parsed.scope, "https://www.googleapis.com/auth/firebase.messaging");
      equal(parsed.iss, "fixture@beauty-test.iam.gserviceaccount.com");
      equal(
        await crypto.subtle.verify(
          "RSASSA-PKCS1-v1_5",
          keys.publicKey,
          Uint8Array.from(Buffer.from(signature, "base64url")),
          new TextEncoder().encode(header + "." + claims),
        ),
        true,
      );
      return Response.json({
        access_token: "fixture-access",
        expires_in: 3600,
      });
    }
    equal(
      url,
      "https://fcm.googleapis.com/v1/projects/beauty-test/messages:send",
    );
    equal(
      new Headers(init?.headers).get("authorization"),
      "Bearer fixture-access",
    );
    const { message } = JSON.parse(String(init?.body));
    deepEqual(message.data, { notification_id: deviceMessage.notificationId });
    if (message.token === "stale") {
      return Response.json({
        error: {
          details: [{
            "@type": "type.googleapis.com/google.firebase.fcm.v1.FcmError",
            errorCode: "UNREGISTERED",
          }],
        },
      }, { status: 404 });
    }
    if (message.token === "wrong-project") {
      return Response.json({ error: { status: "NOT_FOUND" } }, { status: 404 });
    }
    return Response.json({ name: "fixture-message" });
  };

  const provider = new FcmHttpV1(serviceAccount, request);
  equal(await provider.send(deviceMessage), "sent");
  equal(
    await provider.send({ ...deviceMessage, token: "stale" }),
    "unregistered",
  );
  await rejects(() =>
    provider.send({ ...deviceMessage, token: "wrong-project" })
  );
  equal(oauthCalls, 1);
  const fake = new FakePush(new Set(["stale"]));
  equal(await fake.send({ ...deviceMessage, token: "stale" }), "unregistered");
  equal(fake.sent.length, 1);
});
