import { deepEqual, equal, ok } from "node:assert/strict";
import postgres from "npm:postgres@4.2.0";
import type { Authenticate } from "../../_shared/auth.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBookingCommandCaller } from "../db.ts";
import { createBookingCommandHandler } from "../handler.ts";

function localEnv(name: string): string | undefined {
  return Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
}

const edgeUrl = localEnv("TEST_EDGE_COMMAND_DB_URL");
const fixtureUrl = localEnv("TEST_RESERVATION_DB_URL");
const branch = "33000000-0000-4000-8000-000000000002";
const service = "33000000-0000-4000-8000-000000000006";
const approvalService = "36000000-0000-4000-8000-000000000031";
const depositService = "35000000-0000-4000-8000-000000000022";
const policyService = "39000000-0000-4000-8000-000000000007";
const defaultPolicy = "33000000-0000-4000-8000-000000000005";
const artist = "33000000-0000-4000-8000-000000000007";
const actors = new Map([
  ["client", "39000000-0000-4000-8000-000000000010"],
  ["owner", "35000000-0000-4000-8000-000000000002"],
  ["manager", "35000000-0000-4000-8000-000000000003"],
  ["scheduler", "36000000-0000-4000-8000-000000000004"],
]);

function changeTime(start: string, minutes: number): string {
  return new Date(Date.parse(start) + minutes * 60_000).toISOString();
}

