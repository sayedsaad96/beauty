begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- AT-14, AT-16
select ok(has_function_privilege('edge_command', 'command.booking_cancel(jsonb)', 'EXECUTE'),
  'restricted command role can cancel');
select ok(has_function_privilege('edge_command', 'command.booking_reschedule(jsonb)', 'EXECUTE'),
  'restricted command role can reschedule');
select ok(not has_function_privilege('authenticated', 'command.booking_cancel(jsonb)', 'EXECUTE'),
  'authenticated role cannot invoke cancellation directly');
select ok(not has_function_privilege('anon', 'command.booking_reschedule(jsonb)', 'EXECUTE'),
  'anonymous role cannot invoke rescheduling directly');
select ok(not has_function_privilege('service_role', 'command.booking_reschedule(jsonb)', 'EXECUTE'),
  'generic service role cannot bypass reschedule authorization');

set local beauty.seed_environment = 'local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_06_confirmation_http.sql
\ir ../../fixtures/m3_08_booking_changes_http.sql

create function pg_temp.booking_command(p_actor uuid, p_scope text, p_payload jsonb,
  p_booking uuid default null, p_version integer default null) returns jsonb
language plpgsql as $$
declare req jsonb;
begin
  perform set_config('beauty.command_context', jsonb_build_object(
    'scope', p_scope, 'principal_kind', 'authenticated', 'actor_id', p_actor,
    'transaction_id', pg_current_xact_id()::text, 'aal', 'aal1')::text, true);
  req := jsonb_build_object('command', p_scope, 'request_id', gen_random_uuid(), 'idempotency_key', gen_random_uuid(),
    'aggregate_id', p_booking, 'expected_version', p_version, 'payload', p_payload);
  case p_scope
    when 'booking.request' then return command.booking_request(req, null);
    when 'booking.cancel' then return command.booking_cancel(req);
    when 'booking.reschedule' then return command.booking_reschedule(req);
    else raise exception 'Unexpected command in test fixture';
  end case;
end $$;

create temp table test_bookings (name text primary key, id uuid, original_reservation uuid);
create function pg_temp.create_booking(p_name text, p_service uuid, p_start text) returns void
language plpgsql as $$
declare
  branch uuid := '33000000-0000-4000-8000-000000000002';
  client_id uuid := '35000000-0000-4000-8000-000000000001';
  items jsonb := jsonb_build_array(jsonb_build_object('branch_service_id', p_service,
    'quantity', 1, 'execution_mode', 'SEQUENTIAL', 'schedule_group', 0));
  quote_hash text := command._quote(branch, items, 'IN_BRANCH', null)->>'quote_hash';
  booking_id uuid;
begin
  booking_id := (pg_temp.booking_command(client_id, 'booking.request', jsonb_build_object(
    'branch_id', branch, 'items', items, 'location_mode', 'IN_BRANCH',
    'start_at_utc', p_start, 'quote_hash', quote_hash, 'plan_kind', 'REQUESTED'))->>'entity_id')::uuid;
  insert into test_bookings values (p_name, booking_id, (
    select r.id from public.resource_reservations r where r.source_id = booking_id and r.reservation_status = 'ACTIVE'
  ));
end $$;
create function pg_temp.change(p_actor text, p_scope text, p_name text, p_version integer, p_payload jsonb)
returns jsonb language sql as $$
  select pg_temp.booking_command(case p_actor
    when 'owner' then '35000000-0000-4000-8000-000000000002'::uuid
    when 'manager' then '35000000-0000-4000-8000-000000000003'::uuid
    else '35000000-0000-4000-8000-000000000001'::uuid end,
    p_scope, p_payload, (select id from test_bookings where name = p_name), p_version)
$$;

