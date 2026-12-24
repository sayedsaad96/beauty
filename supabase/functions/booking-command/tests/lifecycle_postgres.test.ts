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
const actors = new Map([
  ["owner", "35000000-0000-4000-8000-000000000002"],
  ["manager", "35000000-0000-4000-8000-000000000003"],
  ["client", "3a000000-0000-4000-8000-000000000001"],
  ["outsider", "3a000000-0000-4000-8000-000000000002"],
]);
const completion = "3a000000-0000-4000-8000-000000000011";
const noShow = "3a000000-0000-4000-8000-000000000012";
const inWindow = "3a000000-0000-4000-8000-000000000013";
const due = "3a000000-0000-4000-8000-000000000014";
const manual = "3a000000-0000-4000-8000-000000000015";
const unknown = "3a000000-0000-4000-8000-000000000016";
const oldNoShow = "3a000000-0000-4000-8000-000000000017";

function command(
  name: string,
  aggregate_id: string,
  expected_version: number,
  payload: object = {},
) {
  return {
    command: name,
    aggregate_id,
    expected_version,
    payload,
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
  };
}

Deno.test({
  name:
    "AT-16/AT-38: completion, no-show challenge, and review eligibility through booking HTTP",
  ignore: !edgeUrl || !fixtureUrl,
  async fn() {
    const fixture = new URL(fixtureUrl!);
    if (
      !["127.0.0.1", "localhost", "[::1]"].includes(fixture.hostname) ||
      new URL(edgeUrl!).host !== fixture.host
    ) {
      throw new Error(
        "Booking lifecycle tests require a disposable loopback database",
      );
    }
    const admin = postgres(fixture.href, {
      ssl: false,
      max: 2,
      prepare: false,
    });
    const sql = connectCommandDatabase(edgeUrl!);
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
    const server = Deno.serve(
      { hostname: "127.0.0.1", port: 0, onListen: () => {} },
      createBookingCommandHandler({
        authenticate,
        callCommand: createBookingCommandCaller(sql),
        allowedOrigins: [],
        log: () => {},
      }),
    );
    async function post(body: ReturnType<typeof command>, actor: string) {
      const response = await fetch(
        `http://127.0.0.1:${server.addr.port}/booking-command`,
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(8000),
        },
      );
      return { status: response.status, body: await response.json() };
    }
    async function booking(id: string) {
      const [row] = await admin`
        select booking_status, version, completed_at, client_completion_ack_at, review_eligible_at
        from public.service_bookings where id = ${id}
      `;
      return row;
    }
    async function checkReservation(id: string) {
      const rows = await admin`
        select reservation_kind, reservation_status from public.resource_reservations where source_id = ${id}
      `;
      deepEqual(rows.map((row) => ({ ...row })), [
        { reservation_kind: "CONFIRMED_BOOKING", reservation_status: "ACTIVE" },
      ]);
    }

    try {
      const complete = command("booking.complete", completion, 1);
      equal((await post(complete, "client")).status, 403);
      equal((await post(complete, "manager")).status, 403);
      equal(
        (await post(complete, "owner")).body.error.message_key,
        "BOOKING_NOT_STARTED",
      );
      equal(
        (await post(
          command("booking.complete", completion, 1, { completed_at: "LOCAL" }),
          "owner",
        )).status,
        400,
      );
      equal(
        (await post(
          command("booking.clientAckCompletion", completion, 1),
          "client",
        )).body.error.message_key,
        "BOOKING_NOT_COMPLETED",
      );
      equal((await booking(completion)).version, 1);
      await admin`update public.service_bookings set scheduled_start_at = clock_timestamp() - interval '1 hour' where id = ${completion}`;
      const completed = await post(complete, "owner");
      equal(completed.status, 200, completed.body.error?.message_key);
      equal(completed.body.state, "COMPLETED");
      deepEqual(
        await post({ ...complete, request_id: crypto.randomUUID() }, "owner"),
        completed,
      );
      const record = await booking(completion);
      ok(record.completed_at);
      equal(record.client_completion_ack_at, null);
      equal(record.review_eligible_at, null);
      await checkReservation(completion);

      const ack = command("booking.clientAckCompletion", completion, 2);
      equal((await post(ack, "owner")).status, 403);
      equal((await post(ack, "outsider")).status, 403);
      equal(
        (await post(
          command("booking.clientAckCompletion", completion, 1),
          "client",
        )).body.error.code,
        "VERSION_CONFLICT",
      );
      const confirmed = await post(ack, "client");
      equal(confirmed.status, 200, confirmed.body.error?.message_key);
      deepEqual(await post(ack, "client"), confirmed);
      const acknowledged = await booking(completion);
      ok(acknowledged.client_completion_ack_at);
      ok(acknowledged.review_eligible_at);
      equal(
        (await post(
          command("booking.clientAckCompletion", completion, 3),
          "client",
        )).body.error.message_key,
        "COMPLETION_ALREADY_ACKNOWLEDGED",
      );

      const dispute = command("booking.reportDispute", completion, 3, {
        reason_code: "QUALITY",
      });
      equal((await post(dispute, "outsider")).status, 403);
      equal(
        (await post(
          command("booking.reportDispute", completion, 3, {
            reason_code: "UNSUPPORTED",
          }),
          "client",
        )).status,
        400,
      );
      const opened = await post(dispute, "client");
      equal(opened.status, 200, opened.body.error?.message_key);
      equal(opened.body.state, "COMPLETED");
      const { dispute_id } = JSON.parse(opened.body.next_action);
      ok(dispute_id);
      deepEqual(
        await post({ ...dispute, request_id: crypto.randomUUID() }, "client"),
        opened,
      );
      equal((await booking(completion)).review_eligible_at, null);
      const [persisted] = await admin`
        select count(*)::int as disputes, min(dispute_status) as status
        from public.booking_disputes where booking_id = ${completion}
      `;
      deepEqual({ ...persisted }, { disputes: 1, status: "OPEN" });
      await admin`update public.booking_disputes set dispute_status = 'UNDER_REVIEW' where id = ${dispute_id}`;
      const [frozen] =
        await admin`select command._recompute_review_eligibility(${completion}) as eligible`;
      equal(frozen.eligible, null);
      await admin`
        update public.booking_disputes set dispute_status = 'RESOLVED', resolution_code = 'REVIEW_CLEARED',
          resolved_by = ${actors.get(
        "owner",
      )!}, resolved_at = clock_timestamp() where id = ${dispute_id}
      `;
      const [again] =
        await admin`select command._recompute_review_eligibility(${completion}) as eligible`;
      ok(again.eligible);
      equal((await booking(completion)).version, 4);

      const [pendingReview] =
        await admin`select command._recompute_review_eligibility(${inWindow}) as eligible`;
      equal(pendingReview.eligible, null);
      const [threshold] = await admin`
        update public.service_bookings set completed_at = clock_timestamp() - interval '72 hours' + interval '3 seconds'
        where id = ${inWindow} returning (completed_at + interval '72 hours')::text as deadline
      `;
      let waitingSweep: PromiseLike<{ eligible: Date | null }[]> | undefined;
      await admin.begin(async (tx) => {
        await tx`select id from public.service_bookings where id = ${inWindow} for update`;
        const sweep = admin<{ eligible: Date | null }[]>`
          select command._recompute_review_eligibility(${inWindow}) as eligible
        `.execute();
        waitingSweep = sweep;
        sweep.catch(() => {});
        const deadline = Date.now() + 2400;
        for (;;) {
          await tx`select pg_stat_clear_snapshot()`;
          const [activity] = await tx`
            select exists (
              select 1 from pg_stat_activity
              where pid <> pg_backend_pid() and wait_event_type = 'Lock'
                and query like '%select command._recompute_review_eligibility%'
            ) as waiting
          `;
          if (activity.waiting) break;
          ok(
            Date.now() < deadline,
            "the review sweep should be waiting on the booking row",
          );
          await new Promise((resolve) => setTimeout(resolve, 25));
        }
        await tx`
          select pg_sleep(greatest(0, extract(epoch from ${threshold.deadline}::timestamptz - clock_timestamp()) + 0.05))
        `;
      });
      const [afterWait] = await waitingSweep!;
      ok(
        afterWait.eligible,
        "the sweep observes the elapsed window after acquiring the lock",
      );
      const [eligibleReview] =
        await admin`select command._recompute_review_eligibility(${due}) as eligible`;
      ok(eligibleReview.eligible);
      const [repeatReview] =
        await admin`select command._recompute_review_eligibility(${due}) as eligible`;
      deepEqual(eligibleReview, repeatReview);
      equal((await booking(due)).client_completion_ack_at, null);

      await admin`update public.app_config set value = '45'::jsonb where key = 'no_show_grace_minutes'`;
      const miss = command("booking.markNoShow", noShow, 1);
      equal((await post(miss, "client")).status, 403);
      equal(
        (await post(miss, "owner")).body.error.message_key,
        "NO_SHOW_GRACE_NOT_ELAPSED",
      );
      const premature = command("booking.reportDispute", noShow, 1, {
        reason_code: "NO_SHOW_CONTESTED",
      });
      equal(
        (await post(premature, "client")).body.error.message_key,
        "BOOKING_NOT_NO_SHOW",
      );
      await admin`update public.service_bookings set scheduled_start_at = clock_timestamp() - interval '46 minutes' where id = ${noShow}`;
      equal((await post(miss, "owner")).body.state, "NO_SHOW");
      await checkReservation(noShow);
      const challenged = await post(
        command("booking.reportDispute", noShow, 2, {
          reason_code: "NO_SHOW_CONTESTED",
        }),
        "client",
      );
      equal(challenged.status, 200, challenged.body.error?.message_key);
      equal(challenged.body.state, "NO_SHOW");
      equal(
        (await post(
          command("booking.reportDispute", oldNoShow, 1, {
            reason_code: "NO_SHOW_CONTESTED",
          }),
          "client",
        )).body.error.message_key,
        "NO_SHOW_DISPUTE_WINDOW_CLOSED",
      );
      const lateOtherReason = command("booking.reportDispute", oldNoShow, 1, {
        reason_code: "OTHER",
      });
      equal(
        (await post(lateOtherReason, "client")).body.error.message_key,
        "NO_SHOW_DISPUTE_WINDOW_CLOSED",
      );
      const safety = await post(
        command("booking.reportDispute", oldNoShow, 1, {
          reason_code: "SAFETY",
        }),
        "owner",
      );
      equal(safety.status, 200, safety.body.error?.message_key);

      equal(
        (await post(command("booking.complete", manual, 1), "owner")).body
          .state,
        "COMPLETED",
      );
      await admin`update public.service_bookings set completed_at = scheduled_start_at + interval '30 minutes' where id = ${manual}`;
      const [neverManual] =
        await admin`select command._recompute_review_eligibility(${manual}) as eligible`;
      equal(neverManual.eligible, null);
      equal(
        (await post(command("booking.complete", unknown, 1), "owner")).body
          .state,
        "COMPLETED",
      );
      equal(
        (await post(
          command("booking.clientAckCompletion", unknown, 2),
          "client",
        )).body.state,
        "COMPLETED",
      );
      equal((await booking(unknown)).review_eligible_at, null);

      const [trail] = await admin`
        select (select count(*)::int from public.booking_events where booking_id = ${completion}) as events,
          (select count(*)::int from public.audit_events where target_id = ${completion}) as audit,
          (select count(*)::int from private.outbox_events where aggregate_id = ${completion}) as outbox
      `;
      deepEqual({ ...trail }, { events: 3, audit: 3, outbox: 3 });
    } finally {
      await server.shutdown();
      await Promise.all([sql.end(), admin.end()]);
    }
  },
});
