import { expect, test, type Page } from "@playwright/test";
const ownerId = "11400000-0000-4000-8000-000000000041";
const memberId = "11400000-0000-4000-8000-000000000043";
const inviteeId = "11400000-0000-4000-8000-000000000044";
const bridge = process.env.E2E_STAFF_BRIDGE_URL;
test.describe.configure({ mode: "serial" });

test("acceptance ignores recovery tokens and removes credentials from the address bar", async ({
  page,
}) => {
  let verificationRequests = 0;
  await page.route("http://127.0.0.1:54329/auth/v1/verify", (route) => {
    verificationRequests++;
    return route.fulfill({
      status: 400,
      json: { message: "unexpected verification" },
    });
  });
  await page.goto("/accept-staff?type=recovery&token_hash=synthetic-recovery");
  await expect(page).toHaveURL(/\/accept-staff$/);
  await expect(
    page.getByRole("button", { name: "التحقق من الدعوة" }),
  ).toHaveCount(0);
  await expect(page.getByLabel("كلمة المرور الجديدة")).toHaveCount(0);
  expect(verificationRequests).toBe(0);
});
const now = () => Math.floor(Date.now() / 1000);
const encode = (value: object) =>
  Buffer.from(JSON.stringify(value)).toString("base64url");
const jwt = () =>
  `${encode({ alg: "HS256", typ: "JWT" })}.${encode({ sub: ownerId, role: "authenticated", aal: "aal2", amr: [{ method: "totp", timestamp: now() }], exp: now() + 3600 })}.c2lnbmF0dXJl`;
