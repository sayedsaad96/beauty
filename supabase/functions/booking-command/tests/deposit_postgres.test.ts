import { deepEqual, equal, ok } from "node:assert/strict";
import postgres from "npm:postgres@4.2.0";
import type { Authenticate } from "../../_shared/auth.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBookingCommandCaller } from "../db.ts";
import { createBookingCommandHandler } from "../handler.ts";

function testEnv(name: string): string | undefined {
  return Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
}

const edgeUrl = testEnv("TEST_EDGE_COMMAND_DB_URL");
const fixtureUrl = testEnv("TEST_RESERVATION_DB_URL");
const brand = "33000000-0000-4000-8000-000000000001";
const branch = "33000000-0000-4000-8000-000000000002";
const artist = "33000000-0000-4000-8000-000000000007";
const depositService = "35000000-0000-4000-8000-000000000022";
const approvalService = "36000000-0000-4000-8000-000000000032";
const actors = new Map([
  ["client", "35000000-0000-4000-8000-000000000001"],
  ["owner", "35000000-0000-4000-8000-000000000002"],
  ["manager", "35000000-0000-4000-8000-000000000003"],
  ["scheduler", "36000000-0000-4000-8000-000000000004"],
  ["moderator", "11400000-0000-4000-8000-000000000043"],
  ["moderator-aal1", "11400000-0000-4000-8000-000000000043"],
]);

