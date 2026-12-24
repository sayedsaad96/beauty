begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
insert into auth.users(id,raw_user_meta_data) values ('32000000-0000-4000-8000-000000000001','{}'),('32000000-0000-4000-8000-000000000002','{}'),('32000000-0000-4000-8000-000000000003','{}'),('32000000-0000-4000-8000-000000000004','{}');
insert into public.brands(id,brand_type,name,slug) values ('32000000-0000-4000-8000-000000000010','BEAUTY_CENTER','A','crm-a'),('32000000-0000-4000-8000-000000000020','BEAUTY_CENTER','B','crm-b');
insert into public.branches(id,brand_id,name) values ('32000000-0000-4000-8000-000000000011','32000000-0000-4000-8000-000000000010','A1'),('32000000-0000-4000-8000-000000000012','32000000-0000-4000-8000-000000000010','A2');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values ('32000000-0000-4000-8000-000000000031','32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000001','OWNER','ACTIVE'),('32000000-0000-4000-8000-000000000032','32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000002','MANAGER','ACTIVE'),('32000000-0000-4000-8000-000000000033','32000000-0000-4000-8000-000000000020','32000000-0000-4000-8000-000000000003','OWNER','ACTIVE');
insert into public.branch_permissions(membership_id,branch_id,permission) values ('32000000-0000-4000-8000-000000000032','32000000-0000-4000-8000-000000000011','CRM_VIEW'),('32000000-0000-4000-8000-000000000032','32000000-0000-4000-8000-000000000011','BOOKINGS_VIEW');
insert into public.brand_customers(id,brand_id,display_name,phone_e164,phone_source,created_via,linked_user_id) values
 ('32000000-0000-4000-8000-000000000041','32000000-0000-4000-8000-000000000010','External','+201234567890','ENTERED_BY_BRAND','BUSINESS_APP',null),
 ('32000000-0000-4000-8000-000000000042','32000000-0000-4000-8000-000000000010','Account','+201234567890','CLIENT_ACCOUNT','CLIENT_APP','32000000-0000-4000-8000-000000000004'),
 ('32000000-0000-4000-8000-000000000043','32000000-0000-4000-8000-000000000010','Other branch','+201234567890','ENTERED_BY_BRAND','BUSINESS_APP',null),
 ('32000000-0000-4000-8000-000000000044','32000000-0000-4000-8000-000000000020','Other brand','+201234567890','ENTERED_BY_BRAND','BUSINESS_APP',null);
insert into public.policies(id,brand_id) values ('32000000-0000-4000-8000-000000000050','32000000-0000-4000-8000-000000000010');
insert into public.service_bookings(id,code,brand_id,branch_id,brand_customer_id,booking_status,booking_origin,external_channel,customer_relationship,location_mode,scheduled_start_at,scheduled_end_at,currency,subtotal_snapshot,total_snapshot,policy_id,policy_version,requires_approval_snapshot,created_via,created_by_user_id) values
 ('32000000-0000-4000-8000-000000000061','CRM1','32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000011','32000000-0000-4000-8000-000000000041','CONFIRMED','MANUAL_EXTERNAL','PHONE','NEW','CLIENT_HOME','2030-01-01 10:00Z','2030-01-01 11:00Z','EGP',0,0,'32000000-0000-4000-8000-000000000050',1,false,'BUSINESS_APP','32000000-0000-4000-8000-000000000001'),
 ('32000000-0000-4000-8000-000000000062','CRM2','32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000012','32000000-0000-4000-8000-000000000043','CONFIRMED','MANUAL_EXTERNAL','PHONE','NEW','CLIENT_HOME','2030-01-01 10:00Z','2030-01-01 11:00Z','EGP',0,0,'32000000-0000-4000-8000-000000000050',1,false,'BUSINESS_APP','32000000-0000-4000-8000-000000000001');
