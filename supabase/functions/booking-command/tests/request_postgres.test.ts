import { deepEqual, equal, notEqual, ok } from "node:assert/strict";
import postgres from "npm:postgres@4.2.0";
import { createAttributionSigner } from "../../_shared/attribution.ts";
import type { Authenticate } from "../../_shared/auth.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createBookingCommandCaller } from "../db.ts";
import { createBookingCommandHandler } from "../handler.ts";

function env(name: string): string | undefined {
  return Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
}

const edgeUrl = env("TEST_EDGE_COMMAND_DB_URL");
const fixtureUrl = env("TEST_RESERVATION_DB_URL");
const brand = "33000000-0000-4000-8000-000000000001";
const branch = "33000000-0000-4000-8000-000000000002";
const service = "33000000-0000-4000-8000-000000000006";
const depositService = "35000000-0000-4000-8000-000000000022";
const actors = {
  client: "35000000-0000-4000-8000-000000000001",
  owner: "35000000-0000-4000-8000-000000000002",
  manager: "35000000-0000-4000-8000-000000000003",
};

Deno.test({
  name:
    "AT-09/AT-15/AT-18: booking HTTP requests preserve quote, identity, attribution and permissions",
  ignore: !edgeUrl || !fixtureUrl,
  async fn() {
    const fixture = new URL(fixtureUrl!);
    if (
      !["127.0.0.1", "localhost", "[::1]"].includes(fixture.hostname) ||
      new URL(edgeUrl!).host !== fixture.host
    ) {
      throw new Error(
        "The booking integration test requires both roles on one disposable loopback database",
      );
    }
    const admin = postgres(fixture.href, {
      ssl: false,
      max: 1,
      prepare: false,
    });
    const sql = connectCommandDatabase(edgeUrl!);
    const attribution = createAttributionSigner("3a".repeat(32));
    const authenticate: Authenticate = (request) => {
      const bearer = request.headers.get("authorization")?.slice(7);
      const actorId = actors[bearer as keyof typeof actors];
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
        callCommand: createBookingCommandCaller(sql, attribution),
        allowedOrigins: [],
        log: () => {},
      }),
    );

    function request(command: string, payload: object) {
      return {
        command,
        payload,
        request_id: crypto.randomUUID(),
        idempotency_key: crypto.randomUUID(),
        aggregate_id: null,
        expected_version: null,
      };
    }
    async function post(
      body: ReturnType<typeof request>,
      actor?: keyof typeof actors,
    ) {
      const response = await fetch(
        `http://127.0.0.1:${server.addr.port}/booking-command`,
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
    async function selectSlot(branch_service_id: string) {
      const selection = {
        branch_id: branch,
        location_mode: "IN_BRANCH",
        items: [
          {
            branch_service_id,
            quantity: 1,
            execution_mode: "SEQUENTIAL",
            schedule_group: 0,
          },
        ],
      };
      const preview = await post(
        request("booking.preview", { ...selection, date: "2100-04-02" }),
      );
      equal(preview.status, 200, preview.body.error?.message_key);
      const { slots, quote } = JSON.parse(preview.body.next_action);
      ok(slots.length);
      const { start_at_utc, plan_kind } = slots[0];
      return {
        ...selection,
        start_at_utc,
        plan_kind,
        quote_hash: quote.quote_hash,
      };
    }
    async function booking(id: string) {
      const [row] = await admin<{
        origin: string;
        relationship: string;
        client_user_id: string | null;
        customer_id: string;
        linked_user_id: string | null;
        status: string;
        verified_by: string | null;
        events: number;
        active: number;
      }[]>`
        select b.booking_origin::text as origin, b.customer_relationship::text as relationship,
          b.client_user_id, b.brand_customer_id as customer_id, c.linked_user_id,
          d.deposit_status as status, d.verified_by,
          (select count(*)::int from public.booking_events e where e.booking_id=b.id) as events,
          (select count(*)::int from public.resource_reservations r where r.source_id=b.id and r.reservation_status='ACTIVE') as active
        from public.service_bookings b join public.brand_customers c on c.id=b.brand_customer_id
        join public.booking_deposits d on d.booking_id=b.id where b.id=${id}::uuid
      `;
      return row;
    }

    try {
      const selection = await selectSlot(service);
      equal((await post(request("booking.request", selection))).status, 401);
      equal(
        (await post(
          request("booking.request", {
            ...selection,
            booking_origin: "BRAND_SHARE_LINK",
          }),
          "client",
        )).status,
        400,
      );
      const stale = await post(
        request("booking.request", {
          ...selection,
          quote_hash: "0".repeat(64),
        }),
        "client",
      );
      equal(stale.status, 400, stale.body.error?.message_key);
      equal(stale.body.error.message_key, "QUOTE_CHANGED");
      equal(
        JSON.parse(stale.body.next_action).quote_hash,
        selection.quote_hash,
      );

      const malformedToken = request("booking.request", {
        ...selection,
        attribution_token: "tampered",
      });
      const first = await post(malformedToken, "client");
      equal(first.status, 200, first.body.error?.message_key);
      equal(first.body.state, "CONFIRMED");
      deepEqual(
        await post(
          { ...malformedToken, request_id: crypto.randomUUID() },
          "client",
        ),
        first,
      );
      const firstBooking = await booking(first.body.entity_id);
      equal(firstBooking.origin, "UNKNOWN");
      equal(firstBooking.client_user_id, actors.client);
      equal(firstBooking.active, 1);
      equal(firstBooking.events, 1);

      const now = Math.floor(Date.now() / 1000);
      const token = await attribution.issue({
        brand_id: brand,
        kind: "DISCOVERY",
        issued_at: now,
        expires_at: now + 300,
      });
      const newSlot = await selectSlot(service);
      const second = await post(
        request("booking.request", { ...newSlot, attribution_token: token }),
        "client",
      );
      equal(second.status, 200, second.body.error?.message_key);
      const secondBooking = await booking(second.body.entity_id);
      equal(secondBooking.origin, "MARKETPLACE_DISCOVERY");
      equal(secondBooking.customer_id, firstBooking.customer_id);
      equal(secondBooking.relationship, "NEW");

      const withDeposit = await selectSlot(depositService);
      const manual = {
        external_channel: "WHATSAPP",
        display_name: "External customer",
        phone_e164: "+201012345678",
        deposit_verified: true,
      };
      const denied = await post(
        request("booking.request", { ...withDeposit, manual }),
        "manager",
      );
      equal(denied.status, 403, denied.body.error?.message_key);
      const created = await post(
        request("booking.request", { ...withDeposit, manual }),
        "owner",
      );
      equal(created.status, 200, created.body.error?.message_key);
      equal(created.body.state, "CONFIRMED");
      const manualBooking = await booking(created.body.entity_id);
      equal(manualBooking.origin, "MANUAL_EXTERNAL");
      equal(manualBooking.status, "VERIFIED_MANUALLY");
      equal(manualBooking.verified_by, actors.owner);
      equal(manualBooking.client_user_id, null);
      equal(manualBooking.linked_user_id, null);
      notEqual(manualBooking.customer_id, firstBooking.customer_id);
    } finally {
      await server.shutdown();
      await Promise.all([sql.end(), admin.end()]);
    }
  },
});
