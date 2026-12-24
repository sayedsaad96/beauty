// Webhook and provider doubles implement async production interfaces.
// deno-lint-ignore-file require-await
import { Webhook } from "npm:standardwebhooks@1.0.0";
import { CommandError } from "../../_shared/errors.ts";
import { createSmsHook } from "../handler.ts";

const secret = "whsec_" + btoa("0123456789abcdef0123456789abcdef");
const signingSecret = `v1,${secret}`;
const phone = "+201012345678";
const otp = "001234";

function assert(
  condition: unknown,
  message = "assertion failed",
): asserts condition {
  if (!condition) throw new Error(message);
}

function fixture() {
  const sent: Array<{ phone: string; message: string }> = [];
  const reserved: Array<
    { phoneKey: string; deviceKey: string | null; eventKey: string }
  > = [];
  const deps = {
    signingSecret,
    quotaSecret: "a separate quota secret",
    provider: {
      async send(phone: string, message: string) {
        sent.push({ phone, message });
      },
    },
    async reserve(
      keys: { phoneKey: string; deviceKey: string | null; eventKey: string },
    ) {
      reserved.push(keys);
    },
  };
  return { deps, sent, reserved };
}

function request(
  payload: unknown = { user: { phone }, sms: { otp } },
  options: { id?: string; timestamp?: Date; secret?: string } = {},
) {
  const body = JSON.stringify(payload);
  const id = options.id ?? "msg_test_123";
  const timestamp = options.timestamp ?? new Date();
  const signature = new Webhook(options.secret ?? secret).sign(
    id,
    timestamp,
    body,
  );
  return new Request("http://localhost/hook", {
    method: "POST",
    body,
    headers: {
      "content-type": "application/json",
      "webhook-id": id,
      "webhook-timestamp": String(Math.floor(timestamp.getTime() / 1000)),
      "webhook-signature": signature,
    },
  });
}

Deno.test("signed GoTrue payload sends the exact leading-zero OTP and reserves opaque keys", async () => {
  const { deps, sent, reserved } = fixture();
  const response = await createSmsHook(deps)(
    request({ user: { phone: phone.slice(1) }, sms: { otp } }),
  );
  assert(response.status === 200, `status ${response.status}`);
  assert(JSON.stringify(await response.json()) === "{}");
  assert(sent.length === 1 && sent[0].phone === phone);
  assert(sent[0].message.includes(otp));
  assert(
    /[\u0600-\u06ff]/.test(sent[0].message),
    "message must use Arabic template",
  );
  assert(reserved.length === 1);
  assert(reserved[0].phoneKey && reserved[0].eventKey);
  assert(!JSON.stringify(reserved).includes(phone));
  assert(!JSON.stringify(reserved).includes("msg_test_123"));
  assert(reserved[0].deviceKey === null);
});

Deno.test("OTP outcome telemetry receives an opaque receipt after a signed send", async () => {
  const { deps, reserved } = fixture();
  const recorded: unknown[] = [];
  const response = await createSmsHook({
    ...deps,
    async recordOutcome(eventKey, outcome) {
      recorded.push({ eventKey, outcome });
    },
  })(request());
  assert(response.status === 200);
  assert(
    JSON.stringify(recorded) === JSON.stringify([
      { eventKey: reserved[0].eventKey, outcome: "SENT" },
    ]),
  );
  assert(!JSON.stringify(recorded).includes(phone));
  assert(!JSON.stringify(recorded).includes(otp));
});

Deno.test("signed metadata supplies a stable opaque device key, including IP alone", async () => {
  const { deps, reserved } = fixture();
  const handler = createSmsHook(deps);
  for (
    const [id, metadata] of [
      ["a", { ip_address: "192.0.2.1", user_agent: "test-agent" }],
      ["b", { ip_address: "192.0.2.1", user_agent: "test-agent" }],
      ["c", { ip_address: "192.0.2.1" }],
    ] as const
  ) {
    const response = await handler(
      request({ user: { phone }, sms: { otp }, metadata }, { id }),
    );
    assert(response.status === 200);
  }
  assert(
    reserved[0].deviceKey && reserved[0].deviceKey === reserved[1].deviceKey,
  );
  assert(
    !reserved[0].deviceKey.includes("192.0.2.1") &&
      !reserved[0].deviceKey.includes("test-agent"),
  );
  assert(
    reserved[2].deviceKey === reserved[0].deviceKey,
    "a changed or absent User-Agent cannot reset the device quota",
  );
});

