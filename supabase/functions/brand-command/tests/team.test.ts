import { equal, throws } from "node:assert/strict";
import { teamResponse, teamRoutes } from "../team.ts";
Deno.test("team invitation link uses only trusted HTTPS domain", () => {
  const response = { next_action: "a".repeat(64) };
  equal(
    (teamResponse("brand.inviteMember", response, "https://beauty.example") as {
      next_action: string;
    }).next_action,
    `https://beauty.example/team/invite/${"a".repeat(64)}`,
  );
  throws(() =>
    teamResponse("brand.inviteMember", response, "https://evil.example/path")
  );
  throws(() => teamResponse("brand.inviteMember", response, undefined));
  throws(() =>
    teamResponse("brand.inviteMember", response, "http://beauty.example")
  );
});
Deno.test("team routes require authentication and reject unknown permission", () => {
  const route = teamRoutes.get("brand.setMemberAccess")!;
  equal(route.principals.includes("authenticated"), true);
  const request = {
    command: "brand.setMemberAccess",
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: crypto.randomUUID(),
    expected_version: null,
    payload: {
      membership_id: crypto.randomUUID(),
      branch_id: crypto.randomUUID(),
      permissions: ["OWNER"],
    },
  };
  equal(route.validate(request), false);
  request.payload.permissions = ["BOOKINGS_VIEW"];
  equal(route.validate(request), true);
});
