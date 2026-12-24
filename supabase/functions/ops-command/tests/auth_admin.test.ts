import { deepEqual, equal, rejects } from "node:assert/strict";
import { createStaffAuthAdmin } from "../auth_admin.ts";

Deno.test("staff Auth Admin adapter uses only fixed Auth endpoints and a trusted redirect", async () => {
  const userId = crypto.randomUUID();
  const operationId = crypto.randomUUID();
  const factorId = crypto.randomUUID();
  const seen: string[] = [];
  const admin = createStaffAuthAdmin(
    "https://beauty.invalid",
    "fake-admin-key",
    "https://admin.beauty.invalid/accept-staff",
    (input, init) => {
      const url = new URL(String(input));
      seen.push(`${init?.method} ${url.pathname}`);
      equal(new Headers(init?.headers).get("apikey"), "fake-admin-key");
      equal(init?.redirect, "error");
      if (init?.method === "POST") {
        equal(
          url.searchParams.get("redirect_to"),
          "https://admin.beauty.invalid/accept-staff",
        );
        deepEqual(JSON.parse(String(init.body)), {
          email: "staff@example.invalid",
          data: { beauty_staff_invite_operation: operationId },
        });
        return Promise.resolve(Response.json({ id: userId }));
      }
      return Promise.resolve(new Response(null, { status: 404 }));
    },
  );
  equal(await admin.invite("staff@example.invalid", operationId), userId);
  await admin.deleteFactor(userId, factorId);
  await rejects(admin.deleteFactor("../users", factorId));
  deepEqual(seen, [
    "POST /auth/v1/invite",
    `DELETE /auth/v1/admin/users/${userId}/factors/${factorId}`,
  ]);
});
