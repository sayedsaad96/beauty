import postgres, { type Sql, type TransactionSql } from "npm:postgres@4.2.0";
import { deepEqual, equal, ok } from "node:assert/strict";
import {
  connectCommandDatabase,
  runCommandTransaction,
} from "../../functions/_shared/db.ts";
import { CommandError } from "../../functions/_shared/errors.ts";
import type { RequestBody } from "../../functions/_shared/validate.ts";

const env = (name: string): string | undefined =>
  Deno.permissions.querySync({ name: "env", variable: name }).state ===
      "granted"
    ? Deno.env.get(name)
    : undefined;
const adminUrl = env("TEST_CONCURRENCY_ADMIN_DB_URL");
const edgeUrl = env("TEST_EDGE_COMMAND_DB_URL");
const disposable = env("TEST_CONCURRENCY_DISPOSABLE");
export const enabled = Boolean(adminUrl && edgeUrl && disposable === "1");
if ((adminUrl || edgeUrl || disposable) && !enabled) {
  throw new Error(
    "Concurrency tests require both database URLs and TEST_CONCURRENCY_DISPOSABLE=1",
  );
}
export const iterations = 200;
export interface Harness {
  admin: Sql;
  edge: ReturnType<typeof connectCommandDatabase>[];
  close(): Promise<void>;
}
export interface Fixture {
  brand: string;
  branch: string;
  service: string;
  branchService: string;
  policy: string;
  resource: string;
  resources: string[];
  owner: string;
  manager: string;
  clients: string[];
}
export interface Entrant {
  actor: string;
  scope: string;
  request: RequestBody;
  delayMs?: number;
}
export interface RaceHooks {
  onReady?: (pids: number[]) => Promise<void>;
  onRelease?: (pids: number[]) => Promise<void>;
}

export async function createHarness(): Promise<Harness> {
  if (!enabled) {
    throw new Error("Local disposable concurrency database was not configured");
  }
  const a = new URL(adminUrl!);
  const e = new URL(edgeUrl!);
  const local = (u: URL) =>
    ["postgres:", "postgresql:"].includes(u.protocol) &&
    ["127.0.0.1", "localhost", "[::1]"].includes(u.hostname) &&
    Boolean(u.username && u.password && u.pathname.length > 1) && !u.search &&
    !u.hash;
  if (
    !local(a) || !local(e) || a.hostname !== e.hostname || a.port !== e.port ||
    a.pathname !== e.pathname ||
    !/^edge_command(?:\.[a-z0-9]+)?$/.test(e.username)
  ) {
    throw new Error(
      "Concurrency tests require two logins to the same loopback database",
    );
  }
  const admin = postgres(a.href, {
    ssl: false,
    max: 4,
    prepare: false,
    connect_timeout: 5,
  });
  const edge = Array.from({ length: 3 }, () => connectCommandDatabase(e.href));
  try {
    const [aDb] = await admin<
      { name: string }[]
    >`select current_database() as name`;
    const [eDb] = await edge[0]<
      { name: string; name_user: string }[]
    >`select current_database() as name, current_user as name_user`;
    if (
      aDb.name !== eDb.name ||
      !/^edge_command(?:\.[a-z0-9]+)?$/.test(eDb.name_user)
    ) {
      throw new Error(
        "Concurrency logins did not resolve to the same database and edge role",
      );
    }
  } catch (error) {
    await Promise.allSettled([admin.end(), ...edge.map((s) => s.end())]);
    throw error;
  }
  return {
    admin,
    edge,
    async close() {
      await Promise.all([
        admin.end({ timeout: 5 }),
        ...edge.map((s) => s.end({ timeout: 5 })),
      ]);
    },
  };
}

