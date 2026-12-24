export type AttributionClaims =
  & {
    brand_id: string;
    issued_at: number;
    expires_at: number;
    campaign?: string;
  }
  & ({ kind: "DISCOVERY"; share_link_id?: never } | {
    kind: "SHARE_LINK";
    share_link_id: string;
  });

const uuid =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const encoder = new TextEncoder();
const decoder = new TextDecoder("utf-8", { fatal: true });

function encode(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes)).replaceAll("+", "-")
    .replaceAll("/", "_").replace(/=+$/, "");
}

function decode(value: string): Uint8Array<ArrayBuffer> {
  if (!/^[0-9a-z_-]+$/i.test(value)) {
    throw new Error("Invalid attribution encoding");
  }
  const bytes = Uint8Array.from(
    atob(value.replaceAll("-", "+").replaceAll("_", "/")),
    (character) => character.charCodeAt(0),
  );
  if (encode(bytes) !== value) throw new Error("Invalid attribution encoding");
  return bytes;
}

function claimsAreValid(value: unknown): value is AttributionClaims {
  if (!value || typeof value !== "object" || Array.isArray(value)) return false;
  const { brand_id, kind, share_link_id, campaign, issued_at, expires_at } =
    value as Record<string, unknown>;
  return Object.keys(value).every((key) =>
    ["brand_id", "kind", "share_link_id", "campaign", "issued_at", "expires_at"]
      .includes(key)
  ) &&
    typeof brand_id === "string" && uuid.test(brand_id) &&
    (kind === "DISCOVERY" && share_link_id === undefined ||
      kind === "SHARE_LINK" && typeof share_link_id === "string" &&
        uuid.test(share_link_id)) &&
    (campaign === undefined ||
      typeof campaign === "string" && /^[\w-]{1,80}$/.test(campaign)) &&
    typeof issued_at === "number" && typeof expires_at === "number" &&
    Number.isSafeInteger(issued_at) && Number.isSafeInteger(expires_at) &&
    issued_at > 0 && expires_at > issued_at;
}

export function createAttributionSigner(secret: string) {
  if (!/^[0-9a-f]{64}$/i.test(secret)) {
    throw new Error("Invalid attribution key configuration");
  }
  const bytes = Uint8Array.from(
    secret.match(/../g)!,
    (part) => parseInt(part, 16),
  );
  const key = crypto.subtle.importKey(
    "raw",
    bytes,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"],
  );
  const signatureData = (payload: string) =>
    encoder.encode(`beauty-attribution.v1.${payload}`);

  // If the brand must be resolved in SQL, pass these claims only to a trusted
  // command that checks its own brand ID before using the attribution.
  async function readSignedClaims(
    token: unknown,
    now = Math.floor(Date.now() / 1000),
  ): Promise<AttributionClaims | null> {
    if (
      typeof token !== "string" || token.length > 2048 ||
      !Number.isSafeInteger(now)
    ) return null;
    const parts = token.split(".");
    if (parts.length !== 3 || parts[0] !== "v1") return null;
    const [, payload, signature] = parts;
    try {
      const digest = decode(signature);
      if (
        digest.length !== 32 || !await crypto.subtle.verify(
          "HMAC",
          await key,
          digest,
          signatureData(payload),
        )
      ) return null;
      const claims: unknown = JSON.parse(decoder.decode(decode(payload)));
      if (
        !claimsAreValid(claims) || claims.issued_at > now ||
        claims.expires_at <= now
      ) return null;
      return claims;
    } catch {
      return null;
    }
  }

  return {
    async issue(claims: unknown): Promise<string> {
      if (!claimsAreValid(claims)) {
        throw new Error("Invalid attribution claims");
      }
      const payload = encode(encoder.encode(JSON.stringify(claims)));
      const signature = await crypto.subtle.sign(
        "HMAC",
        await key,
        signatureData(payload),
      );
      return `v1.${payload}.${encode(new Uint8Array(signature))}`;
    },

    async verify(
      token: unknown,
      brandId: string,
      now = Math.floor(Date.now() / 1000),
    ): Promise<AttributionClaims | null> {
      if (!uuid.test(brandId)) return null;
      const claims = await readSignedClaims(token, now);
      return claims?.brand_id.toLowerCase() === brandId.toLowerCase()
        ? claims
        : null;
    },
    readSignedClaims,
  };
}