Deno.test({
  name:
    "AT-13: manual deposit, expiry, replay, and refund over HTTP and local PostgreSQL",
  ignore: !edgeUrl || !fixtureUrl,
  async fn() {
    const fixture = new URL(fixtureUrl!);
    if (
      !["127.0.0.1", "localhost", "[::1]"].includes(fixture.hostname) ||
      new URL(edgeUrl!).host !== fixture.host
    ) {
      throw new Error("Deposit tests require a disposable loopback database");
    }
    const admin = postgres(fixture.href, {
      ssl: false,
      max: 2,
      prepare: false,
    });
    const sql = connectCommandDatabase(edgeUrl!);
    const authenticate: Authenticate = (request) => {
      const bearer = request.headers.get("authorization")?.slice(7) ?? "";
      const actorId = actors.get(bearer);
      return Promise.resolve(
        actorId
          ? {
            kind: "authenticated",
            actorId,
            aal: bearer === "moderator" ? "aal2" : "aal1",
          }
          : { kind: "anonymous" },
      );
    };
    const server = Deno.serve(
      { hostname: "127.0.0.1", port: 0, onListen: () => {} },
      createBookingCommandHandler({
        authenticate,
        callCommand: createBookingCommandCaller(sql),
        allowedOrigins: [],
        log: () => {},
      }),
    );

    function request(
      command: string,
      payload: object,
      aggregate_id: string | null = null,
      expected_version: number | null = null,
    ) {
      return {
        command,
        payload,
        aggregate_id,
        expected_version,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
      };
    }
    async function post(body: ReturnType<typeof request>, bearer?: string) {
      const response = await fetch(
        `http://127.0.0.1:${server.addr.port}/booking-command`,
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            ...(bearer ? { authorization: `Bearer ${bearer}` } : {}),
          },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(8000),
        },
      );
      return { status: response.status, body: await response.json() };
    }
    async function createBooking(date: string, service = depositService) {
      const payload = {
        branch_id: branch,
        location_mode: "IN_BRANCH",
        items: [{
          branch_service_id: service,
          quantity: 1,
          execution_mode: "SEQUENTIAL",
          schedule_group: 0,
        }],
      };
      const preview = await post(
        request("booking.preview", { ...payload, date }),
      );
      equal(preview.status, 200, preview.body.error?.message_key);
      const { slots, quote } = JSON.parse(preview.body.next_action);
      ok(slots.length);
      const { start_at_utc, plan_kind } = slots[0];
      const booked = await post(
        request("booking.request", {
          ...payload,
          start_at_utc,
          plan_kind,
          quote_hash: quote.quote_hash,
        }),
        "client",
      );
      equal(booked.status, 200, booked.body.error?.message_key);
      if (service === approvalService) {
        equal(booked.body.state, "REQUESTED");
        const approved = await post(
          request("booking.confirm", {}, booked.body.entity_id, 1),
          "scheduler",
        );
        equal(approved.status, 200, approved.body.error?.message_key);
        equal(approved.body.state, "AWAITING_DEPOSIT");
        return { booking: approved.body.entity_id as string, version: 2 };
      }
      equal(booked.body.state, "AWAITING_DEPOSIT");
      return { booking: booked.body.entity_id as string, version: 1 };
    }
    async function state(booking: string) {
      const [row] = await admin`
        select b.booking_status, b.version, d.deposit_status, d.payment_reference,
          d.verified_by, d.verified_at is not null as verified,
          b.deposit_hold_expires_at > clock_timestamp() as valid_deadline
        from public.service_bookings b join public.booking_deposits d on d.booking_id = b.id
        where b.id = ${booking}
      `;
      return row;
    }
    async function makeDue(booking: string, seconds = 0) {
      await admin.begin(async (tx) => {
        const [row] = await tx`
          update public.service_bookings
          set deposit_hold_expires_at = clock_timestamp() + make_interval(secs => ${seconds})
          where id = ${booking} returning deposit_hold_expires_at::text as deadline
        `;
        await tx`
          update public.resource_reservations set hold_expires_at = ${row.deadline}::timestamptz
          where source_type = 'BOOKING_ALLOCATION' and source_id = ${booking}
        `;
      });
    }
    function deposit(
      event: string,
      booking: string,
      version: number,
      extra: object = {},
    ) {
      return request(
        "booking.depositEvent",
        { event, ...extra },
        booking,
        version,
      );
    }
    function refund(
      event: string,
      booking: string,
      version: number,
      dispute_id?: string,
    ) {
      return request(
        "booking.refundEvent",
        dispute_id ? { event, dispute_id } : { event },
        booking,
        version,
      );
    }
    async function expectLate(body: ReturnType<typeof request>) {
      const late = await post(body, "owner");
      deepEqual(late, {
        status: 422,
        body: {
          error: {
            code: "HOLD_EXPIRED",
            message_key: "HOLD_EXPIRED",
            retryable: false,
          },
          next_action: "REBOOK_OR_REFUND",
        },
      });
      deepEqual(
        await post({ ...body, request_id: crypto.randomUUID() }, "owner"),
        late,
      );
      const [events] = await admin`
        select count(*) filter (where event_type = 'DEPOSIT_HOLD_EXPIRED')::int as expired,
          count(*) filter (where event_type = 'DEPOSIT_VERIFIED_MANUALLY')::int as verified
        from public.booking_events where booking_id = ${body.aggregate_id}
      `;
      deepEqual({ ...events }, { expired: 1, verified: 1 });
      const [reservations] = await admin`
        select count(*)::int as live from public.resource_reservations
        where source_id = ${body.aggregate_id} and reservation_status = 'ACTIVE'
      `;
      equal(reservations.live, 0);
      const current = await state(body.aggregate_id!);
      equal(current.booking_status, "EXPIRED");
      equal(current.deposit_status, "VERIFIED_MANUALLY");
      equal(current.verified, true);
    }

    try {
      const timely = await createBooking("2100-07-01", approvalService);
      const { booking, version } = timely;
      const initial = await state(booking);
      equal(initial.valid_deadline, true);
      const [originalSnapshot] = await admin`
        select deposit_status, amount_snapshot::text as amount,
          instructions_snapshot, b.policy_id, b.policy_version
        from public.service_bookings b
        join public.booking_deposits d on d.booking_id = b.id
        where b.id = ${booking}
      `;
      equal(originalSnapshot.deposit_status, "REQUIRED");
      for (
        const [actor, expectedCount] of [
          ["client", 1],
          ["owner", 1],
          ["scheduler", 0],
        ] as const
      ) {
        const rows = await admin.begin(async (tx) => {
          await tx`set local role authenticated`;
          const actorId = actors.get(actor)!;
          await tx`
            select set_config('request.jwt.claim.sub', ${actorId}, true),
              set_config('request.jwt.claims', ${
            JSON.stringify({ sub: actorId, role: "authenticated" })
          }, true)
          `;
          return await tx`
            select deposit_status, amount_snapshot::text as amount, instructions_snapshot
            from public.booking_deposits where booking_id = ${booking}
          `;
        });
        equal(rows.length, expectedCount);
        if (expectedCount === 1) {
          equal(rows[0].deposit_status, "REQUIRED");
          equal(rows[0].amount, originalSnapshot.amount);
          equal(rows[0].instructions_snapshot, originalSnapshot.instructions_snapshot);
        }
      }
      // Changing policy text later must not mutate the booking's deposit snapshot.
      const savedPolicyText = await admin`
        select deposit_instructions_text from public.policies
        where id = ${originalSnapshot.policy_id} and version = ${originalSnapshot.policy_version}
      `;
      try {
        await admin`
          update public.policies set deposit_instructions_text = 'Updated policy instructions'
          where id = ${originalSnapshot.policy_id} and version = ${originalSnapshot.policy_version}
        `;
        const [afterPolicyChange] = await admin`
          select instructions_snapshot from public.booking_deposits where booking_id = ${booking}
        `;
        equal(
          afterPolicyChange.instructions_snapshot,
          originalSnapshot.instructions_snapshot,
        );
      } finally {
        await admin`
          update public.policies
          set deposit_instructions_text = ${savedPolicyText[0]?.deposit_instructions_text ?? null}
          where id = ${originalSnapshot.policy_id} and version = ${originalSnapshot.policy_version}
        `;
      }
      const verifyBeforeClaim = deposit("VERIFIED_MANUALLY", booking, version);
      for (const actor of ["client", "manager", "scheduler"]) {
        equal((await post(verifyBeforeClaim, actor)).status, 403);
      }
      const instructions = deposit("INSTRUCTIONS_SHOWN", booking, version);
      equal((await post(instructions)).status, 401);
      equal((await post(instructions, "manager")).status, 403);
      equal(
        (await post(instructions, "client")).body.state,
        "INSTRUCTIONS_SHOWN",
      );
      const marker = "ح".repeat(60);
      for (
        const payload of [
          { event: "MARKED_SENT", reference: marker + "ح" },
          { event: "MARKED_SENT", reference: "\u0000" },
          { event: "MARKED_SENT", image_url: "unsupported" },
          { event: "VERIFIED_MANUALLY", reference: "unsupported" },
        ]
      ) {
        equal(
          (await post(
            request("booking.depositEvent", payload, booking, version + 1),
            "client",
          )).status,
          400,
        );
      }
      const sent = deposit("MARKED_SENT", booking, version + 1, {
        reference: marker,
      });
      const claim = await post(sent, "client");
      equal(claim.status, 200, claim.body.error?.message_key);
      equal(claim.body.state, "MARKED_SENT");
      equal((await state(booking)).booking_status, "AWAITING_DEPOSIT");
      const stale = await post(verifyBeforeClaim, "owner");
      equal(stale.body.error.code, "VERSION_CONFLICT");
      const verify = deposit("VERIFIED_MANUALLY", booking, version + 2);
      const confirmed = await post(verify, "owner");
      equal(confirmed.status, 200, confirmed.body.error?.message_key);
      equal(confirmed.body.state, "VERIFIED_MANUALLY");
      deepEqual(
        await post({ ...verify, request_id: crypto.randomUUID() }, "owner"),
        confirmed,
      );
      const saved = await state(booking);
      equal(saved.booking_status, "CONFIRMED");
      equal(saved.payment_reference, marker);
      equal(saved.verified_by, actors.get("owner"));
      equal(saved.verified, true);
      const [allocation] = await admin`
        select r.reservation_kind, r.reservation_status
        from public.booking_item_allocations a join public.booking_items i on i.id = a.booking_item_id
        join public.resource_reservations r on r.id = a.resource_reservation_id where i.booking_id = ${booking}
      `;
      deepEqual({ ...allocation }, {
        reservation_kind: "CONFIRMED_BOOKING",
        reservation_status: "ACTIVE",
      });
      const containsReference = `%${marker}%`;
      const [redacted] = await admin`
        select
          not exists (select 1 from public.booking_events e where e.booking_id = ${booking} and to_jsonb(e)::text like ${containsReference}) as events,
          not exists (select 1 from public.audit_events a where a.target_id = ${booking} and to_jsonb(a)::text like ${containsReference}) as audit,
          not exists (select 1 from private.outbox_events o where o.aggregate_id = ${booking} and o.payload::text like ${containsReference}) as outbox
      `;
      deepEqual({ ...redacted }, { events: true, audit: true, outbox: true });
      for (
        const [actor, references] of [["client", [marker]], [
          "scheduler",
          [],
        ]] as const
      ) {
        const visible = await admin.begin(async (tx) => {
          await tx`set local role authenticated`;
          const actorId = actors.get(actor)!;
          await tx`
            select set_config('request.jwt.claim.sub', ${actorId}, true),
              set_config('request.jwt.claims', ${
            JSON.stringify({ sub: actorId, role: "authenticated" })
          }, true)
          `;
          const rows = await tx`
            select payment_reference from public.booking_deposits where booking_id = ${booking}
          `;
          return rows.map((row) => row.payment_reference);
        });
        deepEqual(visible, references);
      }
      equal(
        (await post(refund("REFUND_PENDING", booking, saved.version), "owner"))
          .body.error.message_key,
        "REFUND_NOT_DUE",
      );

      const lazy = await createBooking("2100-07-02");
      await makeDue(lazy.booking);
      await expectLate(
        deposit("VERIFIED_MANUALLY", lazy.booking, lazy.version),
      );

      const swept = await createBooking("2100-07-03");
      equal(
        (await post(deposit("MARKED_SENT", swept.booking, 1), "client")).status,
        200,
      );
      await makeDue(swept.booking);
      const [sweep] =
        await admin`select command.expire_due_booking_holds() as count`;
      equal(sweep.count, 1);
      equal((await state(swept.booking)).version, 3);
      equal(
        (await post(deposit("VERIFIED_MANUALLY", swept.booking, 1), "owner"))
          .body.error.code,
        "VERSION_CONFLICT",
      );
      equal((await state(swept.booking)).deposit_status, "MARKED_SENT");
      await expectLate(deposit("VERIFIED_MANUALLY", swept.booking, 2));

      const waiting = await createBooking("2100-07-04");
      await makeDue(waiting.booking, 3);
      let checking: Promise<void> | undefined;
      await admin.begin(async (tx) => {
        await tx`select id from public.resources where id = ${artist} for update`;
        checking = expectLate(deposit("VERIFIED_MANUALLY", waiting.booking, 1));
        // Attach a handler while the assertion promise waits for the resource lock.
        checking.catch(() => {});
        const expireAt = Date.now() + 2300;
        for (;;) {
          const [active] = await admin`
            select exists (
              select 1 from pg_stat_activity where usename = 'edge_command'
                and wait_event_type = 'Lock' and query like '%booking_deposit_event%'
            ) as blocked
          `;
          if (active.blocked) break;
          ok(
            Date.now() < expireAt,
            "manual verification should wait on the artist lock",
          );
          await new Promise((resolve) => setTimeout(resolve, 25));
        }
        await tx`
          select pg_sleep(greatest(0, extract(epoch from deposit_hold_expires_at - clock_timestamp()) + 0.05))
          from public.service_bookings where id = ${waiting.booking}
        `;
      });
      await checking;

      const disputed = await createBooking("2100-07-05");
      equal(
        (await post(deposit("MARKED_SENT", disputed.booking, 1), "client"))
          .status,
        200,
      );
      equal(
        (await post(
          deposit("FAILED_OR_DISPUTED", disputed.booking, 2),
          "client",
        )).body.state,
        "FAILED_OR_DISPUTED",
      );
      const [opened] = await admin`
        select id, dispute_status from public.booking_disputes where booking_id = ${disputed.booking}
      `;
      equal(opened.dispute_status, "OPEN");
      equal((await state(disputed.booking)).booking_status, "AWAITING_DEPOSIT");
      const pending = refund("REFUND_PENDING", disputed.booking, 3, opened.id);
      equal(
        (await post(pending, "owner")).body.error.message_key,
        "REFUND_NOT_DUE",
      );
      equal((await post(pending, "client")).status, 403);
      // Dispute moderation in M3-09 supplies this decision.
      await admin`
        update public.booking_disputes set dispute_status = 'RESOLVED', resolution_code = 'REFUND_DUE',
          resolved_by = ${actors.get(
        "moderator",
      )!}, resolved_at = clock_timestamp() where id = ${opened.id}
      `;
      equal((await post(pending, "owner")).body.state, "REFUND_PENDING");
      const close = refund("REFUNDED", disputed.booking, 4, opened.id);
      equal(
        (await post(close, "moderator-aal1")).body.error.code,
        "MFA_REQUIRED",
      );
      equal(
        (await post(
          refund("REFUNDED", disputed.booking, 4, crypto.randomUUID()),
          "moderator",
        )).status,
        403,
      );
      equal((await post(close, "moderator")).body.state, "REFUNDED");
      equal(
        (await post(refund("REFUNDED", disputed.booking, 5), "owner")).body
          .error.code,
        "ILLEGAL_TRANSITION",
      );
      const [recorded] = await admin`
        select actor_kind, event_type from public.booking_events
        where booking_id = ${disputed.booking} and event_type = 'REFUND_CLOSED_BY_MODERATION'
      `;
      deepEqual({ ...recorded }, {
        actor_kind: "ADMIN",
        event_type: "REFUND_CLOSED_BY_MODERATION",
      });

      // A versioned cancellation rule can allow a refund, with no current-policy lookup.
      const policy = crypto.randomUUID();
      const serviceWithoutCapacity = crypto.randomUUID();
      const resourceFreeService = crypto.randomUUID();
      await admin`
        insert into public.policies(id, brand_id, version, refund_rules)
        values (${policy}, ${brand}, 2, '{"on_cancellation":{"CANCELLED_BY_BUSINESS":true}}')
      `;
      await admin`
        insert into public.services (id, brand_id, category_id, name)
        values (${serviceWithoutCapacity}, ${brand}, '33000000-0000-4000-8000-000000000003', 'Resource-free fixture')
      `;
      await admin`
        insert into public.branch_services (id, brand_id, branch_id, service_id, price_amount,
          duration_min, location_modes, deposit_mode, deposit_value, hold_policy, policy_id)
        values (${resourceFreeService}, ${brand}, ${branch}, ${serviceWithoutCapacity},
          150,60,array['IN_BRANCH']::public.location_mode[],'FIXED',50,'HOLD_ON_DEPOSIT',${policy})
      `;
      for (const [offset, actor] of ["client", "owner"].entries()) {
        const free = await createBooking(
          `2100-07-0${6 + offset}`,
          resourceFreeService,
        );
        equal((await state(free.booking)).valid_deadline, true);
        equal(
          (await post(deposit("VERIFIED_MANUALLY", free.booking, 1), "owner"))
            .body.state,
          "VERIFIED_MANUALLY",
        );
        await admin`
          update public.service_bookings set booking_status = 'CANCELLED_BY_BUSINESS', version = version + 1 where id = ${free.booking}
        `;
        equal(
          (await post(refund("REFUND_PENDING", free.booking, 3), "owner")).body
            .state,
          "REFUND_PENDING",
        );
        equal(
          (await post(refund("REFUNDED", free.booking, 4), actor)).body.state,
          "REFUNDED",
        );
        const [completion] = await admin`
          select event_type from public.booking_events where booking_id = ${free.booking} and to_status = 'REFUNDED'
        `;
        equal(
          completion.event_type,
          actor === "client" ? "REFUND_ACKNOWLEDGED" : "REFUND_MARKED_SENT",
        );
      }
      const freeExpired = await createBooking(
        "2100-07-08",
        resourceFreeService,
      );
      await makeDue(freeExpired.booking);
      await expectLate(deposit("VERIFIED_MANUALLY", freeExpired.booking, 1));

      const blocked = await createBooking("2100-07-09");
      await admin`
        insert into public.time_blocks(brand_id, branch_id, start_at, end_at, reason_code)
        select brand_id, branch_id, scheduled_start_at, scheduled_end_at, 'CLOSED'
        from public.service_bookings where id = ${blocked.booking}
      `;
      const denied = await post(
        deposit("VERIFIED_MANUALLY", blocked.booking, 1),
        "owner",
      );
      equal(denied.body.error.code, "SLOT_UNAVAILABLE");
      const blockedState = await state(blocked.booking);
      equal(blockedState.deposit_status, "REQUIRED");
      equal(blockedState.booking_status, "AWAITING_DEPOSIT");
      equal(blockedState.version, 1);
      const [held] = await admin`
        select reservation_kind, reservation_status from public.resource_reservations
        where source_id = ${blocked.booking}
      `;
      deepEqual({ ...held }, {
        reservation_kind: "TEMP_HOLD",
        reservation_status: "ACTIVE",
      });
    } finally {
      await server.shutdown();
      await sql.end();
      await admin.end();
    }
  },
});