select pg_temp.create_booking('original', '33000000-0000-4000-8000-000000000006', '2100-09-11T06:00:00Z');
select pg_temp.create_booking('neighbor', '33000000-0000-4000-8000-000000000006', '2100-09-11T09:00:00Z');
select pg_temp.create_booking('deposit_hold', '39000000-0000-4000-8000-000000000007', '2100-09-12T06:00:00Z');
update public.branch_services set duration_min = 120, price_amount = 222
  where id = '33000000-0000-4000-8000-000000000006';

select throws_ok($$select pg_temp.change('manager', 'booking.reschedule', 'original', 1, '{"start_at_utc":"2100-09-11T06:30:00Z"}')$$,
  'P0001', 'BOOKINGS_MANAGE_REQUIRED', 'manual booking grant does not authorize rescheduling');
select is(pg_temp.change('owner', 'booking.reschedule', 'original', 1,
  '{"start_at_utc":"2100-09-11T06:30:00Z"}')->>'state', 'CONFIRMED', 'partial overlap with the original assignment succeeds');
select is((select r.reservation_status::text from public.resource_reservations r
  where r.id = (select original_reservation from test_bookings where name = 'original')), 'RELEASED',
  'the original reservation is released after the successful move');
select is((select i.end_at - i.start_at from public.booking_items i
  where i.booking_id = (select id from test_bookings where name = 'original')), interval '60 minutes',
  'move uses the original booked duration after catalog edits');
select is((select i.unit_price_snapshot from public.booking_items i
  where i.booking_id = (select id from test_bookings where name = 'original')), 100::numeric,
  'move keeps the original price');
create temp table failed_move as select pg_temp.change('owner', 'booking.reschedule', 'original', 2,
  '{"start_at_utc":"2100-09-11T09:00:00Z"}') as result;
select is((select result#>>'{error,code}' from failed_move), 'SLOT_UNAVAILABLE', 'neighboring booking prevents the move');
select ok((select jsonb_array_length((result->>'next_action')::jsonb->'slots') > 0 from failed_move),
  'response offers alternative snapshot-compatible slots');
select is((select b.version from public.service_bookings b
  where b.id = (select id from test_bookings where name = 'original')), 2, 'failed move leaves the version unchanged');
select is((select count(*)::int from public.resource_reservations r
  where r.source_id = (select id from test_bookings where name = 'original') and r.reservation_status = 'ACTIVE'
    and r.start_at = '2100-09-11 06:30Z'), 1, 'failed move keeps the last successful reservation active');
select throws_ok($$select pg_temp.change('owner', 'booking.cancel', 'original', 1, '{"reason_code":"BUSINESS_UNAVAILABLE"}')$$,
  'P0001', 'VERSION_CONFLICT', 'stale cancellation leaves the current booking unchanged');
select is(pg_temp.change('owner', 'booking.cancel', 'original', 2,
  '{"reason_code":"BUSINESS_UNAVAILABLE"}')->>'state', 'CANCELLED_BY_BUSINESS', 'brand cancellation records its actor');
select is((select count(*)::int from public.resource_reservations r
  where r.source_id = (select id from test_bookings where name = 'original') and r.reservation_status = 'ACTIVE'),
  0, 'business cancellation frees its capacity');
select is((select r.reservation_status::text from public.resource_reservations r
  where r.id = (select original_reservation from test_bookings where name = 'neighbor')), 'ACTIVE',
  'cancellation preserves unrelated reservations');
select is(pg_temp.change('client', 'booking.cancel', 'deposit_hold', 1, '{}')->>'state',
  'CANCELLED_BY_CLIENT', 'owning client can cancel a deposit hold when the snapshotted policy permits');
select is((select r.reservation_status::text from public.resource_reservations r
  where r.id = (select original_reservation from test_bookings where name = 'deposit_hold')), 'RELEASED',
  'client cancellation releases the temporary hold');
select is((select count(*)::int from public.booking_events where event_type = 'BOOKING_RESCHEDULED'
  and booking_id = (select id from test_bookings where name = 'original')), 1,
  'only a successful reschedule writes a domain event');

select * from finish();
rollback;
