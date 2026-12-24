begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql
\ir ../../../seed/plans.sql
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000002';

insert into public.service_bookings(id,code,brand_id,branch_id,client_user_id,
  booking_status,booking_origin,customer_relationship,location_mode,scheduled_start_at,scheduled_end_at,
  currency,subtotal_snapshot,total_snapshot,policy_id,policy_version,requires_approval_snapshot,created_via,created_by_user_id,completed_at)
select gen_random_uuid(),'insights-' || n,brand_id,branch_id,client_user_id,
  'COMPLETED','MARKETPLACE_DISCOVERY',case when n=45 then 'NEW' else 'RETURNING' end,
  location_mode,now()-make_interval(days=>n),now()-make_interval(days=>n)+interval '1 hour',
  currency,subtotal_snapshot,total_snapshot,policy_id,policy_version,false,'CLIENT_APP',client_user_id,
  now()-make_interval(days=>n)+interval '1 hour'
from public.service_bookings cross join (values (5),(45)) days(n)
where code='lifecycle-window';

update public.resource_reservations set reservation_status='RELEASED' where reservation_status='ACTIVE';
create temporary table local_workday as
select (((now() at time zone 'Africa/Cairo')::date-1)+time '09:00') at time zone 'Africa/Cairo' as opens;
select command._reserve_resources(jsonb_build_array(jsonb_build_object(
  'resource_id','33000000-0000-4000-8000-000000000007','units',1,'start_at',opens+interval '1 hour',
  'end_at',opens+interval '2 hours')),'CONFIRMED_BOOKING',null,'BOOKING_ALLOCATION',
  '3a000000-0000-4000-8000-000000000013') from local_workday;
create temporary table unblocked_capacity as
select available_capacity_minutes as minutes from public.v_brand_insights_basic;
insert into public.time_blocks(brand_id,branch_id,start_at,end_at,reason_code)
select '33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002',
  opens+make_interval(mins=>blocks.start_offset),opens+make_interval(mins=>blocks.end_offset),'BREAK'
from local_workday cross join (values (0,30),(15,45)) blocks(start_offset,end_offset);

select is((select reserved_capacity_minutes from public.v_brand_insights_basic),60::numeric,
  'one confirmed hour contributes 60 occupied capacity minutes');
select is((select minutes from unblocked_capacity)-(select available_capacity_minutes from public.v_brand_insights_basic),
  45::numeric,'overlapping time blocks are subtracted once');
select ok((select occupancy_pct>0 and occupancy_pct<100 from public.v_brand_insights_basic),'occupancy is derived from available capacity');
set local role authenticated;
select is((select completed from public.v_brand_insights_basic),3::bigint,'owner sees completed bookings in the prior 30 days');
select is((select (bookings_by_origin->>'MANUAL_EXTERNAL')::int from public.v_brand_insights_basic),1,
  'external bookings retain a distinct origin');
select is((select returning_pct from public.v_brand_insights_basic),100::numeric,'unknown relationships do not dilute the returning rate');
select is((select count(*) from public.v_brand_insights_extended),0::bigint,'Free usage has no extended entitlement');
select is((select count(*) from authz._brand_insights(365)),0::bigint,'direct calls cannot expand the analysis period');
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000003';
select is((select count(*) from public.v_brand_insights_basic),0::bigint,'manual-booking permission alone does not give insights access');
reset role;

insert into public.benefit_bundles(id,code,version,status,limits,approved_at)
values ('50700000-0000-4000-8000-000000000021','INSIGHTS_FIXTURE',1,'APPROVED',
 '{"portfolio_published_max":20,"branches_max":4,"managers_max":3,"castings_published_per_month":5,"insights_level":"EXTENDED_90D"}',now());
insert into public.promotion_grants(target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,reason,source,issued_by,idempotency_key)
values ('BRAND','33000000-0000-4000-8000-000000000001','50700000-0000-4000-8000-000000000021',1,
  now()-interval '1 day',now()+interval '1 day','Fixture','MANUAL_ADMIN','35000000-0000-4000-8000-000000000002',gen_random_uuid());
set local role authenticated;
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000002';
select is((select completed from public.v_brand_insights_extended),4::bigint,'active extended grant covers the 90-day window');
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_brand_insights_extended),0::bigint,'grant does not cross a tenant boundary');
reset role;
select ok(not has_table_privilege('anon','public.v_brand_insights_basic','SELECT'),'anonymous users cannot read metrics');
select * from finish();
rollback;
