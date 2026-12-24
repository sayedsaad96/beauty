begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m9_06_booking_dispute_http.sql

create function pg_temp.ctx(actor uuid,aal text default 'aal2') returns text language sql as $$
 select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',actor,
   'scope','admin.resolveBookingDispute','aal',aal,'verified_mfa_time',
   case when aal='aal2' then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') end,
   'transaction_id',pg_current_xact_id()::text)::text,true); $$;
create function pg_temp.req(action text,version integer,payload jsonb) returns jsonb language sql as $$
 select jsonb_build_object('command','admin.resolveBookingDispute','request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),'aggregate_id','90600000-0000-4000-8000-000000000012','expected_version',version,'payload',payload||jsonb_build_object('dispute_id','90600000-0000-4000-8000-000000000010','action',action)); $$;
set local role authenticated;
set local request.jwt.claim.sub='90600000-0000-4000-8000-000000000002';
set local request.jwt.claims='{"sub":"90600000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal1"}';
select is((select count(*) from public.v_admin_disputes),0::bigint,'dispute queue requires AAL2');
set local request.jwt.claims='{"sub":"90600000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}';
select ok(exists(select 1 from public.v_admin_disputes where kind='BOOKING' and id='90600000-0000-4000-8000-000000000010'),'AAL2 staff can read booking disputes');
select ok((select public.admin_dispute_detail('BOOKING','90600000-0000-4000-8000-000000000010') ? 'payments'),'detail exposes the safe payments projection');
select ok(strpos(public.admin_dispute_detail('BOOKING','90600000-0000-4000-8000-000000000010')::text,
  'synthetic-private-reference')=0,'payment references stay private');
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000003';
set local request.jwt.claims='{"sub":"35000000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2"}';
select is((select count(*) from public.v_admin_disputes),0::bigint,'AAL2 without staff permission sees an empty queue');
select is(public.admin_dispute_detail('BOOKING','90600000-0000-4000-8000-000000000010'),null::jsonb,
  'AAL2 without staff permission cannot read dispute detail');
reset role;
select pg_temp.ctx('90600000-0000-4000-8000-000000000002','aal1');
select throws_ok($$select command.admin_resolve_booking_dispute(pg_temp.req('START_REVIEW',1,'{"reason_text":"Review"}'))$$,
  'P0001','MFA_REQUIRED','database rejects booking dispute decisions without MFA');
insert into public.admin_staff_memberships(user_id,staff_role)
values ('35000000-0000-4000-8000-000000000001','TRUST_SAFETY');
select pg_temp.ctx('35000000-0000-4000-8000-000000000001');
select throws_ok($$select command.admin_resolve_booking_dispute(pg_temp.req('START_REVIEW',1,'{"reason_text":"Review"}'))$$,
  'P0001','DISPUTE_PARTY_CANNOT_DECIDE','staff cannot moderate their own booking');
select pg_temp.ctx('90600000-0000-4000-8000-000000000002');
select throws_ok($$select command.admin_resolve_booking_dispute(pg_temp.req('RESOLVE',1,
  '{"reason_text":"Review complete","resolution_code":"MUTUAL"}'))$$,
  'P0001','BOOKING_DISPUTE_NOT_UNDER_REVIEW','resolution requires the first stage');
create temp table reviewed as select x.req,command.admin_resolve_booking_dispute(x.req) result from (select pg_temp.req('START_REVIEW',1,'{"reason_text":"Start review"}'::jsonb) req) x;
select is((select result->>'state' from reviewed),'UNDER_REVIEW','staff can start the required first stage');
select is((select command.admin_resolve_booking_dispute(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from reviewed),(select result from reviewed),'review replay is idempotent');
select throws_ok($$select command.admin_resolve_booking_dispute(pg_temp.req('RESOLVE',1,
  '{"reason_text":"Stale review","resolution_code":"MUTUAL"}'))$$,
  'P0001','VERSION_CONFLICT','a stale booking version cannot resolve the dispute');
create temp table deposits_before as select * from public.booking_deposits where booking_id='90600000-0000-4000-8000-000000000012';
select pg_temp.ctx('90600000-0000-4000-8000-000000000001');
select is(command.admin_resolve_booking_dispute(pg_temp.req('RESOLVE',(select version from public.service_bookings where id='90600000-0000-4000-8000-000000000012'),'{"reason_text":"Evidence reviewed","resolution_code":"REFUND_DUE"}'::jsonb))->>'state','RESOLVED','owner resolves an under-review dispute');
select is((select row_to_json(x)::jsonb from public.booking_deposits x where booking_id='90600000-0000-4000-8000-000000000012'),(select row_to_json(x)::jsonb from deposits_before x),'dispute resolution never mutates deposit receipts');
select ok(exists(select 1 from public.audit_events where action_code='admin.resolveBookingDispute'
  and reason_code='REFUND_DUE' and reason_text='Evidence reviewed'),'resolution code and reason are audit logged');
select ok(exists(select 1 from public.service_bookings
  where id='90600000-0000-4000-8000-000000000012' and booking_status='COMPLETED' and review_eligible_at is not null),
  'the existing completion window makes this completed booking reviewable again');
select ok(exists(select 1 from private.outbox_events where event_type='booking.dispute_resolved'
  and aggregate_id='90600000-0000-4000-8000-000000000012'),'resolution emits the existing notification event');
select ok(not has_function_privilege('authenticated','command.admin_resolve_booking_dispute(jsonb)','EXECUTE'),'clients cannot bypass the edge boundary');

select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','aal','aal1',
  'actor_id','35000000-0000-4000-8000-000000000002','scope','booking.refundEvent',
  'transaction_id',pg_current_xact_id()::text)::text,true);
select is(command.booking_refund_event(jsonb_build_object(
  'command','booking.refundEvent','request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
  'aggregate_id','90600000-0000-4000-8000-000000000012',
  'expected_version',(select version from public.service_bookings where id='90600000-0000-4000-8000-000000000012'),
  'payload',jsonb_build_object('event','REFUND_PENDING','dispute_id','90600000-0000-4000-8000-000000000010')))->>'state',
  'REFUND_PENDING','the authorized brand starts the separate M3-07 manual refund flow');
select * from finish();
rollback;
