import { Buffer } from "node:buffer";
import type { PushAdapter, PushMessage, PushResult } from "./PushAdapter.ts";

const tokenEndpoint = "https://oauth2.googleapis.com/token";
const scope = "https://www.googleapis.com/auth/firebase.messaging";
const signingAlgorithm = "RSASSA-PKCS1-v1_5";

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

export class FcmHttpV1 implements PushAdapter {
  private readonly account: ServiceAccount;
  private key?: Promise<CryptoKey>;
  private accessToken?: { value: string; expiresAt: number };
  private refresh?: Promise<string>;

  constructor(
    config: string,
    private readonly request: typeof fetch = fetch,
  ) {
    const account: Partial<ServiceAccount> | null = JSON.parse(config);
    if (
      typeof account?.project_id !== "string" ||
      !/^[a-z][a-z0-9-]{4,29}$/.test(account.project_id) ||
      typeof account.client_email !== "string" ||
      !/^[^@\s]+@[^@\s]+\.iam\.gserviceaccount\.com$/.test(
        account.client_email,
      ) ||
      typeof account.private_key !== "string" ||
      !/^-----BEGIN PRIVATE KEY-----\s+[A-Za-z0-9+/=\s]+-----END PRIVATE KEY-----\s*$/
        .test(
          account.private_key,
        )
    ) throw new Error("Invalid FCM configuration");
    this.account = account as ServiceAccount;
  }

  private token(): Promise<string> {
    if (this.accessToken && this.accessToken.expiresAt > Date.now() + 60_000) {
      return Promise.resolve(this.accessToken.value);
    }
    this.refresh ??= this.exchange().finally(() => this.refresh = undefined);
    return this.refresh;
  }

  private async exchange(): Promise<string> {
    const now = Math.floor(Date.now() / 1000);
    const header = Buffer.from(JSON.stringify({ alg: "RS256", typ: "JWT" }))
      .toString("base64url");
    const claims = Buffer.from(JSON.stringify({
      iss: this.account.client_email,
      aud: tokenEndpoint,
      scope,
      iat: now,
      exp: now + 3600,
    })).toString("base64url");
    this.key ??= crypto.subtle.importKey(
      "pkcs8",
      Uint8Array.from(Buffer.from(
        this.account.private_key.replace(/-----[^-]+-----|\s/g, ""),
        "base64",
      )),
      { name: signingAlgorithm, hash: "SHA-256" },
      false,
      ["sign"],
    );
    const unsigned = header + "." + claims;
    const signature = await crypto.subtle.sign(
      signingAlgorithm,
      await this.key,
      new TextEncoder().encode(unsigned),
    );
    const response = await this.request(tokenEndpoint, {
      method: "POST",
      redirect: "error",
      signal: AbortSignal.timeout(4000),
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion: unsigned + "." +
          Buffer.from(signature).toString("base64url"),
      }),
    });
    if (!response.ok) throw new Error("FCM authorization unavailable");

    const value: { access_token?: unknown; expires_in?: unknown } =
      await response.json();
    if (
      typeof value.access_token !== "string" || !value.access_token ||
      typeof value.expires_in !== "number" ||
      !Number.isFinite(value.expires_in) ||
      value.expires_in <= 0
    ) throw new Error("Invalid FCM authorization response");
    this.accessToken = {
      value: value.access_token,
      expiresAt: now * 1000 + value.expires_in * 1000,
    };
    return this.accessToken.value;
  }

  async send(message: PushMessage): Promise<PushResult> {
    const token = await this.token();
    const response = await this.request(
      "https://fcm.googleapis.com/v1/projects/" + this.account.project_id +
        "/messages:send",
      {
        method: "POST",
        headers: {
          Authorization: "Bearer " + token,
          "Content-Type": "application/json",
        },
        redirect: "error",
        signal: AbortSignal.timeout(4000),
        body: JSON.stringify({
          message: {
            token: message.token,
            notification: { title: message.title, body: message.body },
            data: { notification_id: message.notificationId },
          },
        }),
      },
    );
    if (response.ok) {
      await response.body?.cancel();
      return "sent";
    }
    if (response.status === 401) this.accessToken = undefined;
    if (response.status === 404) {
      const body: { error?: { details?: unknown } } = await response.json();
      if (
        Array.isArray(body.error?.details) &&
        body.error.details.some((detail) =>
          detail?.["@type"] ===
            "type.googleapis.com/google.firebase.fcm.v1.FcmError" &&
          detail.errorCode === "UNREGISTERED"
        )
      ) return "unregistered";
    } else {
      await response.body?.cancel();
    }
    throw new Error("FCM rejected the push request");
  }
}
