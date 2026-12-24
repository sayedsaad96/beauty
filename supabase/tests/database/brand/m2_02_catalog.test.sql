begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
select has_table('public','branches','branches exist');
select has_table('public','branch_services','branch services exist');
select has_view('public','v_public_branches','public branches view exists');
select has_view('public','v_public_services','public services view exists');
select has_view('public','v_public_hours','public hours view exists');
select has_view('public','v_public_coverage','public coverage view exists');
select hasnt_column('public','branches','capacity','branch has no capacity');
select hasnt_column('public','branch_services','capacity','service has no capacity');
insert into public.brands(id,brand_type,name,slug,brand_status) values ('22000000-0000-4000-8000-000000000001','BEAUTY_CENTER','A','catalog-a','PUBLISHED'),('22000000-0000-4000-8000-000000000002','BEAUTY_CENTER','B','catalog-b','DRAFT');
insert into public.branches(id,brand_id,name) values ('22000000-0000-4000-8000-000000000101','22000000-0000-4000-8000-000000000001','A1'),('22000000-0000-4000-8000-000000000102','22000000-0000-4000-8000-000000000002','B1');
insert into public.service_categories(id,slug,name_ar,icon_key) values ('22000000-0000-4000-8000-000000000201','catalog-test','Test','test');
insert into public.services(id,brand_id,category_id,name) values ('22000000-0000-4000-8000-000000000301','22000000-0000-4000-8000-000000000001','22000000-0000-4000-8000-000000000201','S1'),('22000000-0000-4000-8000-000000000302','22000000-0000-4000-8000-000000000002','22000000-0000-4000-8000-000000000201','S2');
select throws_ok($$insert into public.branch_services(brand_id,branch_id,service_id,price_amount,duration_min,location_modes) values ('22000000-0000-4000-8000-000000000001','22000000-0000-4000-8000-000000000101','22000000-0000-4000-8000-000000000302',10,30,array['IN_BRANCH']::public.location_mode[])$$,'23503',null,'cross-brand service rejected');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes) values ('22000000-0000-4000-8000-000000000401','22000000-0000-4000-8000-000000000001','22000000-0000-4000-8000-000000000101','22000000-0000-4000-8000-000000000301',125,30,array['IN_BRANCH']::public.location_mode[]),('22000000-0000-4000-8000-000000000402','22000000-0000-4000-8000-000000000002','22000000-0000-4000-8000-000000000102','22000000-0000-4000-8000-000000000302',200,30,array['IN_BRANCH']::public.location_mode[]);
insert into public.branch_working_hours(branch_id,weekday,opens_at,closes_at) values ('22000000-0000-4000-8000-000000000101',1,'09:00','17:00');

select is((select count(*) from public.v_public_branches),1::bigint,'only published branches visible');
select is((select price_amount from public.v_public_services),125::numeric,'branch price is public');
select is((select count(*) from public.public_hours_projection),1::bigint,'hours projection is publicly readable');

update public.services set is_active=false where id='22000000-0000-4000-8000-000000000301';
select is((select count(*) from public.v_public_services),0::bigint,'service deactivation removes projection');
update public.services set is_active=true where id='22000000-0000-4000-8000-000000000301';
update public.brands set brand_status='RESTRICTED' where id='22000000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_public_branches),0::bigint,'restriction removes branch');
select is((select count(*) from public.v_public_hours),0::bigint,'restriction removes hours');
select is((select count(*) from public.v_public_services),0::bigint,'restriction removes services');
create function pg_temp.catalog_probe(client_role text, statement text, out result_value text, out result_state text) language plpgsql as $$
declare original_role name := current_user;
begin
 execute format('set local role %I', client_role);
 begin execute statement into result_value; result_state := '00000'; exception when others then get stacked diagnostics result_state = returned_sqlstate; end;
 execute format('set local role %I', original_role);
