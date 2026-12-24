// Loopback test server for a disposable database. Auth writes emulate GoTrue.
import postgres from "npm:postgres@4.2.0";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { isRequestId } from "../../_shared/request_id.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

function fixtureUrl(name: string) {
  const value = Deno.env.get(name);
  if (!value || new URL(value).hostname !== "127.0.0.1") {
    throw new Error(`Set ${name} to a disposable loopback database`);
  }
  return value;
}

const owner = "11400000-0000-4000-8000-000000000041";
const invitee = "11400000-0000-4000-8000-000000000044";
const fixture = postgres(fixtureUrl("TEST_STAFF_PROVIDER_DB_URL"), {
  ssl: false,
  prepare: false,
});
const database = connectCommandDatabase(fixtureUrl("TEST_EDGE_COMMAND_DB_URL"));
const ops = createOpsCommandHandler({
  authenticate: () =>
    Promise.resolve({
      kind: "authenticated",
      actorId: owner,
      aal: "aal2",
      verifiedMfaTime: new Date(Date.now() - 2000).toISOString(),
    }),
  allowedOrigins: [],
  log: () => {},
  callCommand: createOpsCommandCaller(database, {
    async invite(email, operationId) {
      await fixture`insert into auth.users (id, email, invited_at, raw_user_meta_data)
        values (${invitee}, ${email}, clock_timestamp(), jsonb_build_object('beauty_staff_invite_operation', ${operationId}::text))`;
      return invitee;
    },
    async deleteFactor(userId, factorId) {
      await fixture`delete from auth.mfa_factors where user_id = ${userId} and id = ${factorId}`;
    },
  }),
}, () => Promise.resolve(true));

function readProjection(userId: string, aal: string) {
  return fixture.begin(async (tx) => {
    await tx`select set_config('request.jwt.claim.sub', ${userId}, true),
      set_config('request.jwt.claims', ${
      JSON.stringify({ sub: userId, role: "authenticated", aal })
    }, true)`;
    await tx`set local role authenticated`;
    return aal === "aal2"
      ? await tx`select * from public.v_admin_staff order by email`
      : await tx`select * from public.v_my_staff_invitation`;
  });
}

Deno.serve({
  hostname: "127.0.0.1",
  port: 0,
  onListen: ({ port }) =>
    console.log(`STAFF_BRIDGE_URL=http://127.0.0.1:${port}`),
}, async (request) => {
  const url = new URL(request.url);
  if (request.method === "GET") {
    if (url.pathname === "/health") return Response.json({ ok: true });
    if (url.pathname === "/staff") {
      return Response.json(await readProjection(owner, "aal2"));
    }
    if (url.pathname === "/invitation") {
      const userId = url.searchParams.get("user_id");
      const [row] = isRequestId(userId)
        ? await readProjection(userId, "aal1")
        : [];
      return row ? Response.json(row) : new Response(null, { status: 404 });
    }
  }
  if (request.method === "POST") {
    if (url.pathname === "/ops") return await ops(request);
    if (url.pathname === "/accepted" || url.pathname === "/enrolled") {
      const body = await request.json();
      if (body.user_id !== invitee) return new Response(null, { status: 400 });
      if (url.pathname === "/accepted") {
        await fixture`update auth.users set email_confirmed_at = clock_timestamp() where id = ${invitee}`;
      } else {
        const factorId: unknown = body.factor_id;
        if (!isRequestId(factorId)) return new Response(null, { status: 400 });
        await fixture`insert into auth.mfa_factors (id, user_id, factor_type, status, created_at)
          values (${factorId}, ${invitee}, 'totp', 'verified', clock_timestamp())`;
        await fixture`update auth.users set last_sign_in_at = clock_timestamp() where id = ${invitee}`;
      }
      return Response.json({ ok: true });
    }
  }
  return new Response(null, { status: 404 });
});
