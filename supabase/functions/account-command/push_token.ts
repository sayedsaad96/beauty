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