Deno.test("signed sms.phone takes precedence over the user phone", async () => {
  const { deps, sent } = fixture();
  const destination = "+201112345678";
  const response = await createSmsHook(deps)(
    request({ user: { phone }, sms: { phone: destination, otp } }),
  );
  assert(response.status === 200);
  assert(sent.length === 1 && sent[0].phone === destination);
});

Deno.test("untrusted headers and user metadata cannot supply a device key", async () => {
  const { deps, reserved } = fixture();
  const req = request({
    user: {
      phone,
      user_metadata: { ip_address: "192.0.2.1", user_agent: "agent" },
    },
    sms: { otp },
  });
  req.headers.set("x-forwarded-for", "192.0.2.1");
  req.headers.set("user-agent", "agent");
  assert((await createSmsHook(deps)(req)).status === 200);
  assert(reserved[0].deviceKey === null);
});

Deno.test("invalid, stale, and absent signatures have no side effects", async () => {
  const { deps, sent, reserved } = fixture();
  const handler = createSmsHook(deps);
  const bad = request(undefined, {
    secret: "whsec_" + btoa("different-secret-32-bytes-long!!!"),
  });
  const stale = request(undefined, {
    timestamp: new Date(Date.now() - 10 * 60_000),
  });
  const unsigned = new Request("http://localhost/hook", {
    method: "POST",
    body: JSON.stringify({ user: { phone }, sms: { otp } }),
  });
  for (const req of [bad, stale, unsigned]) {
    assert((await handler(req)).status === 401);
  }
  assert(sent.length === 0 && reserved.length === 0);
});

Deno.test("invalid signed payloads are rejected before reservation", async () => {
  const { deps, sent, reserved } = fixture();
  const handler = createSmsHook(deps);
  for (
    const payload of [
      { user: { phone: "+15551234567" }, sms: { otp } },
      { user: { phone }, sms: { phone: "+15551234567", otp } },
      { user: {}, sms: { otp } },
      { user: { phone }, sms: {} },
      {},
    ]
  ) {
    assert((await handler(request(payload))).status === 400);
  }
  assert(sent.length === 0 && reserved.length === 0);
});

Deno.test("quota denial prevents provider calls", async () => {
  const { deps, sent } = fixture();
  deps.reserve = async () => {
    throw new CommandError("RATE_LIMITED", "RATE_LIMITED");
  };
  assert((await createSmsHook(deps)(request())).status === 429);
  assert(sent.length === 0);
});

Deno.test("replayed event is rejected before a second provider call", async () => {
  const { deps, sent } = fixture();
  const events = new Set<string>();
  deps.reserve = async ({ eventKey }) => {
    if (events.has(eventKey)) {
      throw new CommandError("VALIDATION_ERROR", "SMS_EVENT_ALREADY_CLAIMED");
    }
    events.add(eventKey);
  };
  const handler = createSmsHook(deps);
  assert((await handler(request())).status === 200);
  assert((await handler(request())).status === 409);
  assert(sent.length === 1);
});

Deno.test("provider and reservation failures return sanitized 503 responses", async () => {
  for (const source of ["provider", "reserve"] as const) {
    const { deps } = fixture();
    const failure = async () => {
      throw new Error(`sensitive ${phone} ${otp}`);
    };
    if (source === "provider") deps.provider.send = failure;
    else deps.reserve = failure;
    const response = await createSmsHook(deps)(request());
    const body = await response.text();
    assert(response.status === 503, `${source}: ${response.status}`);
    assert(!body.includes(phone) && !body.includes(otp));
  }
});

Deno.test("unsupported methods return 405", async () => {
  const { deps } = fixture();
  assert(
    (await createSmsHook(deps)(
      new Request("http://localhost/hook", { method: "GET" }),
    )).status === 405,
  );
});

Deno.test("an unconfigured provider fails before spending quota", async () => {
  const { deps, reserved } = fixture();
  const response = await createSmsHook({ ...deps, provider: undefined })(
    request(),
  );
  assert(response.status === 503);
  assert((await response.json()).error.message === "PROVIDER_NOT_CONFIGURED");
  assert(reserved.length === 0);
});

Deno.test("the configured Arabic template preserves leading zeros", async () => {
  const { deps, sent } = fixture();
  const response = await createSmsHook({
    ...deps,
    template: "رمزك للاختبار: {otp}",
  })(request());
  assert(response.status === 200);
  assert(sent[0].message === `رمزك للاختبار: ${otp}`);
});