insert into public.brand_customer_notes(brand_id,brand_customer_id,branch_id,body,created_by) values ('32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000041','32000000-0000-4000-8000-000000000011','note','32000000-0000-4000-8000-000000000001');
insert into public.customer_consents(brand_id,brand_customer_id,consent_type,granted,recorded_by) values ('32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000041','REMINDERS',true,'32000000-0000-4000-8000-000000000001');
create function pg_temp.probe(r text,q text,out v text,out state text) language plpgsql as $$declare original name:=current_user; begin execute format('set local role %I',r); begin execute q into v; state:='00000'; exception when others then get stacked diagnostics state=returned_sqlstate; end; execute format('set local role %I',original); end$$;
select throws_ok($$update public.brand_customers set linked_user_id='32000000-0000-4000-8000-000000000004' where id='32000000-0000-4000-8000-000000000041'$$,'23514',null,'external identity cannot be linked');
select throws_ok($$insert into public.brand_customers(brand_id,display_name,linked_user_id,created_via) values ('32000000-0000-4000-8000-000000000010','duplicate','32000000-0000-4000-8000-000000000004','CLIENT_APP')$$,'23505',null,'active in-app identity unique per brand');
select throws_ok($$update public.service_bookings set brand_customer_id='32000000-0000-4000-8000-000000000044' where code='CRM1'$$,'23503',null,'booking cannot reference other brand customer');
select throws_ok($$insert into public.brand_customer_notes(brand_id,brand_customer_id,branch_id,body,created_by) values ('32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000041','32000000-0000-4000-8000-000000000011',repeat('x',501),'32000000-0000-4000-8000-000000000001')$$,'23514',null,'notes limited to 500 characters');
set local request.jwt.claim.sub='32000000-0000-4000-8000-000000000002';
select is((select v from pg_temp.probe('authenticated','select count(*) from public.v_brand_customers')),'1','manager sees only booked customers in assigned branch');
select is((select v from pg_temp.probe('authenticated','select coalesce(phone_e164,''masked'') from public.v_brand_customers')),'masked','phone masked without contact permission');
select is((select v from pg_temp.probe('authenticated','select coalesce(customer_phone,''masked'') from public.v_brand_bookings')),'masked','booking phone masked without contact permission');
select is((select state from pg_temp.probe('authenticated','select phone_e164 from public.brand_customers')),'42501','raw phone denied');
select is((select v from pg_temp.probe('authenticated','select count(*) from public.brand_customer_notes')),'1','manager can see own branch notes');
select is((select v from pg_temp.probe('authenticated','select count(*) from public.customer_consents')),'1','manager sees scoped consents');
insert into public.branch_permissions(membership_id,branch_id,permission) values ('32000000-0000-4000-8000-000000000032','32000000-0000-4000-8000-000000000011','CRM_CONTACT_VIEW');
select is((select v from pg_temp.probe('authenticated','select phone_e164 from public.v_brand_customers')),'+201234567890','contact permission reveals scoped phone');
select is((select v from pg_temp.probe('authenticated','select customer_phone from public.v_brand_bookings')),'+201234567890','booking phone revealed for matching branch');
select is((select v from pg_temp.probe('authenticated',$$select coalesce(authz.crm_booking_phone('32000000-0000-4000-8000-000000000010','32000000-0000-4000-8000-000000000011','32000000-0000-4000-8000-000000000043'),'masked')$$)),'masked','direct function cannot use another branch customer');
set local request.jwt.claim.sub='32000000-0000-4000-8000-000000000003';
select is((select v from pg_temp.probe('authenticated','select count(*) from public.v_brand_customers')),'1','other brand owner cannot see same-phone records');
select is((select state from pg_temp.probe('authenticated','insert into public.brand_customers(brand_id,display_name,created_via) values (''32000000-0000-4000-8000-000000000020'',''x'',''BUSINESS_APP'')')),'42501','direct customer writes denied');
select is((select state from pg_temp.probe('anon','select * from public.v_brand_customers')),'42501','anonymous CRM denied');
select * from finish();
rollback;
