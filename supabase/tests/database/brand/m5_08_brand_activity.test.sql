begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
insert into auth.users(id,raw_user_meta_data) values
 ('50800000-0000-4000-8000-000000000001','{}'),('50800000-0000-4000-8000-000000000002','{}'),('50800000-0000-4000-8000-000000000003','{}');
insert into public.brands(id,name,slug,brand_type) values
 ('50800000-0000-4000-8000-000000000101','A','m508-a','MAKEUP_ARTIST'),('50800000-0000-4000-8000-000000000102','B','m508-b','MAKEUP_ARTIST');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values
 ('50800000-0000-4000-8000-000000000201','50800000-0000-4000-8000-000000000101','50800000-0000-4000-8000-000000000001','OWNER','ACTIVE'),
 ('50800000-0000-4000-8000-000000000202','50800000-0000-4000-8000-000000000101','50800000-0000-4000-8000-000000000002','MANAGER','ACTIVE'),
 ('50800000-0000-4000-8000-000000000203','50800000-0000-4000-8000-000000000102','50800000-0000-4000-8000-000000000003','OWNER','ACTIVE');
insert into public.audit_events(request_id,actor_user_id,actor_kind,action_code,target_type,target_id,after) values
 (gen_random_uuid(),'50800000-0000-4000-8000-000000000001','USER','brand.setMemberAccess','brand_membership','50800000-0000-4000-8000-000000000202','{"phone":"+20123456789"}'),
 (gen_random_uuid(),'50800000-0000-4000-8000-000000000003','USER','brand.setMemberAccess','brand_membership','50800000-0000-4000-8000-000000000203','{}');
set local role authenticated;
set local request.jwt.claim.sub = '50800000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_brand_activity),1::bigint,'owner sees only own brand');
select ok(not exists(select 1 from information_schema.columns where table_schema='public' and table_name='v_brand_activity' and column_name in ('before','after','reason_text')),'no audit payloads exposed');
set local request.jwt.claim.sub = '50800000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_brand_activity),0::bigint,'manager cannot read activity');
set local request.jwt.claim.sub = '50800000-0000-4000-8000-000000000003';
select is((select count(*) from public.v_brand_activity),1::bigint,'other owner isolated');
reset role;
select * from finish();
rollback;
