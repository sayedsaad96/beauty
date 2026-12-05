// Fetch doubles implement the async fetch signature.
// deno-lint-ignore-file require-await
import { createSupabaseAuthenticator } from "../auth.ts";

const base = "https://beauty-test.example";
const actorId = "10400000-0000-4000-8000-000000000001";
const now = Math.floor(Date.now() / 1000);

function request(overrides: Record<string, unknown> = {}): Request {
  const claims = btoa(JSON.stringify({
    iss: `${base}/auth/v1`,
    aud: "authenticated",
    sub: actorId,
    role: "authenticated",
    exp: now + 60,
    aal: "aal1",
    is_anonymous: false,
    ...overrides,
  })).replace(/=+$/, "").replaceAll("+", "-").replaceAll("/", "_");
  return new Request(base, {
    headers: {
      authorization: `Bearer eyJhbGciOiJFUzI1NiJ9.${claims}.signature`,
    },
  });
}

function expect(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

async function denies(operation: Promise<unknown>, code = "UNAUTHENTICATED") {
  try {
    await operation;
  } catch (error) {
    expect((error as { code?: string }).code === code, `Expected ${code}`);
    return;
  }
  throw new Error("The authentication check unexpectedly passed");
}

function authenticator(fetcher: typeof fetch) {
  return createSupabaseAuthenticator({
    projectUrl: base,
    publishableKey: "test-publishable-key",
    fetcher,
  });
}

Deno.test("Supabase Auth verifies the exact bearer before accepting an authenticated actor", async () => {
  const incoming = request();
  const auth = authenticator(async (resource, init) => {
    expect(
      String(resource) === `${base}/auth/v1/user`,
      "Unexpected Auth endpoint",
    );
    const headers = new Headers(init?.headers);
    expect(
      headers.get("authorization") === incoming.headers.get("authorization"),
      "Token changed",
    );
    expect(
      headers.get("apikey") === "test-publishable-key",
      "Missing Auth API key",
    );
    return Response.json({ id: actorId, is_anonymous: false, phone: "unused" });
  });
  const principal = await auth(incoming);
  expect(
    principal.kind === "authenticated" && principal.actorId === actorId,
    "Wrong actor",
  );
  expect(
    principal.aal === "aal1" && !principal.verifiedMfaTime,
    "Wrong assurance",
  );
  expect(
    !Object.hasOwn(principal, "phone"),
    "User data leaked into the principal",
  );
});

Deno.test("invalid, expired, wrong-project, or mismatched credentials never become guest access", async () => {
  const auth = authenticator(async () => Response.json({ id: actorId }));
  await denies(auth(request({ exp: now - 1 })));
  await denies(auth(request({ iss: "https://other.example/auth/v1" })));
  await denies(auth(request({ role: "anon" })));
  await denies(auth(request({ aud: "other" })));
  await denies(auth(request({ sub: "10400000-0000-4000-8000-000000000002" })));
  const rejected = authenticator(async () =>
    new Response(null, { status: 401 })
  );
  await denies(rejected(request()));
});

Deno.test("absent bearer and verified anonymous users have no actor or assurance", async () => {
  const auth = authenticator(async () =>
    Response.json({ id: actorId, is_anonymous: true })
  );
  for (
    const incoming of [
      new Request(base),
      request({ is_anonymous: true, aal: "aal2" }),
    ]
  ) {
    const principal = await auth(incoming);
    expect(
      principal.kind === "anonymous" && Object.keys(principal).length === 1,
      "Guest contains user authority",
    );
  }
  await denies(auth(request({ is_anonymous: false })));
});

Deno.test("only verified TOTP evidence supplies MFA time for aal2", async () => {
  const auth = authenticator(async () =>
    Response.json({ id: actorId, is_anonymous: false })
  );
  const principal = await auth(request({
    aal: "aal2",
    amr: [{ method: "totp", timestamp: now - 10 }, {
      method: "token_refresh",
      timestamp: now,
    }],
  }));
  expect(
    principal.kind === "authenticated" &&
      principal.verifiedMfaTime === new Date((now - 10) * 1000).toISOString(),
    "MFA time differs from verified evidence",
  );
  const missing = await auth(
    request({ aal: "aal2", amr: [{ method: "password", timestamp: now }] }),
  );
  expect(
    missing.kind === "authenticated" && !missing.verifiedMfaTime,
    "Password promoted to MFA",
  );
});