export async function createFixture(
  h: Harness,
  capacity: number,
  options: {
    requiresApproval?: boolean;
    deposit?: boolean;
    primaryResourceType?: "PERSON" | "STUDIO";
  } = {},
): Promise<Fixture> {
  if (!Number.isInteger(capacity) || capacity < 1) {
    throw new Error("Invalid test capacity");
  }
  const brand = crypto.randomUUID(),
    branch = crypto.randomUUID(),
    category = crypto.randomUUID(),
    service = crypto.randomUUID(),
    branchService = crypto.randomUUID(),
    policy = crypto.randomUUID();
  const resources = [crypto.randomUUID(), crypto.randomUUID()],
    owner = crypto.randomUUID(),
    manager = crypto.randomUUID();
  const membershipOwner = crypto.randomUUID(),
    membershipManager = crypto.randomUUID();
  const primaryResourceType = options.primaryResourceType ?? "PERSON";
  const clients = Array.from({ length: 64 }, () => crypto.randomUUID());
  await h.admin.begin(async (tx) => {
    for (const id of [owner, manager, ...clients]) {
      await tx`insert into auth.users(id) values (${id}::uuid)`;
    }
    await tx`insert into public.brands(id,brand_type,name,slug,brand_status) values (${brand}::uuid,'BEAUTY_CENTER','Concurrency fixture',${`race-${
      brand.replaceAll("-", "")
    }`},'PUBLISHED')`;
    await tx`insert into public.branches(id,brand_id,name,timezone) values (${branch}::uuid,${brand}::uuid,'Race branch','UTC')`;
    await tx`insert into public.branch_working_hours(branch_id,weekday,opens_at,closes_at) select ${branch}::uuid,i,'09:00','17:00' from generate_series(0,6) i`;
    await tx`insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values (${membershipOwner}::uuid,${brand}::uuid,${owner}::uuid,'OWNER','ACTIVE'),(${membershipManager}::uuid,${brand}::uuid,${manager}::uuid,'MANAGER','ACTIVE')`;
    await tx`insert into public.branch_permissions(membership_id,branch_id,permission) values (${membershipManager}::uuid,${branch}::uuid,'BOOKINGS_MANAGE'),(${membershipManager}::uuid,${branch}::uuid,'DEPOSITS_VERIFY')`;
    await tx`insert into public.service_categories(id,slug,name_ar,icon_key) values (${category}::uuid,${`race-${
      category.replaceAll("-", "")
    }`},'Race','race')`;
    await tx`insert into public.services(id,brand_id,category_id,name) values (${service}::uuid,${brand}::uuid,${category}::uuid,'Race service')`;
    await tx`insert into public.policies(id,brand_id,cancellation_rules,reschedule_rules,refund_rules) values (${policy}::uuid,${brand}::uuid,'{"client_allowed":true}'::jsonb,'{"cutoff_minutes":0}'::jsonb,'{}'::jsonb)`;
    await tx`insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes,requires_approval,deposit_mode,deposit_value,hold_policy,policy_id)
      values (${branchService}::uuid,${brand}::uuid,${branch}::uuid,${service}::uuid,100,60,array['IN_BRANCH']::public.location_mode[],${
      options.requiresApproval ?? false
    },${options.deposit ? "FIXED" : "NONE"}::public.deposit_mode,${
      options.deposit ? 25 : 0
    },${
      options.deposit ? "HOLD_ON_DEPOSIT" : "NONE"
    }::public.hold_policy,${policy}::uuid)`;
    await tx`insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units) values
      (${
      resources[0]
    }::uuid,${brand}::uuid,${branch}::uuid,${primaryResourceType}::public.resource_type,'Primary race resource',${capacity}),(${
      resources[1]
    }::uuid,${brand}::uuid,${branch}::uuid,'ROOM','Race room',${capacity})`;
    await tx`insert into public.resource_capacity_rules(brand_id,branch_id,branch_service_id,resource_type,resource_id,units_per_quantity) values
      (${brand}::uuid,${branch}::uuid,${branchService}::uuid,${primaryResourceType}::public.resource_type,${
      resources[0]
    }::uuid,1),(${brand}::uuid,${branch}::uuid,${branchService}::uuid,'ROOM',${
      resources[1]
    }::uuid,1)`;
  });
  return {
    brand,
    branch,
    service,
    branchService,
    policy,
    resource: resources[0],
    resources,
    owner,
    manager,
    clients,
  };
}
export function request(
  scope: string,
  aggregateId: string | null,
  version: number | null,
  payload: Record<string, unknown>,
): RequestBody {
  return {
    command: scope,
    request_id: crypto.randomUUID(),
    idempotency_key: crypto.randomUUID(),
    aggregate_id: aggregateId,
    expected_version: version,
    payload,
  };
}
export async function invoke(
  tx: TransactionSql,
  scope: string,
  body: RequestBody,
): Promise<Record<string, unknown>> {
  const json = JSON.stringify(body);
  let rows: { result: Record<string, unknown> }[];
  switch (scope) {
    case "booking.request":
      rows =
        await tx`select command.booking_request(${json}::text::jsonb,null) as result`;
      break;
    case "booking.confirm":
      rows =
        await tx`select command.booking_confirm(${json}::text::jsonb) as result`;
      break;
    case "booking.depositEvent":
      rows =
        await tx`select command.booking_deposit_event(${json}::text::jsonb) as result`;
      break;
    case "booking.reschedule":
      rows =
        await tx`select command.booking_reschedule(${json}::text::jsonb) as result`;
      break;
    case "booking.cancel":
      rows =
        await tx`select command.booking_cancel(${json}::text::jsonb) as result`;
      break;
    case "founder.claimInvite":
      rows = await tx`select command.founder_claim_invite(${json}::text::jsonb) as result`;
      break;
    case "collaboration.confirmAgreement":
      rows =
        await tx`select command.collaboration_confirm_agreement(${json}::text::jsonb) as result`;
      break;
    default:
      throw new Error(`Unsupported concurrency scope: ${scope}`);
  }
  return rows[0].result;
}
export async function run(
  h: Harness,
  index: number,
  actor: string,
  scope: string,
  body: RequestBody,
): Promise<Record<string, unknown>> {
  return await runCommandTransaction(
    h.edge[index],
    {
      principal: { kind: "authenticated", actorId: actor, aal: "aal1" },
      scope,
    },
    (tx) => invoke(tx, scope, body),
    15000,
  );
}
export async function race(
  h: Harness,
  entrants: Entrant[],
  hooks: RaceHooks = {},
): Promise<PromiseSettledResult<Record<string, unknown>>[]> {
  if (entrants.length < 2 || entrants.length > h.edge.length) {
    throw new Error("Invalid race entrant count");
  }
  const gate = Promise.withResolvers<void>();
  const started = entrants.map(() => Promise.withResolvers<number>());
  const tasks = entrants.map((e, i) =>
    runCommandTransaction(h.edge[i], {
      principal: { kind: "authenticated", actorId: e.actor, aal: "aal1" },
      scope: e.scope,
    }, async (tx) => {
      const [row] = await tx<{ pid: number }[]>`select pg_backend_pid() as pid`;
      started[i].resolve(row.pid);
      await gate.promise;
      const delay = e.delayMs ??
        crypto.getRandomValues(new Uint8Array(1))[0] % 5;
      if (delay > 0) await new Promise((resolve) => setTimeout(resolve, delay));
      return await invoke(tx, e.scope, e.request);
    }, 15000).catch((error: unknown) => {
      started[i].reject(error);
      gate.reject(error);
      throw error;
    })
  );
  const settled = Promise.allSettled(tasks);
  try {
    const pids = await Promise.all(started.map((s) => s.promise));
    if (hooks.onReady) await hooks.onReady(pids);
    gate.resolve();
    if (hooks.onRelease) await hooks.onRelease(pids);
    return await settled;
  } catch (error) {
    gate.reject(error);
    await settled;
    throw error;
  }
}
export function items(f: Fixture) {
  return [{
    branch_service_id: f.branchService,
    quantity: 1,
    execution_mode: "SEQUENTIAL",
    schedule_group: 0,
  }];
}
export async function quote(
  h: Harness,
  f: Fixture,
  values = items(f),
): Promise<string> {
  const [row] = await h.admin<
    { hash: string }[]
  >`select command._quote(${f.branch}::uuid,${
    JSON.stringify(values)
  }::text::jsonb,'IN_BRANCH',null)->>'quote_hash' as hash`;
  return row.hash;
}
export function slot(iteration: number, minute = 0): string {
  return new Date(Date.UTC(2100, 0, 1 + iteration, 10, minute)).toISOString();
}
export function bookingRequest(
  f: Fixture,
  hash: string,
  start: string,
): RequestBody {
  return request("booking.request", null, null, {
    branch_id: f.branch,
    items: items(f),
    location_mode: "IN_BRANCH",
    start_at_utc: start,
    plan_kind: "REQUESTED",
    quote_hash: hash,
  });
}
export async function capacityRace(capacity: number, offsets: number[]) {
  const h = await createHarness();
  try {
    const f = await createFixture(h, capacity);
    const hash = await quote(h, f);
    for (let trial = 0; trial < iterations; trial++) {
      const entrants = offsets.map((offset, i) => ({
        actor: f.clients[(trial * offsets.length + i) % f.clients.length],
        scope: "booking.request",
        request: bookingRequest(f, hash, slot(trial, offset)),
      }));
      const winners: string[] = [];
      for (const result of await race(h, entrants)) {
        if (result.status === "fulfilled") {
          equal(result.value.state, "CONFIRMED");
          winners.push(String(result.value.entity_id));
        } else {
          ok(result.reason instanceof CommandError);
          equal(result.reason.code, "SLOT_UNAVAILABLE");
        }
      }
      equal(winners.length, capacity);
      const [state] = await h.admin`
        with active as (
          select * from public.resource_reservations
          where branch_id = ${f.branch}::uuid and reservation_status = 'ACTIVE'
            and start_at >= ${slot(trial)}::timestamptz and start_at < ${
        slot(trial + 1)
      }::timestamptz
        ), boundaries as (
          select resource_id, start_at as at, units as delta from active
          union all select resource_id, end_at, -units from active
        ), usage as (
          select sum(sum(delta)) over (partition by resource_id order by at) as units
          from boundaries group by resource_id, at
        )
        select (select count(*)::int from active) as reserved,
          (select max(units)::int from usage) as peak,
          (select count(*)::int from public.service_bookings b where b.branch_id=${f.branch}::uuid
            and b.scheduled_start_at >= ${slot(trial)}::timestamptz
            and b.scheduled_start_at < ${
        slot(trial + 1)
      }::timestamptz) as bookings,
          (select count(*)::int from active r where r.reservation_kind='CONFIRMED_BOOKING'
            and r.source_id=any(${winners}::uuid[]) and exists (
              select 1 from public.booking_item_allocations a join public.booking_items i on i.id=a.booking_item_id
              where a.resource_reservation_id=r.id and i.booking_id=r.source_id and a.resource_id=r.resource_id
            )) as linked,
          (select count(*)::int from (select source_id from active group by source_id
            having count(*)=${f.resources.length}) complete) as full_sources
      `;
      deepEqual({ ...state }, {
        reserved: capacity * f.resources.length,
        peak: capacity,
        bookings: capacity,
        linked: capacity * f.resources.length,
        full_sources: capacity,
      });
    }
    console.log(`Capacity ${capacity}: ${iterations} trials passed`);
  } finally {
    await h.close();
  }
}
