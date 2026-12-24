import { equal, match } from "node:assert/strict";
import postgres from "npm:postgres@4.2.0";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { CommandError } from "../../_shared/errors.ts";
import { createOpsCommandCaller } from "../db.ts";
import { createOpsCommandHandler } from "../handler.ts";

function getTestEnv(name: string): string | undefined {
  return Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
}

const edgeUrl = getTestEnv("TEST_EDGE_COMMAND_DB_URL");
const providerUrl = getTestEnv("TEST_STAFF_PROVIDER_DB_URL");

function isLoopback(value: string | undefined): boolean {
  return !!value &&
    ["127.0.0.1", "localhost", "[::1]"].includes(new URL(value).hostname);
}

Deno.test({
  name:
    "AT-57 staff Auth commands authorize before provider calls and safely reconcile a lost invite response",
  ignore: !isLoopback(edgeUrl) || !isLoopback(providerUrl),
  async fn() {
    const owner = "11400000-0000-4000-8000-000000000041";
    const safety = "11400000-0000-4000-8000-000000000043";
    const invited = "11400000-0000-4000-8000-000000000044";
    const confirmedInvite = "11400000-0000-4000-8000-000000000047";
    const totp = "11400000-0000-4000-8000-000000000045";
    const phoneFactor = "11400000-0000-4000-8000-000000000046";
    const edge = connectCommandDatabase(edgeUrl!);
    // This connection simulates Auth writes on the disposable test database.
    const provider = postgres(providerUrl!, {
      ssl: false,
      prepare: false,
      max: 1,
    });
    let invites = 0;
    let deletes = 0;
    const handle = createOpsCommandHandler({
      authenticate: (request) =>
        Promise.resolve({
          kind: "authenticated",
          actorId: request.headers.has("x-test-safety") ? safety : owner,
          aal: "aal2",
          verifiedMfaTime: new Date(Date.now() - 2000).toISOString(),
        }),
      allowedOrigins: [],
      log: () => {},
      callCommand: createOpsCommandCaller(edge, {
        async invite(email, operationId) {
          invites++;
          const lostResponse = email === "staff-invite@example.invalid";
          const invitedUser = lostResponse ? invited : confirmedInvite;
          await provider`insert into auth.users (id, email, invited_at, raw_user_meta_data)
            values (${invitedUser}, ${email}, clock_timestamp(), jsonb_build_object('beauty_staff_invite_operation', ${operationId}::text))`;
          if (!lostResponse) return invitedUser;
          throw new CommandError(
            "CONFLICT_RETRY",
            "STAFF_AUTH_UNAVAILABLE",
            503,
          );
        },
        async deleteFactor(userId, factorId) {
          deletes++;
          equal(userId, safety);
          equal(factorId, totp);
          await provider`delete from auth.mfa_factors where user_id = ${userId} and id = ${factorId}`;
        },
      }),
    }, () => Promise.resolve(true)); // The SQL gate independently checks live authority.

    const envelope = (
      target: string | null,
      payload: Record<string, unknown>,
    ) => ({
      command: "admin.manageStaff",
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: target,
      expected_version: payload.action === "resetMfa" ? 1 : null,
      payload,
    });
    const send = (body: ReturnType<typeof envelope>, unprivileged = false) =>
      handle(
        new Request("https://beauty.invalid/ops-command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            ...(unprivileged ? { "x-test-safety": "1" } : {}),
          },
          body: JSON.stringify(body),
        }),
      );
    try {
      const invitation = envelope(null, {
        action: "invite",
        staff_role: "TRUST_SAFETY",
        reason_code: "STAFF_APPROVED",
        email: "staff-invite@example.invalid",
      });
      equal((await send(invitation, true)).status, 403);
      equal(invites, 0);
      equal((await send(invitation)).status, 503);
      // A second request during the lease must not dispatch a second invitation.
      equal((await send(invitation)).ok, false);
      equal(invites, 1);
      await provider`update private.staff_auth_operations set lease_until = clock_timestamp() - interval '1 second'
        where actor_id = ${owner} and idempotency_key = ${invitation.idempotency_key}`;
      const reconciled = await send(invitation);
      equal(reconciled.status, 200);
      equal((await reconciled.json()).entity_id, invited);
      equal(invites, 1);
      const immediate = await send(envelope(null, {
        ...invitation.payload,
        email: "staff-confirmed@example.invalid",
      }));
      equal(immediate.status, 200);
      equal((await immediate.json()).entity_id, confirmedInvite);
      equal(invites, 2);

      await provider`insert into auth.mfa_factors (id,user_id,factor_type,status)
        values (${totp},${safety},'totp','verified'), (${phoneFactor},${safety},'phone','verified')`;
      const reset = envelope(safety, {
        action: "resetMfa",
        reason_code: "LOST_DEVICE",
      });
      const result = await send(reset);
      equal(result.status, 200);
      equal((await result.json()).state, "MFA_RESET");
      equal((await send(reset)).status, 200);
      equal(deletes, 1);
      const [remaining] =
        await provider`select id::text from auth.mfa_factors where user_id = ${safety}`;
      match(remaining.id, new RegExp(`^${phoneFactor}$`));
    } finally {
      await edge.end({ timeout: 2 });
      await provider.end({ timeout: 2 });
    }
  },
});
