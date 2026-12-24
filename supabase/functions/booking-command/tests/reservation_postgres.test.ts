import { deepEqual, equal, ok } from "node:assert/strict";
import postgres, { type TransactionSql } from "npm:postgres@4.2.0";

const envName = "TEST_RESERVATION_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable: envName }).state ===
      "granted"
    ? Deno.env.get(envName)
    : undefined;

function connect() {
  const url = new URL(databaseUrl!);
  if (!["localhost", "127.0.0.1", "[::1]"].includes(url.hostname)) {
    throw new Error("Reservation races require a disposable loopback database");
  }
  return postgres(url.href, {
    ssl: false,
    max: 3,
    prepare: false,
    connect_timeout: 5,
  });
}

async function createResources(sql: ReturnType<typeof connect>) {
  const brand = crypto.randomUUID();
  const branch = crypto.randomUUID();
  const resources = [crypto.randomUUID(), crypto.randomUUID()];
  await sql.begin(async (tx) => {
    await tx`insert into public.brands(id,brand_type,name,slug)
      values (${brand}::uuid,'BEAUTY_CENTER','Race fixture',${`race-${
      brand.slice(0, 20)
    }`})`;
    await tx`insert into public.branches(id,brand_id,name) values (${branch}::uuid,${brand}::uuid,'Test branch')`;
    for (const id of resources) {
      await tx`insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units)
        values (${id}::uuid,${brand}::uuid,${branch}::uuid,'AGGREGATE','Test capacity',2)`;
    }
  });
  return resources;
}

function allocations(resources: string[]) {
  return JSON.stringify(resources.map((resource_id) => ({
    resource_id,
    units: 1,
    start_at: "2100-02-01T10:00:00Z",
    end_at: "2100-02-01T11:00:00Z",
  })));
}

async function reserve(tx: TransactionSql, resources: string[], id: string) {
  await tx`set local statement_timeout = '8s'`;
  await tx`select command._reserve_resources(${
    allocations(resources)
  }::text::jsonb,
    'CONFIRMED_BOOKING',null,'BOOKING_ALLOCATION',${id}::uuid)`;
}

async function waitForLock(sql: ReturnType<typeof connect>, pid: number) {
  for (let attempt = 0; attempt < 100; attempt++) {
    const [row] = await sql<{ waiting: boolean }[]>`
      select exists(select 1 from pg_stat_activity where pid=${pid} and wait_event_type='Lock') as waiting
    `;
    if (row.waiting) return;
    await new Promise((resolve) => setTimeout(resolve, 20));
  }
  throw new Error(
    "The second database session did not wait for a resource lock",
  );
}

Deno.test({
  name:
    "AT-10/AT-11: reverse-order requests serialize and cannot overbook pooled capacity",
  ignore: !databaseUrl,
  async fn() {
    const sql = connect();
    const release = Promise.withResolvers<void>();
    try {
      const resources = await createResources(sql);
      await sql.begin((tx) => reserve(tx, resources, crypto.randomUUID()));
      const first = crypto.randomUUID();
      const second = crypto.randomUUID();
      const entered = Promise.withResolvers<void>();
      const winner = sql.begin(async (tx) => {
        await reserve(tx, resources, first);
        entered.resolve();
        await release.promise;
      }).catch((error: unknown) => {
        entered.reject(error);
        return error;
      });
      await entered.promise;

      const waiter = Promise.withResolvers<number>();
      const loser = sql.begin(async (tx) => {
        const [row] = await tx<
          { pid: number }[]
        >`select pg_backend_pid() as pid`;
        waiter.resolve(row.pid);
        await reserve(tx, [...resources].reverse(), second);
      }).catch((error: unknown) => {
        waiter.reject(error);
        return error;
      });
      await waitForLock(sql, await waiter.promise);
      release.resolve();
      equal(await winner, undefined);
      const error = await loser;
      ok(error instanceof postgres.PostgresError);
      equal(error.code, "P0001");
      equal(error.detail, "SLOT_UNAVAILABLE");
      const [counts] = await sql<{ first: number; second: number }[]>`
        select count(*) filter (where source_id=${first}::uuid)::int as first,
          count(*) filter (where source_id=${second}::uuid)::int as second
        from public.resource_reservations
      `;
      deepEqual(counts, { first: 2, second: 0 });
    } finally {
      release.resolve();
      await sql.end({ timeout: 5 });
    }
  },
});

Deno.test({
  name: "AT-13: hold expiration is checked against the clock after a lock wait",
  ignore: !databaseUrl,
  async fn() {
    const sql = connect();
    const release = Promise.withResolvers<void>();
    try {
      const [resource] = await createResources(sql);
      const source = crypto.randomUUID();
      const locked = Promise.withResolvers<void>();
      const blocker = sql.begin(async (tx) => {
        await tx`select id from public.resources where id=${resource}::uuid for update`;
        await tx`select command._reserve_resources(${
          allocations([resource])
        }::text::jsonb,
          'TEMP_HOLD',clock_timestamp()+interval '3 seconds','BOOKING_ALLOCATION',${source}::uuid)`;
      });
      await blocker;
      const covering = sql.begin(async (tx) => {
        await tx`select id from public.resources where id=${resource}::uuid for update`;
        locked.resolve();
        await release.promise;
      }).catch((error: unknown) => {
        locked.reject(error);
        return error;
      });
      await locked.promise;
      const waiter = Promise.withResolvers<number>();
      const conversion = sql.begin(async (tx) => {
        await tx`set local statement_timeout = '8s'`;
        const [row] = await tx<
          { pid: number }[]
        >`select pg_backend_pid() as pid`;
        waiter.resolve(row.pid);
        const [result] = await tx<{ state: string }[]>`
          select command._consume_hold('BOOKING_ALLOCATION',${source}::uuid)->>'state' as state
        `;
        return result.state;
      }).catch((error: unknown) => {
        waiter.reject(error);
        return error;
      });
      await waitForLock(sql, await waiter.promise);
      const [stillActive] = await sql<{ open: boolean }[]>`
        select hold_expires_at > clock_timestamp() as open
        from public.resource_reservations where source_id=${source}::uuid
      `;
      ok(stillActive.open, "the conversion began before the hold expired");
      await sql`select pg_sleep(greatest(0, extract(epoch from (hold_expires_at-clock_timestamp())))::double precision + 0.05)
        from public.resource_reservations where source_id=${source}::uuid`;
      release.resolve();
      equal(await covering, undefined);
      equal(await conversion, "HOLD_EXPIRED");
      const rows = await sql<
        { status: string }[]
      >`select reservation_status::text as status
        from public.resource_reservations where source_id=${source}::uuid`;
      deepEqual([...rows], [{ status: "EXPIRED" }]);
    } finally {
      release.resolve();
      await sql.end({ timeout: 5 });
    }
  },
});
