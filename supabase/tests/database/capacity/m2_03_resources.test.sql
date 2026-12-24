begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
select has_table('public','resources','resources exist');
select has_table('public','resource_capacity_rules','capacity rules exist');
select has_table('public','resource_reservations','reservations exist');
select hasnt_table('public','booking_holds','holds have one source of truth');
select has_view('public','v_brand_calendar_reservations','calendar projection exists');
select ok((select reloptions @> array['security_invoker=true'] from pg_class where oid='public.v_brand_calendar_reservations'::regclass),'calendar view uses invoker security');
select ok(to_regprocedure('public._reservation_prepare()') is null and to_regprocedure('public._resource_capacity_change()') is null and to_regprocedure('public._resource_capacity_sync()') is null,'trigger functions are not exposed in public');
insert into public.brands(id,name,slug,brand_type) values ('20300000-0000-4000-8000-000000000001','Capacity','capacity-test','MAKEUP_ARTIST');
insert into public.branches(id,brand_id,name) values ('20300000-0000-4000-8000-000000000002','20300000-0000-4000-8000-000000000001','Main');
insert into public.resources(id,brand_id,branch_id,resource_type,name) values ('20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002','CHAIR','Chair');
insert into public.resource_reservations(id,resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values
('20300000-0000-4000-8000-000000000004','20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()+interval '1 day',now()+interval '1 day 1 hour','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid());
select throws_ok($$insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()+interval '1 day 30 minutes',now()+interval '1 day 2 hours','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid())$$,'23P01',null,'exclusive overlapping active reservation rejected');
select lives_ok($$insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()+interval '1 day 1 hour',now()+interval '1 day 2 hours','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid())$$,'adjacent half-open intervals accepted');
select throws_ok($$insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',2,now()+interval '9 days',now()+interval '9 days 1 hour','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid())$$,'23514',null,'oversized reservation rejected');
select lives_ok($$update public.resources set capacity_units=2 where id='20300000-0000-4000-8000-000000000003'$$,'increase capacity');
select is((select bool_or(is_exclusive) from public.resource_reservations),false,'increase clears exclusion flags');
insert into public.resource_reservations(id,resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000005','20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()+interval '1 day 30 minutes',now()+interval '1 day 45 minutes','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid());
select throws_ok($$update public.resources set capacity_units=1 where id='20300000-0000-4000-8000-000000000003'$$,'23514',null,'aggregate demand blocks reduction');
update public.resource_reservations set reservation_status='RELEASED' where id='20300000-0000-4000-8000-000000000005';
select lives_ok($$update public.resources set capacity_units=1 where id='20300000-0000-4000-8000-000000000003'$$,'released row does not block reduction');
select is((select bool_and(is_exclusive) from public.resource_reservations where reservation_status='ACTIVE'),true,'reduction restores exclusion flags');
select throws_ok($$insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()+interval '3 days',now()+interval '3 days 1 hour','TEMP_HOLD','BOOKING_ALLOCATION',gen_random_uuid())$$,'23514',null,'temporary hold requires expiry');
select lives_ok($$update public.resources set capacity_units=3 where id='20300000-0000-4000-8000-000000000003'$$,'increase for oversized test');
insert into public.resource_reservations(id,resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000006','20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',2,now()+interval '4 days',now()+interval '4 days 1 hour','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid());
select throws_ok($$update public.resources set capacity_units=1 where id='20300000-0000-4000-8000-000000000003'$$,'23514',null,'single oversized row blocks reduction');
update public.resource_reservations set reservation_status='CONSUMED' where id='20300000-0000-4000-8000-000000000006';
insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values
('20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',2,now()-interval '3 days',now()-interval '2 days','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid()),
('20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',2,now()-interval '3 days',now()-interval '2 days','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid());
insert into public.resource_reservations(id,resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,hold_expires_at,source_type,source_id) values ('20300000-0000-4000-8000-000000000007','20300000-0000-4000-8000-000000000003','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',2,now()+interval '5 days',now()+interval '5 days 1 hour','TEMP_HOLD',now()-interval '1 second','BOOKING_ALLOCATION',gen_random_uuid());
select lives_ok($$update public.resources set capacity_units=1 where id='20300000-0000-4000-8000-000000000003'$$,'expired hold and past overlapping history do not block reduction');
select is((select reservation_status::text from public.resource_reservations where id='20300000-0000-4000-8000-000000000007'),'EXPIRED','stale hold expired under lock');
-- History keeps its original interval and exclusivity; a reduction protects remaining demand.
insert into public.resources(id,brand_id,branch_id,resource_type,name) values ('20300000-0000-4000-8000-000000000020','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002','CHAIR','Historical overlap');
insert into public.resource_reservations(id,resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000021','20300000-0000-4000-8000-000000000020','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()-interval '2 hours',now()-interval '1 hour','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid());
update public.resources set capacity_units=2 where id='20300000-0000-4000-8000-000000000020';
insert into public.resource_reservations(id,resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id) values ('20300000-0000-4000-8000-000000000022','20300000-0000-4000-8000-000000000020','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()-interval '90 minutes',now()+interval '1 hour','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid());
select lives_ok($$update public.resources set capacity_units=1 where id='20300000-0000-4000-8000-000000000020'$$,'past-only overlap does not block a valid capacity reduction');
select ok((select is_exclusive from public.resource_reservations where id='20300000-0000-4000-8000-000000000021'),'historical exclusive flag remains unchanged');
select ok((select is_exclusive and lower(period) < now() and lower(exclusive_period) = now()
  from public.resource_reservations where id='20300000-0000-4000-8000-000000000022'), 'future exclusivity preserves the full booking interval');
select throws_ok($$insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,reservation_kind,source_type,source_id)
values ('20300000-0000-4000-8000-000000000020','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000002',1,now()+interval '5 minutes',now()+interval '15 minutes','CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid())$$,'23P01',null,'in-progress reservation still excludes new demand after reduction');
select ok(not has_table_privilege('authenticated','public.resource_reservations','select'),'reservation base table is private');
select ok(not has_table_privilege('authenticated','public.resources','insert'),'resource writes are command only');
insert into auth.users(id,raw_user_meta_data) values ('20300000-0000-4000-8000-000000000010','{}'),('20300000-0000-4000-8000-000000000011','{}');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values ('20300000-0000-4000-8000-000000000012','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000010','MANAGER','ACTIVE'),('20300000-0000-4000-8000-000000000013','20300000-0000-4000-8000-000000000001','20300000-0000-4000-8000-000000000011','MANAGER','ACTIVE');
insert into public.branch_permissions(membership_id,branch_id,permission) values ('20300000-0000-4000-8000-000000000012','20300000-0000-4000-8000-000000000002','BOOKINGS_VIEW');
create function pg_temp.calendar_count() returns integer language plpgsql as $$
declare n integer;
begin
  set local role authenticated;
  select count(*) into n from public.v_brand_calendar_reservations;
  reset role;
  return n;
end $$;
set local request.jwt.claim.sub = '20300000-0000-4000-8000-000000000010';
set local request.jwt.claims = '{"sub":"20300000-0000-4000-8000-000000000010","role":"authenticated","aal":"aal1"}';
select ok(pg_temp.calendar_count() > 0,'assigned member sees branch calendar');
set local request.jwt.claim.sub = '20300000-0000-4000-8000-000000000011';
set local request.jwt.claims = '{"sub":"20300000-0000-4000-8000-000000000011","role":"authenticated","aal":"aal1"}';
select is(pg_temp.calendar_count(),0,'unassigned member cannot see branch calendar');
select * from finish();
rollback;


