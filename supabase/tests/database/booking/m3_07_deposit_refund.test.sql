begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select ok(has_function_privilege('edge_command', 'command.booking_deposit_event(jsonb)', 'EXECUTE'),
  'only the command login can call the deposit entry point');
select ok(has_function_privilege('edge_command', 'command.booking_refund_event(jsonb)', 'EXECUTE'),
  'the command login can call the refund entry point');
select ok(not has_function_privilege('authenticated', 'command.booking_deposit_event(jsonb)', 'EXECUTE'),
  'a client cannot bypass the Edge handler');
select ok(not has_function_privilege('anon', 'command.booking_refund_event(jsonb)', 'EXECUTE'),
  'anonymous refund calls are unavailable');
select ok(not has_function_privilege('service_role', 'command.booking_refund_event(jsonb)', 'EXECUTE'),
  'the generic service role has no refund command bypass');
select ok(not has_function_privilege('edge_command', 'command.expire_due_booking_holds()', 'EXECUTE'),
  'the command login cannot forge a system expiry');
select ok(not has_function_privilege('edge_command', 'command._booking_payment_event(jsonb,text)', 'EXECUTE'),
  'the generic mutation function is private');
select ok(not has_function_privilege('edge_command', 'command._confirm_deposit_hold(public.service_bookings)', 'EXECUTE'),
  'capacity conversion requires the authorized command');
select ok(not has_table_privilege('edge_command', 'private.booking_deposit_expiries', 'INSERT'),
  'expiry provenance is protected from the command role');
select ok(not has_column_privilege('authenticated', 'public.booking_deposits', 'payment_reference', 'UPDATE'),
  'clients cannot write references directly');
select ok(not has_column_privilege('authenticated', 'public.service_bookings', 'deposit_hold_expires_at', 'UPDATE'),
  'clients cannot extend their hold directly');

-- AT-13. Seed a resource-free offer and exercise transitions through the SQL entry points.
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
insert into auth.users(id) values ('37000000-0000-4000-8000-000000000005');
insert into public.admin_staff_memberships(user_id, staff_role)
  values ('37000000-0000-4000-8000-000000000005', 'TRUST_SAFETY');
delete from public.resource_capacity_rules where branch_service_id = '35000000-0000-4000-8000-000000000022';

create temp table payment_actors (name text primary key, id uuid);
insert into payment_actors values
  ('client', '35000000-0000-4000-8000-000000000001'),
  ('brand', '35000000-0000-4000-8000-000000000002'),
  ('manual_only', '35000000-0000-4000-8000-000000000003'),
  ('moderator', '37000000-0000-4000-8000-000000000005');
create temp table payment_bookings (n integer primary key, id uuid);
insert into payment_bookings values
  (1, '37000000-0000-4000-8000-000000000011'),
  (2, '37000000-0000-4000-8000-000000000012'),
  (3, '37000000-0000-4000-8000-000000000013');

insert into public.service_bookings (id, code, brand_id, branch_id, client_user_id,
  booking_status, booking_origin, customer_relationship, location_mode, scheduled_start_at, scheduled_end_at,
  currency, subtotal_snapshot, total_snapshot, policy_id, policy_version, requires_approval_snapshot,
  created_via, created_by_user_id)
select id, 'deposit-test-' || n, '33000000-0000-4000-8000-000000000001',
  '33000000-0000-4000-8000-000000000002', '35000000-0000-4000-8000-000000000001',
  'AWAITING_DEPOSIT', 'UNKNOWN', 'UNKNOWN', 'IN_BRANCH', '2100-08-01 06:00Z', '2100-08-01 07:00Z',
  'EGP', 150, 150, '33000000-0000-4000-8000-000000000005', 1, false,
  'CLIENT_APP', '35000000-0000-4000-8000-000000000001'
from payment_bookings;
insert into public.booking_items (brand_id, branch_id, booking_id, branch_service_id, quantity, start_at,
  end_at, execution_mode, service_snapshot, unit_price_snapshot, duration_snapshot, deposit_snapshot)
select brand_id, branch_id, id, '35000000-0000-4000-8000-000000000022', 1,
  scheduled_start_at, scheduled_end_at, 'SEQUENTIAL', '{}', 150, 60, 50
from public.service_bookings where id in (select id from payment_bookings);
insert into public.booking_deposits (booking_id, amount_snapshot, deposit_status)
  select id, 50, 'REQUIRED' from payment_bookings;

create function pg_temp.payment(p_actor text, p_booking integer, p_version integer, p_event text,
  p_extra jsonb default '{}', p_aal text default 'aal1')
returns jsonb language plpgsql as $$
declare
  scope text := case when p_event in ('REFUND_PENDING','REFUNDED') then 'booking.refundEvent'
    else 'booking.depositEvent' end;
  req jsonb;
begin
  perform set_config('beauty.command_context', jsonb_build_object(
    'principal_kind', 'authenticated', 'scope', scope, 'transaction_id', pg_current_xact_id()::text,
    'actor_id', (select id from payment_actors where name = p_actor), 'aal', p_aal)::text, true);
  req := jsonb_build_object('command', scope, 'request_id', gen_random_uuid(), 'idempotency_key', gen_random_uuid(),
    'aggregate_id', (select id from payment_bookings where n = p_booking), 'expected_version', p_version,
    'payload', jsonb_build_object('event', p_event) || p_extra);
  if scope = 'booking.refundEvent' then return command.booking_refund_event(req); end if;
  return command.booking_deposit_event(req);
