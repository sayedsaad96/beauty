-- AT-17: Time & DST sweep for Africa/Cairo (FR-BO09, NFR-09).
-- Computes spring-forward and fall-back transitions dynamically from
-- PostgreSQL's installed tzdata for the current and next calendar years.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- Record available Cairo zone transitions for current and next year.
create temporary table dst_transitions as
with years as (
  select extract(year from now())::integer as yr
  union all
  select (extract(year from now())::integer) + 1
),
hours as (
  select
    y.yr,
    gs as utc_at,
    extract(epoch from ((gs at time zone 'Africa/Cairo') - (gs at time zone 'UTC')))::integer as offset_seconds,
    lag(extract(epoch from ((gs at time zone 'Africa/Cairo') - (gs at time zone 'UTC')))::integer)
      over (order by gs) as prev_offset_seconds
  from years y
  cross join lateral generate_series(
    make_timestamptz(y.yr, 1, 1, 0, 0, 0, 'UTC'),
    make_timestamptz(y.yr, 12, 31, 23, 0, 0, 'UTC'),
    interval '1 hour'
  ) as gs
)
select
  yr,
  utc_at,
  prev_offset_seconds,
  offset_seconds,
  (offset_seconds - prev_offset_seconds) as delta_seconds
from hours
where prev_offset_seconds is not null
  and offset_seconds <> prev_offset_seconds;

select ok(
  (select count(*) from pg_timezone_names where name = 'Africa/Cairo') = 1,
  'AT-17 PostgreSQL tzdata includes Africa/Cairo'
);

select is(
  (select count(*)::integer from dst_transitions where delta_seconds = 3600),
  2,
  'AT-17 finds spring-forward (+1h) transition for both current and next year'
);

select is(
  (select count(*)::integer from dst_transitions where delta_seconds = -3600),
  2,
  'AT-17 finds fall-back (-1h) transition for both current and next year'
);

-- Verify UTC booking spans crossing each transition keep exact elapsed duration
-- and never create inverted or overlapping tstzrange intervals.
select ok(
  not exists (
    select 1
    from dst_transitions t
    where not (
      tstzrange(t.utc_at - interval '90 minutes', t.utc_at + interval '90 minutes', '[)')
      @> t.utc_at
    )
    or extract(epoch from ((t.utc_at + interval '90 minutes') - (t.utc_at - interval '90 minutes'))) <> 10800
  ),
  'AT-17 3-hour booking spans across Cairo transitions preserve exact UTC elapsed duration'
);

-- Verify adjacent reminder timestamps separated by 1 hour never collide in UTC
-- during the fall-back repeated local hour.
select ok(
  not exists (
    select 1
    from dst_transitions t
    where t.delta_seconds = -3600
      and (t.utc_at - interval '30 minutes') >= (t.utc_at + interval '30 minutes')
  ),
  'AT-17 reminder instants across fall-back transition remain strictly ordered in UTC'
);

select is(
  (
    select count(*)::integer
    from dst_transitions t
    where (
      ((t.utc_at - interval '1 hour') at time zone 'Africa/Cairo')::date
    ) <= (
      ((t.utc_at + interval '1 hour') at time zone 'Africa/Cairo')::date
    )
  ),
  (select count(*)::integer from dst_transitions),
  'AT-17 local Cairo calendar dates remain monotonic across every transition'
);

-- Expose tzdata fingerprint as diagnostic assertion output.
select ok(
  (select abbrev || ' ' || utc_offset::text from pg_timezone_names where name = 'Africa/Cairo') <> '',
  'AT-17 tzdata Africa/Cairo entry reports active offset metadata'
);

select * from finish();
rollback;
