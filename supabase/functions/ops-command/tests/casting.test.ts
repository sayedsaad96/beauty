import { equal } from "node:assert/strict";
import { createOpsCommandHandler } from "../handler.ts";
import fixture from "../../../../contracts/fixtures/admin.reviewCasting.request.json" with {
  type: "json",
};
Deno.test("casting review requires recent MFA and live CASTING_REVIEW permission", async () => {
  let allowed = false;
  let calls = 0;
  const id = crypto.randomUUID();
  const handler = createOpsCommandHandler({
    authenticate: (r) =>
      Promise.resolve(
        r.headers.has("authorization")
          ? {
            kind: "authenticated",
            actorId: id,
            aal: r.headers.get("authorization") === "aal1" ? "aal1" : "aal2",
            verifiedMfaTime: new Date(
              Date.now() -
                (r.headers.get("authorization") === "stale" ? 360000 : 1000),
            ).toISOString(),
          }
          : { kind: "anonymous" },
      ),
    callCommand: (_n, _c, req) => {
      calls++;
      return Promise.resolve({
        request_id: req.request_id,
        entity_id: id,
        state: "PUBLISHED",
        version: 2,
        next_action: null,
        audit_event_id: id,
      });
    },
    allowedOrigins: [],
    log: () => {},
  }, (_r, permission) => {
    equal(permission, "CASTING_REVIEW");
    return Promise.resolve(allowed);
  });
  const send = (auth: string, body: object = fixture) =>
    handler(
      new Request("https://example.test", {
        method: "POST",
        headers: { "content-type": "application/json", authorization: auth },
        body: JSON.stringify(body),
      }),
    );
  equal((await send("aal1")).status, 403);
  equal((await send("stale")).status, 403);
  equal((await send("aal2")).status, 403);
  allowed = true;
  equal(
    (await send("aal2", {
      ...fixture,
      payload: { ...fixture.payload, reason_code: "bad" },
    })).status,
    400,
  );
  equal(
    (await send("aal2", {
      ...fixture,
      payload: { ...fixture.payload, reason_text: "  " },
    })).status,
    400,
  );
  for (const decision of ["APPROVE", "REQUEST_CHANGES", "REJECT"]) {
    equal(
      (await send("aal2", {
        ...fixture,
        payload: { ...fixture.payload, decision },
      })).status,
      200,
    );
  }
  equal(calls, 3);
});