end $$;

select throws_ok($$select pg_temp.payment('brand', 1, 1, 'INSTRUCTIONS_SHOWN')$$,
  'P0001', 'BOOKING_CLIENT_REQUIRED', 'only the owning client can record that they saw the instructions');
select is(pg_temp.payment('client', 1, 1, 'INSTRUCTIONS_SHOWN')->>'state', 'INSTRUCTIONS_SHOWN',
  'owning client sees the instructions');
select is(pg_temp.payment('client', 1, 2, 'MARKED_SENT', '{"reference":"LOCAL-REF"}')->>'state', 'MARKED_SENT',
  'owning client may claim they sent the payment');
select throws_ok($$select pg_temp.payment('client', 1, 3, 'VERIFIED_MANUALLY')$$,
  'P0001', 'DEPOSITS_VERIFY_REQUIRED', 'payment sender cannot verify their claim');
select throws_ok($$select pg_temp.payment('manual_only', 1, 3, 'VERIFIED_MANUALLY')$$,
  'P0001', 'DEPOSITS_VERIFY_REQUIRED', 'manual creation permission cannot verify payment');
select throws_ok($$select pg_temp.payment('brand', 1, 2, 'VERIFIED_MANUALLY')$$,
  'P0001', 'VERSION_CONFLICT', 'a stale version caused by a non-expiry change is refused');
select is(pg_temp.payment('brand', 1, 3, 'VERIFIED_MANUALLY')->>'state', 'VERIFIED_MANUALLY',
  'authorized brand actor records receipt');
select is((select booking_status from public.service_bookings where id = (select id from payment_bookings where n = 1)),
  'CONFIRMED', 'a timely payment confirms the booking');
select throws_ok($$select pg_temp.payment('brand', 1, 4, 'REFUND_PENDING')$$,
  'P0001', 'REFUND_NOT_DUE', 'verified payment alone cannot initiate a refund');

select is(pg_temp.payment('client', 2, 1, 'MARKED_SENT')->>'state', 'MARKED_SENT',
  'client may mark sent without the display event');
select is(pg_temp.payment('client', 2, 2, 'FAILED_OR_DISPUTED')->>'state', 'FAILED_OR_DISPUTED',
  'client may dispute a sent payment');
create temp table refund_fixture as select id, dispute_status from public.booking_disputes
  where booking_id = (select id from payment_bookings where n = 2);
select is((select dispute_status from refund_fixture), 'OPEN', 'the payment dispute starts open');
select throws_ok($$select pg_temp.payment('brand', 2, 3, 'REFUND_PENDING',
  jsonb_build_object('dispute_id', (select id from refund_fixture)))$$,
  'P0001', 'REFUND_NOT_DUE', 'open disputes do not authorize refunds');
update public.booking_disputes set dispute_status = 'RESOLVED', resolution_code = 'REFUND_DUE',
  resolved_at = clock_timestamp(), resolved_by = (select id from payment_actors where name = 'moderator')
where id = (select id from refund_fixture);
select throws_ok($$select pg_temp.payment('client', 2, 3, 'REFUND_PENDING',
  jsonb_build_object('dispute_id', (select id from refund_fixture)))$$,
  'P0001', 'DEPOSITS_VERIFY_REQUIRED', 'only the brand can initiate the refund');
select is(pg_temp.payment('brand', 2, 3, 'REFUND_PENDING',
  jsonb_build_object('dispute_id', (select id from refund_fixture)))->>'state', 'REFUND_PENDING',
  'an eligible dispute authorizes the refund');
select throws_ok($$select pg_temp.payment('moderator', 2, 4, 'REFUNDED',
  jsonb_build_object('dispute_id', (select id from refund_fixture)))$$,
  'P0001', 'MFA_REQUIRED', 'moderation refund closure requires AAL2');
select is(pg_temp.payment('moderator', 2, 4, 'REFUNDED',
  jsonb_build_object('dispute_id', (select id from refund_fixture)), 'aal2')->>'state', 'REFUNDED',
  'a moderator can close the linked refund');

update public.service_bookings set deposit_hold_expires_at = clock_timestamp()
where id = (select id from payment_bookings where n = 3);
select is(command.expire_due_booking_holds(), 1, 'authoritative sweep expires a resource-free hold');
select is(pg_temp.payment('brand', 3, 1, 'VERIFIED_MANUALLY')->>'next_action', 'REBOOK_OR_REFUND',
  'late verification accepts precisely the pre-sweep version');
select is((select deposit_status from public.booking_deposits where booking_id = (select id from payment_bookings where n = 3)),
  'VERIFIED_MANUALLY', 'late verification commits the receipt');
select is((select booking_status from public.service_bookings where id = (select id from payment_bookings where n = 3)),
  'EXPIRED', 'late verification preserves booking expiry');

select * from finish();
rollback;