end $$;
insert into auth.users (id,raw_user_meta_data) values ('22000000-0000-4000-8000-000000000501','{}'),('22000000-0000-4000-8000-000000000502','{}'),('22000000-0000-4000-8000-000000000503','{}');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values ('22000000-0000-4000-8000-000000000601','22000000-0000-4000-8000-000000000001','22000000-0000-4000-8000-000000000501','OWNER','ACTIVE'),('22000000-0000-4000-8000-000000000602','22000000-0000-4000-8000-000000000001','22000000-0000-4000-8000-000000000502','MANAGER','ACTIVE'),('22000000-0000-4000-8000-000000000603','22000000-0000-4000-8000-000000000002','22000000-0000-4000-8000-000000000503','OWNER','ACTIVE');
insert into public.branches(id,brand_id,name) values ('22000000-0000-4000-8000-000000000103','22000000-0000-4000-8000-000000000001','A2');
insert into public.branch_permissions(membership_id,branch_id,permission) values ('22000000-0000-4000-8000-000000000602','22000000-0000-4000-8000-000000000101','SERVICES_MANAGE');
select throws_ok($$insert into public.branch_permissions(membership_id,branch_id,permission) values ('22000000-0000-4000-8000-000000000602','22000000-0000-4000-8000-000000000102','BOOKINGS_VIEW')$$,'23514',null,'cross-brand permission rejected');
select throws_ok($$update public.brand_memberships set brand_id='22000000-0000-4000-8000-000000000002' where id='22000000-0000-4000-8000-000000000602'$$,'23514',null,'membership cannot move across brands with a grant');
set local request.jwt.claim.sub='22000000-0000-4000-8000-000000000502';
select is((select result_value from pg_temp.catalog_probe('authenticated','select count(*) from public.branches')),'1','manager sees assigned branch only');
select is((select result_value from pg_temp.catalog_probe('authenticated','select count(*) from public.services')),'1','manager sees services in assigned branch');
select is((select result_state from pg_temp.catalog_probe('authenticated',$$update public.branches set name='Changed'$$)),'42501','client cannot write raw branches');
set local request.jwt.claim.sub='22000000-0000-4000-8000-000000000501';
select is((select result_value from pg_temp.catalog_probe('authenticated','select count(*) from public.branches')),'2','owner sees all own branches');
set local request.jwt.claim.sub='22000000-0000-4000-8000-000000000503';
select is((select result_value from pg_temp.catalog_probe('authenticated','select count(*) from public.branches')),'1','other brand cannot read first brand');
select is((select result_state from pg_temp.catalog_probe('anon','select count(*) from public.branches')),'42501','anonymous raw branch reads denied');
select is((select result_value from pg_temp.catalog_probe('anon','select count(*) from public.v_public_branches')),'0','anonymous public projection readable');
update public.brands set brand_status='PUBLISHED' where id='22000000-0000-4000-8000-000000000001';
insert into public.areas(id,level,name_ar) values ('22000000-0000-4000-8000-000000000701','GOVERNORATE','Catalog test');
insert into public.coverage_zones(id,branch_id,area_id,travel_fee_amount) values ('22000000-0000-4000-8000-000000000702','22000000-0000-4000-8000-000000000101','22000000-0000-4000-8000-000000000701',25);
insert into public.policies(id,brand_id) values ('22000000-0000-4000-8000-000000000703','22000000-0000-4000-8000-000000000001');
select is((select result_value from pg_temp.catalog_probe('anon','select count(*) from public.v_public_coverage')),'0','coverage hidden when home service is disabled');
update public.branches set accepts_home_service=true where id='22000000-0000-4000-8000-000000000101';
select is((select result_value from pg_temp.catalog_probe('anon','select count(*) from public.v_public_coverage')),'1','active home service coverage is public');
update public.branches set accepts_home_service=false where id='22000000-0000-4000-8000-000000000101';
select is((select count(*) from public.v_public_coverage),0::bigint,'disabling home service withdraws coverage');
update public.branches set accepts_home_service=true where id='22000000-0000-4000-8000-000000000101';
update public.service_categories set is_active=false where id='22000000-0000-4000-8000-000000000201';
select is((select count(*) from public.v_public_services),0::bigint,'inactive category withdraws services');
update public.service_categories set is_active=true where id='22000000-0000-4000-8000-000000000201';
select is((select count(*) from public.v_public_services),1::bigint,'category reactivation restores services');
update public.branches set status='INACTIVE' where id='22000000-0000-4000-8000-000000000101';
select is((select count(*) from public.v_public_services),0::bigint,'inactive branch withdraws services');
select is((select count(*) from public.v_public_coverage),0::bigint,'inactive branch withdraws coverage');
update public.branches set status='ACTIVE' where id='22000000-0000-4000-8000-000000000101';
select is((select result_value from pg_temp.catalog_probe('anon','select count(*) from public.v_public_policies')),'1','active policy is public');
update public.coverage_zones set is_active=false where id='22000000-0000-4000-8000-000000000702';
update public.policies set status='RETIRED' where id='22000000-0000-4000-8000-000000000703';
select is((select count(*) from public.v_public_coverage),0::bigint,'inactive coverage removed');
select is((select count(*) from public.v_public_policies),0::bigint,'retired policy removed');
update public.brands set brand_status='PUBLISHED' where id='22000000-0000-4000-8000-000000000002';
create temp table untouched_projection as select ctid as original_tid from public.public_branch_projection where id='22000000-0000-4000-8000-000000000102';
update public.branches set name='A changed' where id='22000000-0000-4000-8000-000000000101';
select is((select ctid::text from public.public_branch_projection where id='22000000-0000-4000-8000-000000000102'),(select original_tid::text from untouched_projection),'other brand projection is not rebuilt');
select is((select result_state from pg_temp.catalog_probe('anon','select * from public.policies')),'42501','anonymous raw policies denied');
select is((select result_state from pg_temp.catalog_probe('anon','select * from public.time_blocks')),'42501','anonymous raw time blocks denied');
select * from finish();
rollback;