async function mockOwner(page: Page) {
  const user = {
    id: ownerId,
    email: "owner@example.test",
    aud: "authenticated",
    role: "authenticated",
    app_metadata: {},
    user_metadata: {},
    created_at: new Date().toISOString(),
    factors: [
      {
        id: "factor-1",
        factor_type: "totp",
        status: "verified",
        friendly_name: "test",
      },
    ],
  };
  const session = {
    access_token: jwt(),
    refresh_token: "synthetic-refresh",
    token_type: "bearer",
    expires_in: 3600,
    expires_at: now() + 3600,
    user,
  };
  await page.addInitScript(
    (value) => localStorage.setItem("sb-127-auth-token", JSON.stringify(value)),
    session,
  );
  const commands: Record<string, unknown>[] = [];
  const rows = [
    {
      user_id: memberId,
      email: "member@example.test",
      staff_role: "TRUST_SAFETY",
      status: "ACTIVE",
      version: 3,
      permissions: [] as string[],
      has_verified_totp: true,
    },
  ];
  await page.route("http://127.0.0.1:54329/**", async (route) => {
    const request = route.request();
    const path = new URL(request.url()).pathname;
    const reply = (json: unknown, status = 200) =>
      route.fulfill({
        status,
        json,
        headers: {
          "access-control-allow-origin": "*",
          "access-control-allow-headers": "*",
          "access-control-allow-methods": "*",
        },
      });
    if (request.method() === "OPTIONS") return reply({});
    if (path === "/auth/v1/user") return reply(user);
    if (path === "/rest/v1/v_admin_me")
      return reply([
        {
          role: "OWNER_SUPERADMIN",
          permissions: ["STAFF_MANAGE"],
          aal: "aal2",
        },
      ]);
    if (path === "/rest/v1/v_admin_staff")
      return reply(
        bridge ? await (await fetch(`${bridge}/staff`)).json() : rows,
      );
    if (path === "/functions/v1/ops-command") {
      const body = request.postDataJSON();
      commands.push(body);
      if (bridge) {
        const response = await fetch(`${bridge}/ops`, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify(body),
        });
        return reply(await response.json(), response.status);
      }
      if (
        body.command !== "admin.manageStaff" ||
        !body.payload?.reason_code ||
        !body.request_id ||
        !body.idempotency_key
      )
        return reply({ error: { code: "INVALID_COMMAND" } }, 400);
      if (
        body.payload.action === "invite" &&
        body.aggregate_id === null &&
        body.expected_version === null &&
        body.payload.staff_role === "TRUST_SAFETY"
      )
        rows.push({
          user_id: inviteeId,
          email: body.payload.email,
          staff_role: "TRUST_SAFETY",
          status: "INVITED",
          version: 1,
          permissions: [],
          has_verified_totp: false,
        });
      else if (
        body.payload.action === "resetMfa" &&
        body.aggregate_id === memberId &&
        body.expected_version === rows[0].version
      ) {
        rows[0].has_verified_totp = false;
        rows[0].version++;
      } else return reply({ error: { code: "CONFLICT" } }, 409);
      return reply({ data: { status: "completed" }, error: null });
    }
    return reply(
      { error: `Unexpected synthetic request: ${request.method()} ${path}` },
      500,
    );
  });
  return commands;
}
test("owner invites a member and resets MFA with reason and version", async ({
  page,
}) => {
  const commands = await mockOwner(page);
  await page.goto("/system/staff");
  await expect(
    page.getByRole("heading", { name: "إدارة الفريق" }),
  ).toBeVisible();
  await expect(page.getByText("member@example.test")).toBeVisible();
  await page.getByRole("button", { name: "دعوة عضو" }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("البريد الإلكتروني").fill("new@example.test");
  await dialog.getByLabel("سبب الإجراء").selectOption("STAFF_ONBOARDING");
  await dialog.getByRole("button", { name: "تأكيد" }).click();
  await expect(page.getByText("new@example.test")).toBeVisible();
  if (bridge) {
    expect(commands[0]).toMatchObject({
      command: "admin.manageStaff",
      payload: {
        action: "invite",
        email: "new@example.test",
        reason_code: "STAFF_ONBOARDING",
      },
    });
    return;
  }
  await page
    .getByRole("row")
    .filter({ hasText: "member@example.test" })
    .getByRole("button", { name: "إعادة ضبط التحقق الثنائي" })
    .click();
  await dialog.getByLabel("سبب الإجراء").selectOption("MFA_DEVICE_LOST");
  await dialog.getByRole("button", { name: "تأكيد" }).click();
  await expect(
    page
      .getByRole("row")
      .filter({ hasText: "member@example.test" })
      .getByText("غير مفعّل"),
  ).toBeVisible();
  expect(commands).toHaveLength(2);
  expect(commands[0]).toMatchObject({
    command: "admin.manageStaff",
    aggregate_id: null,
    expected_version: null,
    payload: {
      action: "invite",
      email: "new@example.test",
      staff_role: "TRUST_SAFETY",
      reason_code: "STAFF_ONBOARDING",
    },
  });
  expect(commands[1]).toMatchObject({
    command: "admin.manageStaff",
    aggregate_id: memberId,
    expected_version: 3,
    payload: { action: "resetMfa", reason_code: "MFA_DEVICE_LOST" },
  });
});

test("invitee verifies invitation, sets password and enrolls TOTP", async ({
  page,
}) => {
  const calls: string[] = [];
  let verifiedFactor = false;
  const factorId = "11400000-0000-4000-8000-000000000045";
  const invitee = () => ({
    id: inviteeId,
    email: "new@example.test",
    aud: "authenticated",
    role: "authenticated",
    app_metadata: {},
    user_metadata: {},
    created_at: new Date().toISOString(),
    factors: verifiedFactor
      ? [{ id: factorId, factor_type: "totp", status: "verified" }]
      : [],
  });
  const session = (aal: string) => ({
    access_token: `${encode({ alg: "HS256", typ: "JWT" })}.${encode({ sub: inviteeId, role: "authenticated", aal, amr: aal === "aal2" ? [{ method: "totp", timestamp: now() }] : [{ method: "password", timestamp: now() }], exp: now() + 3600 })}.c2lnbmF0dXJl`,
    refresh_token: "invitee-refresh",
    token_type: "bearer",
    expires_in: 3600,
    expires_at: now() + 3600,
    user: invitee(),
  });
  await page.route("http://127.0.0.1:54329/**", async (route) => {
    const request = route.request();
    const path = new URL(request.url()).pathname;
    const method = request.method();
    const reply = (json: unknown, status = 200) =>
      route.fulfill({
        status,
        json,
        headers: {
          "access-control-allow-origin": "*",
          "access-control-allow-headers": "*",
          "access-control-allow-methods": "*",
        },
      });
    if (method === "OPTIONS") return reply({});
    calls.push(`${method} ${path}`);
    if (path === "/auth/v1/verify") {
      expect(request.postDataJSON()).toMatchObject({
        type: "invite",
        token_hash: "synthetic-invite",
      });
      return reply(session("aal1"));
    }
    if (path === "/rest/v1/v_my_staff_invitation") {
      if (!bridge) return reply([{ user_id: inviteeId }]);
      const response = await fetch(`${bridge}/invitation?user_id=${inviteeId}`);
      return reply(
        response.ok ? [await response.json()] : [],
        response.ok ? 200 : response.status,
      );
    }
    if (path === "/auth/v1/user" && method === "PUT") {
      expect(request.postDataJSON()).toMatchObject({
        password: "Synthetic-password-123!",
      });
      if (bridge) {
        const response = await fetch(`${bridge}/accepted`, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ user_id: inviteeId }),
        });
        expect(response.ok).toBeTruthy();
      }
      return reply(invitee());
    }
    if (path === "/auth/v1/user") return reply(invitee());
    if (path === "/auth/v1/logout") return reply({});
    if (path === "/auth/v1/token") {
      expect(request.postDataJSON()).toMatchObject({
        email: "new@example.test",
        password: "Synthetic-password-123!",
      });
      return reply(session("aal1"));
    }
    if (path === "/auth/v1/factors")
      return reply({
        id: factorId,
        type: "totp",
        totp: {
          qr_code: '<svg xmlns="http://www.w3.org/2000/svg"/>',
          secret: "SYNTHETICSECRET",
          uri: "otpauth://totp/test",
        },
      });
    if (path === `/auth/v1/factors/${factorId}/challenge`)
      return reply({ id: "challenge-1", type: "totp" });
    if (path === `/auth/v1/factors/${factorId}/verify`) {
      expect(request.postDataJSON()).toMatchObject({
        code: "123456",
        challenge_id: "challenge-1",
      });
      if (bridge) {
        const response = await fetch(`${bridge}/enrolled`, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ user_id: inviteeId, factor_id: factorId }),
        });
        expect(response.ok).toBeTruthy();
      }
      verifiedFactor = true;
      return reply(session("aal2"));
    }
    if (path === "/rest/v1/v_admin_me")
      return reply([{ role: "TRUST_SAFETY", permissions: [], aal: "aal2" }]);
    return reply(
      { error: `Unexpected synthetic request: ${method} ${path}` },
      500,
    );
  });
  await page.goto("/accept-staff?type=invite&token_hash=synthetic-invite");
  await expect(page).toHaveURL(/\/accept-staff$/);
  await expect(
    page.getByRole("button", { name: "التحقق من الدعوة" }),
  ).toBeVisible();
  expect(calls).not.toContain("POST /auth/v1/verify");
  await page.getByRole("button", { name: "التحقق من الدعوة" }).click();
  await page.getByLabel("كلمة المرور الجديدة").fill("Synthetic-password-123!");
  await page.getByLabel("تأكيد كلمة المرور").fill("different-password");
  await page
    .getByRole("button", { name: "حفظ ومتابعة إلى التحقق الثنائي" })
    .click();
  await expect(page.getByRole("alert")).toContainText("غير متطابقتين");
  expect(calls).not.toContain("PUT /auth/v1/user");
  await page.getByLabel("تأكيد كلمة المرور").fill("Synthetic-password-123!");
  await page
    .getByRole("button", { name: "حفظ ومتابعة إلى التحقق الثنائي" })
    .click();
  await expect(page).toHaveURL(/\/mfa$/);
  await expect(page.getByText("SYNTHETICSECRET")).toBeVisible();
  await page.getByLabel("رمز التحقق (٦ أرقام)").fill("123456");
  await page.getByRole("button", { name: "تأكيد الرمز" }).click();
  await expect(page.getByRole("banner")).toContainText("الثقة والسلامة");
  expect(
    calls.filter((call) => call === "GET /rest/v1/v_my_staff_invitation"),
  ).toHaveLength(2);
  expect(calls).toContain("POST /auth/v1/logout");
});

test("owner resets the newly enrolled member through the real command bridge", async ({
  page,
}) => {
  test.skip(!bridge, "Requires the local Edge and Postgres bridge.");
  const commands = await mockOwner(page);
  await page.goto("/system/staff");
  const row = page.getByRole("row").filter({ hasText: "new@example.test" });
  await expect(row.getByText("مفعّل", { exact: true })).toBeVisible();
  await row.getByRole("button", { name: "إعادة ضبط التحقق الثنائي" }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("سبب الإجراء").selectOption("MFA_DEVICE_LOST");
  await dialog.getByRole("button", { name: "تأكيد" }).click();
  await expect(row.getByText("غير مفعّل")).toBeVisible();
  expect(commands[0]).toMatchObject({
    command: "admin.manageStaff",
    aggregate_id: inviteeId,
    payload: { action: "resetMfa", reason_code: "MFA_DEVICE_LOST" },
  });
  expect(commands[0].expected_version).toEqual(expect.any(Number));
});
