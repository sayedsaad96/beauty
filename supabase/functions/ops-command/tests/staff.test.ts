import { equal } from "node:assert/strict";
import {
  createOpsCommandHandler,
  createStaffAccessReader,
} from "../handler.ts";

Deno.test("AT-57 staff management requires current permission and recent TOTP before SQL", async () => {
  const target = crypto.randomUUID();
  const actorId = crypto.randomUUID();
  let activeStaff = false;
  let authorizedChecks = 0;
  let calls = 0;
  const handle = createOpsCommandHandler({
    authenticate: (request) => {
      const assurance = request.headers.get("authorization");
      return Promise.resolve(
        assurance === null ? { kind: "anonymous" } : {
          kind: "authenticated",
          actorId,
          aal: assurance === "aal1" ? "aal1" : "aal2",
          verifiedMfaTime: new Date(
            Date.now() - (assurance === "stale" ? 360_000 : 2_000),
          ).toISOString(),
        },
      );
    },
    callCommand: (name, context, request) => {
      calls++;
      equal(name, "admin.manageStaff");
      equal(context.scope, name);
      return Promise.resolve({
        request_id: request.request_id,
        entity_id: target,
        audit_event_id: crypto.randomUUID(),
        state: "SUSPENDED",
        version: 2,
        next_action: null,
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, () => {
    authorizedChecks++;
    return Promise.resolve(activeStaff);
  });

  function submit(
    authorization?: string,
    payload = { action: "suspend", reason_code: "STAFF_OFFBOARDING" },
  ) {
    return handle(
      new Request("https://beauty.invalid/ops-command", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(authorization ? { authorization } : {}),
        },
        body: JSON.stringify({
          command: "admin.manageStaff",
          request_id: crypto.randomUUID(),
          idempotency_key: crypto.randomUUID(),
          aggregate_id: target,
          expected_version: 1,
          payload,
        }),
      }),
    );
  }

  equal((await submit()).status, 401);
  equal((await submit("aal1")).status, 403);
  equal((await submit("stale")).status, 403);
  equal(authorizedChecks, 0);
  equal((await submit("aal2")).status, 403);
  equal(calls, 0);
  activeStaff = true;
  equal(
    (await submit("aal2", { action: "suspend", reason_code: "" })).status,
    400,
  );
  const result = await submit("aal2");
  equal(result.status, 200);
  equal((await result.json()).state, "SUSPENDED");
  equal(calls, 1);
});

Deno.test("AT-57 staff authorization reads the live permission with the user bearer", async () => {
  const responses = [
    [{ permissions: ["STAFF_MANAGE"] }],
    [{ permissions: ["AUDIT_READ"] }],
    [],
  ];
  const read = createStaffAccessReader(
    "https://beauty.invalid",
    "test-publishable-key",
    (url, init) => {
      equal(
        String(url),
        "https://beauty.invalid/rest/v1/v_admin_me?select=permissions",
      );
      equal(
        new Headers(init?.headers).get("authorization"),
        "Bearer test-user",
      );
      equal(new Headers(init?.headers).get("apikey"), "test-publishable-key");
      return Promise.resolve(Response.json(responses.shift()));
    },
  );
  const request = new Request("https://beauty.invalid/ops-command", {
    headers: { authorization: "Bearer test-user" },
  });
  equal(await read(request), true);
  equal(await read(request), false);
  equal(await read(request), false);
});
