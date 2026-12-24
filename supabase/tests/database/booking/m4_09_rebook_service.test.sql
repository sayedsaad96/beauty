begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql

create function pg_temp.rebook_context(actor uuid,scope text) returns text language sql
as $$ select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
  'actor_id',actor,'aal','aal1','scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true) $$;

create function pg_temp.rebook_request(scope text,payload jsonb,idem uuid default gen_random_uuid()) returns jsonb language sql
as $$ select jsonb_build_object('command',scope,'payload',payload,'request_id',gen_random_uuid(),
  'idempotency_key',idem,'aggregate_id',null,'expected_version',null) $$;

insert into public.booking_items(brand_id,branch_id,booking_id,branch_service_id,quantity,start_at,end_at,
  execution_mode,service_snapshot,unit_price_snapshot,duration_snapshot,deposit_snapshot)
select b.brand_id,b.branch_id,b.id,items.service,1,b.scheduled_start_at,b.scheduled_end_at,
  'SEQUENTIAL','{}'::jsonb,100,60,20
from public.service_bookings b
cross join (values ('33000000-0000-4000-8000-000000000006'::uuid),('35000000-0000-4000-8000-000000000022'::uuid)) items(service)
where b.id='3a000000-0000-4000-8000-000000000013';

update public.branch_services set price_amount=240 where id='33000000-0000-4000-8000-000000000006';
update public.branch_services set is_active=false where id='35000000-0000-4000-8000-000000000022';

create temp table draft_request as
select pg_temp.rebook_request('retention.rebookService',jsonb_build_object(
  'source_type','BOOKING','source_id','3a000000-0000-4000-8000-000000000013',
  'date',((now() at time zone 'Africa/Cairo')::date + 3)::text)) req;
select pg_temp.rebook_context('3a000000-0000-4000-8000-000000000002','retention.rebookService');
select throws_ok($$select command.retention_rebook_service(req) from draft_request$$,
  'P0001','REBOOK_SERVICE_SOURCE_UNAVAILABLE','another client cannot open saved prices for someone else’s booking');

select pg_temp.rebook_context('3a000000-0000-4000-8000-000000000001','retention.rebookService');
create temp table draft_response as
select command.retention_rebook_service(req) from draft_request;
create temp table draft_data as select (retention_rebook_service->>'next_action')::jsonb as d from draft_response;
select is((select (d->'quote'->>'total')::numeric from draft_data),240::numeric,'draft uses current pricing');
select is((select (d->'quote'->>'deposit_total')::numeric from draft_data),0::numeric,'draft uses current deposit rules');
select is((select jsonb_array_length(d->'removed_items') from draft_data),1,'retired services are explicitly flagged');
select ok((select jsonb_array_length(d->'slots')>0 from draft_data),'draft uses the current booking planner');
select ok((select not ((d->'slots'->0) ? 'allocations') from draft_data),'draft slots omit private allocation details');

insert into public.user_saves(user_id,target_type,target_id) values (
  '3a000000-0000-4000-8000-000000000001','BRAND','33000000-0000-4000-8000-000000000001');
select is(command.retention_rebook_service(pg_temp.rebook_request('retention.rebookService',
  '{"source_type":"SAVED_BRAND","source_id":"33000000-0000-4000-8000-000000000001"}'))->>'state',
  'DRAFT','an accessible saved brand can start a draft');
select ok(not has_function_privilege('edge_command','command._booking_request_without_rebook(jsonb,jsonb)','EXECUTE'),
  'Edge can only book through the current request entry point');

create temp table booking_rebook_req as
select pg_temp.rebook_request('booking.request',jsonb_build_object(
  'branch_id',d->>'branch_id','location_mode',d->>'location_mode','items',d->'items',
  'start_at_utc',d->'slots'->0->>'start_at_utc','plan_kind',d->'slots'->0->>'plan_kind',
  'quote_hash',d->'quote'->>'quote_hash','rebook_source',jsonb_build_object('type','BOOKING','id',d->>'source_id')
)) req from draft_data;

select pg_temp.rebook_context('3a000000-0000-4000-8000-000000000001','booking.request');
create temp table rebook_result as select command.booking_request(req,null) result from booking_rebook_req;
select is((select result->>'state' from rebook_result),'CONFIRMED','normal booking entry point confirms the freshly quoted slot');
select is((select command.booking_request(req,null) from booking_rebook_req),(select result from rebook_result),
  'a repeated booking attempt returns the same booking and creates no duplicate link');
select ok((select b.booking_origin='UNKNOWN' and b.total_snapshot=240 and d.deposit_status='NOT_REQUIRED'
  from public.service_bookings b join public.booking_deposits d on d.booking_id=b.id
  where b.id=(select (result->>'entity_id')::uuid from rebook_result)),
  'new origin and payment state are independent of the old booking');
select is((select count(*) from public.rebook_source_links
  where source_id='3a000000-0000-4000-8000-000000000013'
    and new_booking_id=(select (result->>'entity_id')::uuid from rebook_result)),
  1::bigint,'rebook persisted exactly one lineage link');
select is((select count(*) from private.outbox_events where event_type='rebook_service_confirmed'
  and aggregate_id=(select (result->>'entity_id')::uuid from rebook_result)),1::bigint,'the new booking emitted one confirmation fact');
select * from finish();
rollback;
