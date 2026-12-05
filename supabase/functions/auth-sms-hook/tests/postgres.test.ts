import { deepEqual, equal } from "node:assert/strict";
import { Webhook } from "npm:standardwebhooks@1.0.0";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createSmsHook } from "../handler.ts";
import { createOtpReservation } from "../quota.ts";

const envKey = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable: envKey }).state ===
      "granted"
    ? Deno.env.get(envKey)
    : undefined;

Deno.test({
  name:
    "AT-42: separately pooled SMS hooks apply one atomic phone quota and reject replay",
  ignore: !databaseUrl,
  async fn() {
    const first = connectCommandDatabase(databaseUrl!);
    const second = connectCommandDatabase(databaseUrl!);
    const signingSecret = `whsec_${
      btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))))
    }`;
    const quotaSecret = crypto.randomUUID();
    const signer = new Webhook(signingSecret);
    let calls = 0;
    const hook = (sql: ReturnType<typeof connectCommandDatabase>) =>
      createSmsHook({
        signingSecret,
        quotaSecret,
        reserve: createOtpReservation(sql),
        provider: {
          send: () => {
            calls++;
            return Promise.resolve();
          },
        },
      });
    const one = hook(first);
    const two = hook(second);
    const body = JSON.stringify({
      sms: { phone: "+201012345678", otp: "001234" },
    });
    function request(id = crypto.randomUUID()) {
      const now = new Date();
      return new Request("http://127.0.0.1/auth-sms-hook", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          "webhook-id": id,
          "webhook-timestamp": String(Math.floor(now.getTime() / 1000)),
          "webhook-signature": signer.sign(id, now, body),
        },
        body,
      });
    }
    try {
      for (let i = 0; i < 4; i++) equal((await one(request())).status, 200);
      const idOne = crypto.randomUUID();
      const idTwo = crypto.randomUUID();
      const [a, b] = await Promise.all([
        one(request(idOne)),
        two(request(idTwo)),
      ]);
      deepEqual([a.status, b.status].sort(), [200, 429]);
      equal(calls, 5);
      const replay = await two(request(a.status === 200 ? idOne : idTwo));
      equal(replay.status, 409);
      equal(calls, 5);
    } finally {
      await Promise.all([
        first.end({ timeout: 2 }),
        second.end({ timeout: 2 }),
      ]);
    }
  },
});
