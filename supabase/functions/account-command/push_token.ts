import { CommandError } from "../_shared/errors.ts";

function hex(bytes: Uint8Array): string {
  return Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join(
    "",
  );
}

export function createPushTokenProtector(keyHex?: string) {
  let encryptionKey: Promise<CryptoKey> | undefined;
  return async (token: string) => {
    if (!keyHex || !/^[a-fA-F0-9]{64}$/.test(keyHex)) {
      throw new CommandError(
        "CONFLICT_RETRY",
        "PUSH_TOKEN_ENCRYPTION_UNAVAILABLE",
        503,
      );
    }
    encryptionKey ??= crypto.subtle.importKey(
      "raw",
      Uint8Array.from(
        keyHex.match(/../g)!,
        (byte) => Number.parseInt(byte, 16),
      ),
      "AES-GCM",
      false,
      ["encrypt"],
    );
    const plaintext = new TextEncoder().encode(token);
    const digest = new Uint8Array(
      await crypto.subtle.digest("SHA-256", plaintext),
    );
    const nonce = crypto.getRandomValues(new Uint8Array(12));
    const ciphertext = new Uint8Array(
      await crypto.subtle.encrypt(
        {
          name: "AES-GCM",
          iv: nonce,
          additionalData: digest,
        },
        await encryptionKey,
        plaintext,
      ),
    );

    // The first byte identifies the format. Web Crypto appends the GCM tag.
    const packed = new Uint8Array(1 + nonce.length + ciphertext.length);
    packed[0] = 1;
    packed.set(nonce, 1);
    packed.set(ciphertext, 1 + nonce.length);
    return { token_fingerprint: hex(digest), token_ciphertext: hex(packed) };
  };
}

export function createPushTokenReader(keyHex: string) {
  if (!/^[a-fA-F0-9]{64}$/.test(keyHex)) {
    throw new Error("Invalid push token key");
  }
  const fromHex = (value: string) =>
    Uint8Array.from(
      value.match(/../g) ?? [],
      (byte) => Number.parseInt(byte, 16),
    );
  let key: Promise<CryptoKey> | undefined;
  return async (tokenCiphertext: string, fingerprint: string) => {
    if (
      !/^01(?:[a-f0-9]{2}){29,}$/i.test(tokenCiphertext) ||
      !/^[a-f0-9]{64}$/i.test(fingerprint)
    ) throw new Error("Invalid stored push token");
    const packed = fromHex(tokenCiphertext);
    key ??= crypto.subtle.importKey("raw", fromHex(keyHex), "AES-GCM", false, [
      "decrypt",
    ]);
    const token = await crypto.subtle.decrypt(
      {
        name: "AES-GCM",
        iv: packed.subarray(1, 13),
        additionalData: fromHex(fingerprint),
      },
      await key,
      packed.subarray(13),
    );
    return new TextDecoder().decode(token);
  };
}
