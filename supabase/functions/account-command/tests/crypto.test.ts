import { deepEqual, equal, notEqual, rejects } from "node:assert/strict";
import { createPushTokenProtector } from "../push_token.ts";

const hex = "17".repeat(32);
const token = "synthetic-device-token-unit";
const bytes = (value: string) =>
  Uint8Array.from(
    value.match(/../g) ?? [],
    (octet) => Number.parseInt(octet, 16),
  );

Deno.test("AT-40: AES-GCM uses fresh nonces and a stable SHA-256 fingerprint", async () => {
  const protect = createPushTokenProtector(hex);
  const first = await protect(token);
  const second = await protect(token);
  equal(first.token_fingerprint, second.token_fingerprint);
  const digest = new Uint8Array(
    await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token)),
  );
  deepEqual(bytes(first.token_fingerprint), digest);
  notEqual(first.token_ciphertext, second.token_ciphertext);
  const packed = bytes(first.token_ciphertext);
  equal(packed[0], 1);
  const key = await crypto.subtle.importKey(
    "raw",
    bytes(hex),
    "AES-GCM",
    false,
    ["decrypt"],
  );
  const algorithm = {
    name: "AES-GCM",
    iv: packed.slice(1, 13),
    additionalData: digest,
  };
  const plaintext = await crypto.subtle.decrypt(
    algorithm,
    key,
    packed.slice(13),
  );
  equal(new TextDecoder().decode(plaintext), token);
  const replaced = { ...algorithm, additionalData: new Uint8Array(32) };
  await rejects(crypto.subtle.decrypt(replaced, key, packed.slice(13)), {
    name: "OperationError",
  });
});

Deno.test("missing encryption material fails closed", async () => {
  await rejects(async () => await createPushTokenProtector("invalid")(token), {
    message: "PUSH_TOKEN_ENCRYPTION_UNAVAILABLE",
  });
});
