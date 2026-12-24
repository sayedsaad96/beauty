begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
insert into auth.users(id,raw_user_meta_data) values
 ('31000000-0000-4000-8000-000000000001','{}'),('31000000-0000-4000-8000-000000000002','{}'),('31000000-0000-4000-8000-000000000003','{}'),('31000000-0000-4000-8000-000000000004','{}'),('31000000-0000-4000-8000-000000000005','{}');
insert into public.brands(id,brand_type,name,slug) values ('31000000-0000-4000-8000-000000000010','BEAUTY_CENTER','Test','booking-test');
insert into public.branches(id,brand_id,name) values ('31000000-0000-4000-8000-000000000011','31000000-0000-4000-8000-000000000010','A'),('31000000-0000-4000-8000-000000000012','31000000-0000-4000-8000-000000000010','B');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values
 ('31000000-0000-4000-8000-000000000021','31000000-0000-4000-8000-000000000010','31000000-0000-4000-8000-000000000003','OWNER','ACTIVE'),
 ('31000000-0000-4000-8000-000000000022','31000000-0000-4000-8000-000000000010','31000000-0000-4000-8000-000000000004','MANAGER','ACTIVE'),
 ('31000000-0000-4000-8000-000000000023','31000000-0000-4000-8000-000000000010','31000000-0000-4000-8000-000000000005','MANAGER','ACTIVE');
insert into public.branch_permissions(membership_id,branch_id,permission) values
 ('31000000-0000-4000-8000-000000000022','31000000-0000-4000-8000-000000000011','BOOKINGS_VIEW'),
 ('31000000-0000-4000-8000-000000000022','31000000-0000-4000-8000-000000000011','BOOKINGS_MANAGE'),
 ('31000000-0000-4000-8000-000000000023','31000000-0000-4000-8000-000000000012','BOOKINGS_VIEW');
insert into public.policies(id,brand_id) values ('31000000-0000-4000-8000-000000000030','31000000-0000-4000-8000-000000000010');
insert into public.service_bookings(id,code,brand_id,branch_id,client_user_id,booking_status,booking_origin,customer_relationship,location_mode,scheduled_start_at,scheduled_end_at,currency,subtotal_snapshot,total_snapshot,policy_id,policy_version,requires_approval_snapshot,created_via,created_by_user_id) values
 ('31000000-0000-4000-8000-000000000041','B1','31000000-0000-4000-8000-000000000010','31000000-0000-4000-8000-000000000011','31000000-0000-4000-8000-000000000001','REQUESTED','UNKNOWN','NEW','CLIENT_HOME','2030-01-01 10:00Z','2030-01-01 11:00Z','EGP',100,100,'31000000-0000-4000-8000-000000000030',1,false,'CLIENT_APP','31000000-0000-4000-8000-000000000001'),
 ('31000000-0000-4000-8000-000000000042','B2','31000000-0000-4000-8000-000000000010','31000000-0000-4000-8000-000000000012','31000000-0000-4000-8000-000000000002','CONFIRMED','UNKNOWN','NEW','CLIENT_HOME','2030-01-01 10:00Z','2030-01-01 11:00Z','EGP',100,100,'31000000-0000-4000-8000-000000000030',1,false,'CLIENT_APP','31000000-0000-4000-8000-000000000002');
insert into public.booking_private_details(booking_id,address_text) values ('31000000-0000-4000-8000-000000000041','secret A'),('31000000-0000-4000-8000-000000000042','secret B');
insert into public.booking_events(booking_id,event_type,actor_kind,note) values ('31000000-0000-4000-8000-000000000041','TEST','SYSTEM','private note');
select throws_ok($$update public.policies set refund_rules='{"changed":true}' where id='31000000-0000-4000-8000-000000000030'$$,'23514',null,'referenced policy immutable');
select throws_ok($$update public.service_bookings set booking_origin='BRAND_SHARE_LINK' where code='B1'$$,'23514',null,'origin immutable');
select throws_ok($$update public.service_bookings set total_snapshot=1 where code='B1'$$,'23514',null,'price snapshot immutable');
select throws_ok($$update public.booking_events set note='changed'$$,null,null,'events append only');
select throws_ok($$update public.attribution_policy_versions set rules='{}' where version=1$$,'23514',null,'attribution policy immutable');
create function pg_temp.probe(r text,q text,out v text,out state text) language plpgsql as $$declare original name:=current_user; begin execute format('set local role %I',r); begin execute q into v; state:='00000'; exception when others then get stacked diagnostics state=returned_sqlstate; end; execute format('set local role %I',original); end$$;
set local request.jwt.claim.sub='31000000-0000-4000-8000-000000000001';
select is((select v from pg_temp.probe('authenticated','select count(*) from public.service_bookings')),'1','client sees own booking only');
select is((select v from pg_temp.probe('authenticated','select count(*) from public.service_bookings where code=''B2''')),'0','client cannot read another booking by id');
select is((select v from pg_temp.probe('authenticated','select count(*) from public.booking_private_details')),'1','client sees own private details');
select is((select v from pg_temp.probe('authenticated','select coalesce(note,''hidden'') from public.v_my_booking_events')),'hidden','client event note hidden');
select is((select state from pg_temp.probe('authenticated','select note from public.booking_events')),'42501','raw event notes denied');
set local request.jwt.claim.sub='31000000-0000-4000-8000-000000000004';
select is((select v from pg_temp.probe('authenticated','select count(*) from public.v_brand_bookings')),'1','manager sees assigned branch only');
select is((select v from pg_temp.probe('authenticated','select note from public.v_my_booking_events')),'private note','authorized manager sees the event note');
select is((select v from pg_temp.probe('authenticated','select count(*) from public.booking_private_details')),'0','manager cannot see home before confirmation');
update public.service_bookings set booking_status='CONFIRMED' where code='B1';
select is((select v from pg_temp.probe('authenticated','select count(*) from public.booking_private_details')),'1','manager sees confirmed home in own branch');
set local request.jwt.claim.sub='31000000-0000-4000-8000-000000000005';
select is((select v from pg_temp.probe('authenticated','select count(*) from public.service_bookings where code=''B1''')),'0','other branch manager cannot read booking');
select is((select v from pg_temp.probe('authenticated','select count(*) from public.v_my_booking_events')),'0','other branch manager cannot read booking events');
select is((select v from pg_temp.probe('authenticated','select count(*) from public.booking_private_details')),'0','view permission alone does not reveal address');
set local request.jwt.claim.sub='31000000-0000-4000-8000-000000000003';
select is((select v from pg_temp.probe('authenticated','select count(*) from public.v_brand_bookings')),'2','owner sees both branches');
select is((select state from pg_temp.probe('authenticated','update public.service_bookings set version=2')),'42501','authenticated has no write grants');
select is((select state from pg_temp.probe('anon','select * from public.service_bookings')),'42501','anonymous reads denied');
select is((select state from pg_temp.probe('anon','select * from public.v_my_booking_events')),'42501','anonymous event projection denied');
select * from finish();
rollback;