Deno.test({
  name:
    "AT-14/AT-16: atomic reschedule, snapshot policy, cancellation, and a concurrent booking",
  ignore: !edgeUrl || !fixtureUrl,
  async fn() {
    const fixture = new URL(fixtureUrl!);
    if (
      !["127.0.0.1", "localhost", "[::1]"].includes(fixture.hostname) ||
      new URL(edgeUrl!).host !== fixture.host
    ) {
      throw new Error(
        "Booking change tests require a disposable loopback database",
      );
    }
    const admin = postgres(fixture.href, {
      ssl: false,
      max: 2,
      prepare: false,
    });
    const firstSql = connectCommandDatabase(edgeUrl!);
    const secondSql = connectCommandDatabase(edgeUrl!);
    const authenticate: Authenticate = (request) => {
      const actorId = actors.get(
        request.headers.get("authorization")?.slice(7) ?? "",
      );
      return Promise.resolve(
        actorId
          ? { kind: "authenticated", actorId, aal: "aal1" }
          : { kind: "anonymous" },
      );
    };
    const deps = { authenticate, allowedOrigins: [], log: () => {} };
    const handlers = [firstSql, secondSql].map((sql) =>
      createBookingCommandHandler({
        ...deps,
        callCommand: createBookingCommandCaller(sql),
      })
    );
    const server = Deno.serve(
      { hostname: "127.0.0.1", port: 0, onListen: () => {} },
      (request) =>
        handlers[new URL(request.url).pathname.endsWith("/other") ? 1 : 0](
          request,
        ),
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
    async function post(
      body: ReturnType<typeof request>,
      actor?: string,
      other = false,
    ) {
      const response = await fetch(
        `http://127.0.0.1:${server.addr.port}/booking-command${
          other ? "/other" : ""
        }`,
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            ...(actor ? { authorization: `Bearer ${actor}` } : {}),
          },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(8000),
        },
      );
      return { status: response.status, body: await response.json() };
    }
    async function selection(date: string, branchService = service, index = 0) {
      const payload = {
        branch_id: branch,
        location_mode: "IN_BRANCH",
        items: [{
          branch_service_id: branchService,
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
      ok(slots[index], `missing fixture slot ${index} for ${date}`);
      const { start_at_utc, plan_kind } = slots[index];
      return {
        ...payload,
        start_at_utc,
        plan_kind,
        quote_hash: quote.quote_hash,
      };
    }
    async function book(
      payload: Awaited<ReturnType<typeof selection>>,
      state = "CONFIRMED",
    ) {
      const response = await post(
        request("booking.request", payload),
        "client",
      );
      equal(response.status, 200, response.body.error?.message_key);
      equal(response.body.state, state);
      return response.body.entity_id as string;
    }
    function move(id: string, version: number, start_at_utc: string) {
      return request("booking.reschedule", { start_at_utc }, id, version);
    }
    function cancel(id: string, version: number, reason_code?: string) {
      return request(
        "booking.cancel",
        reason_code ? { reason_code } : {},
        id,
        version,
      );
    }
    async function record(booking: string) {
      const [row] = await admin`
        select b.booking_status, b.version, b.total_snapshot::text,
          b.scheduled_start_at, b.scheduled_end_at,
          i.unit_price_snapshot::text, i.duration_snapshot,
          extract(epoch from i.end_at - i.start_at)::integer as duration_seconds,
          a.resource_reservation_id
        from public.service_bookings b join public.booking_items i on i.booking_id = b.id
        left join public.booking_item_allocations a on a.booking_item_id = i.id where b.id = ${booking}
      `;
      return row;
    }
    async function statusOf(id: string) {
      const [row] =
        await admin`select reservation_status from public.resource_reservations where id = ${id}`;
      return row.reservation_status;
    }
    async function waitForBlockedCommands(count: number) {
      const deadline = Date.now() + 2600;
      for (;;) {
        const [blocked] = await admin`
          select count(*)::int as waiting from pg_stat_activity
          where usename = 'edge_command' and wait_event_type = 'Lock'
            and (query like '%booking_reschedule%' or query like '%booking_request%')
        `;
        if (blocked.waiting === count) return;
        ok(
          Date.now() < deadline,
          `expected ${count} booking commands behind the resource lock`,
        );
        await new Promise((resolve) => setTimeout(resolve, 25));
      }
    }

    try {
      const originalSlot = await selection("2100-09-01");
      const original = await book(originalSlot);
      const snapshot = await record(original);
      const overlapStart = changeTime(originalSlot.start_at_utc, 30);
      const overlap = move(original, 1, overlapStart);
      equal((await post(overlap)).status, 401);
      equal((await post(overlap, "manager")).status, 403);
      equal((await post(overlap, "client")).status, 403);
      equal((await post(cancel(original, 1), "client")).status, 403);
      equal((await post(cancel(original, 1), "scheduler")).status, 400);
      equal(
        (await post(move(original, 1, originalSlot.start_at_utc), "owner")).body
          .error.message_key,
        "RESCHEDULE_TIME_UNCHANGED",
      );
      equal(
        (await post(move(original, 1, "2100-13-01T11:00:00Z"), "owner")).status,
        400,
      );
      equal(
        (await post(
          request(
            "booking.reschedule",
            {
              start_at_utc: originalSlot.start_at_utc,
              duration_min: 3,
            },
            original,
            1,
          ),
          "owner",
        )).status,
        400,
      );
      await admin`update public.branch_services set price_amount = 222, duration_min = 90 where id = ${service}`;
      const moved = await post(overlap, "scheduler");
      equal(moved.status, 200, moved.body.error?.message_key);
      equal(moved.body.state, "CONFIRMED");
      equal(moved.body.version, 2);
      deepEqual(
        await post(
          { ...overlap, request_id: crypto.randomUUID() },
          "scheduler",
        ),
        moved,
      );
      const replacement = await record(original);
      equal(replacement.scheduled_start_at.toISOString(), overlapStart);
      equal(replacement.duration_seconds, 3600);
      equal(replacement.duration_snapshot, snapshot.duration_snapshot);
      equal(replacement.unit_price_snapshot, snapshot.unit_price_snapshot);
      equal(replacement.total_snapshot, snapshot.total_snapshot);
      equal(await statusOf(snapshot.resource_reservation_id), "RELEASED");
      equal(await statusOf(replacement.resource_reservation_id), "ACTIVE");

      const blockedSlot = await selection("2100-09-01");
      const occupying = await book(blockedSlot);
      const occupyingReservation =
        (await record(occupying)).resource_reservation_id;
      const conflict = move(original, 2, blockedSlot.start_at_utc);
      const unavailable = await post(conflict, "owner");
      equal(unavailable.body.error.code, "SLOT_UNAVAILABLE");
      const alternatives = JSON.parse(unavailable.body.next_action).slots;
      ok(alternatives.length > 0);
      for (const slot of alternatives) {
        equal(
          Date.parse(slot.end_at_utc) - Date.parse(slot.start_at_utc),
          3_600_000,
        );
      }
      deepEqual(await post(conflict, "owner"), unavailable);
      deepEqual({ ...await record(original) }, { ...replacement });
      equal(await statusOf(replacement.resource_reservation_id), "ACTIVE");
      equal(await statusOf(occupyingReservation), "ACTIVE");
      equal(
        (await post(cancel(original, 1, "BUSINESS_UNAVAILABLE"), "owner")).body
          .error.code,
        "VERSION_CONFLICT",
      );
      const canceller = cancel(original, 2, "BUSINESS_UNAVAILABLE");
      const cancelled = await post(canceller, "scheduler");
      equal(cancelled.body.state, "CANCELLED_BY_BUSINESS");
      deepEqual(JSON.parse(cancelled.body.next_action), {
        deposit_consequence: "NONE",
      });
      deepEqual(await post(canceller, "scheduler"), cancelled);
      equal(await statusOf(replacement.resource_reservation_id), "RELEASED");
      equal(await statusOf(occupyingReservation), "ACTIVE");

      const pending = await book(
        await selection("2100-09-02", approvalService),
        "REQUESTED",
      );
      equal(
        (await post(move(pending, 1, "2100-09-02T12:00:00Z"), "owner")).body
          .error.code,
        "ILLEGAL_TRANSITION",
      );
      equal(
        (await post(cancel(pending, 1, "SCHEDULE_CHANGE"), "owner")).body.state,
        "CANCELLED_BY_BUSINESS",
      );

      const protectedSlot = await selection("2100-09-03", policyService);
      const protectedBooking = await book(protectedSlot, "AWAITING_DEPOSIT");
      const cutoffSlot = await selection("2100-09-05", policyService);
      const cutoffBooking = await book(cutoffSlot, "AWAITING_DEPOSIT");
      const waiting = await record(protectedBooking);
      equal(await statusOf(waiting.resource_reservation_id), "ACTIVE");
      equal(
        (await post(
          request(
            "booking.depositEvent",
            { event: "VERIFIED_MANUALLY" },
            protectedBooking,
            1,
          ),
          "owner",
        )).body.state,
        "VERIFIED_MANUALLY",
      );
      const verifyCutoff = request(
        "booking.depositEvent",
        { event: "VERIFIED_MANUALLY" },
        cutoffBooking,
        1,
      );
      equal(
        (await post(verifyCutoff, "owner")).body.state,
        "VERIFIED_MANUALLY",
      );
      await admin`update public.branch_services set policy_id = ${defaultPolicy} where id = ${policyService}`;
      const clientMove = move(
        protectedBooking,
        2,
        changeTime(protectedSlot.start_at_utc, 15),
      );
      equal((await post(clientMove, "client")).body.state, "CONFIRMED");
      const clientCancel = await post(cancel(protectedBooking, 3), "client");
      equal(clientCancel.body.state, "CANCELLED_BY_CLIENT");
      deepEqual(JSON.parse(clientCancel.body.next_action), {
        deposit_consequence: "REFUND_DUE",
      });
      equal(
        (await post(
          request(
            "booking.refundEvent",
            { event: "REFUND_PENDING" },
            protectedBooking,
            4,
          ),
          "owner",
        )).body.state,
        "REFUND_PENDING",
      );

      // Move the fixture's cutoff just ahead of the command. The new slot is
      // distant so only the original booking's cutoff can make the move fail.
      const [cutoff] = await admin`
        update public.service_bookings
        set scheduled_start_at = clock_timestamp() + interval '120 minutes 3 seconds'
        where id = ${cutoffBooking}
        returning (scheduled_start_at - interval '120 minutes')::text as instant
      `;
      const beforeCutoff = await record(cutoffBooking);
      let untilCutoff: ReturnType<typeof post> | undefined;
      await admin.begin(async (tx) => {
        await tx`select id from public.resources where id = ${artist} for update`;
        untilCutoff = post(
          move(cutoffBooking, 2, changeTime(cutoffSlot.start_at_utc, 15)),
          "client",
        );
        untilCutoff.catch(() => {});
        await waitForBlockedCommands(1);
        await tx`select pg_sleep(greatest(0, extract(epoch from ${cutoff.instant}::timestamptz - clock_timestamp()) + 0.05))`;
      });
      equal(
        (await untilCutoff!).body.error.message_key,
        "RESCHEDULE_CUTOFF_PASSED",
      );
      equal(
        (await post(cancel(cutoffBooking, 2), "client")).body.error.message_key,
        "CANCELLATION_CUTOFF_PASSED",
      );
      equal((await record(cutoffBooking)).version, 2);
      equal(await statusOf(beforeCutoff.resource_reservation_id), "ACTIVE");

      const expiry = await book(
        await selection("2100-09-06", depositService),
        "AWAITING_DEPOSIT",
      );
      await admin`update public.service_bookings set deposit_hold_expires_at = clock_timestamp() where id = ${expiry}`;
      const expiredCancel = cancel(expiry, 1, "BUSINESS_UNAVAILABLE");
      const expiredResult = await post(expiredCancel, "owner");
      equal(expiredResult.body.error.code, "HOLD_EXPIRED");
      deepEqual(await post(expiredCancel, "owner"), expiredResult);
      const late = await post(
        request(
          "booking.depositEvent",
          { event: "VERIFIED_MANUALLY" },
          expiry,
          1,
        ),
        "owner",
      );
      equal(late.body.next_action, "REBOOK_OR_REFUND");
      const [expired] = await admin`
        select b.booking_status, d.deposit_status from public.service_bookings b
        join public.booking_deposits d on d.booking_id = b.id where b.id = ${expiry}
      `;
      deepEqual({ ...expired }, {
        booking_status: "EXPIRED",
        deposit_status: "VERIFIED_MANUALLY",
      });

      const raceDay = "2100-09-04";
      const raceBooking = await book(await selection(raceDay));
      const previous = await record(raceBooking);
      const raceTarget = await selection(raceDay, service, 8);
      let racers: Promise<Awaited<ReturnType<typeof post>>[]> | undefined;
      await admin.begin(async (tx) => {
        await tx`select id from public.resources where id = ${artist} for update`;
        racers = Promise.all([
          post(move(raceBooking, 1, raceTarget.start_at_utc), "owner"),
          post(request("booking.request", raceTarget), "client", true),
        ]);
        racers.catch(() => {});
        await waitForBlockedCommands(2);
      });
      const [raceMove, raceRequest] = await racers!;
      equal(
        [raceMove.status, raceRequest.status].filter((status) => status === 200)
          .length,
        1,
      );
      const loser = raceMove.status === 200 ? raceRequest : raceMove;
      equal(loser.body.error.code, "SLOT_UNAVAILABLE");
      equal(
        await statusOf(previous.resource_reservation_id),
        raceMove.status === 200 ? "RELEASED" : "ACTIVE",
      );
      const [target] = await admin`
        select count(*)::int as live from public.resource_reservations
        where branch_id = ${branch} and reservation_status = 'ACTIVE'
          and start_at = ${raceTarget.start_at_utc}::text::timestamptz
      `;
      equal(target.live, 1);
    } finally {
      await server.shutdown();
      await Promise.all([firstSql.end(), secondSql.end(), admin.end()]);
    }
  },
});
