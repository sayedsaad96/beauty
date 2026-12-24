begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
insert into auth.users(id,raw_user_meta_data) values
 ('84000000-0000-4000-8000-000000000001','{}'),
 ('84000000-0000-4000-8000-000000000002','{}'),
 ('84000000-0000-4000-8000-000000000003','{}');
insert into public.brands(id,brand_type,name,slug) values
 ('84000000-0000-4000-8000-000000000010','BEAUTY_CENTER','Safety test','safety-test');
insert into public.branches(id,brand_id,name) values
 ('84000000-0000-4000-8000-000000000011','84000000-0000-4000-8000-000000000010','Branch');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values
 ('84000000-0000-4000-8000-000000000012','84000000-0000-4000-8000-000000000010','84000000-0000-4000-8000-000000000002','OWNER','ACTIVE');
insert into public.policies(id,brand_id) values
 ('84000000-0000-4000-8000-000000000013','84000000-0000-4000-8000-000000000010');
insert into public.service_bookings(id,code,brand_id,branch_id,client_user_id,booking_status,booking_origin,customer_relationship,location_mode,scheduled_start_at,scheduled_end_at,currency,subtotal_snapshot,total_snapshot,policy_id,policy_version,requires_approval_snapshot,created_via,created_by_user_id) values
 ('84000000-0000-4000-8000-000000000020','safety-home','84000000-0000-4000-8000-000000000010','84000000-0000-4000-8000-000000000011','84000000-0000-4000-8000-000000000001','REQUESTED','UNKNOWN','NEW','CLIENT_HOME','2030-01-01 10:00Z','2030-01-01 11:00Z','EGP',100,100,'84000000-0000-4000-8000-000000000013',1,false,'CLIENT_APP','84000000-0000-4000-8000-000000000001'),
 ('84000000-0000-4000-8000-000000000021','safety-branch','84000000-0000-4000-8000-000000000010','84000000-0000-4000-8000-000000000011','84000000-0000-4000-8000-000000000001','REQUESTED','UNKNOWN','NEW','IN_BRANCH','2030-01-02 10:00Z','2030-01-02 11:00Z','EGP',100,100,'84000000-0000-4000-8000-000000000013',1,false,'CLIENT_APP','84000000-0000-4000-8000-000000000001');
insert into public.booking_private_details(booking_id,address_text) values
 ('84000000-0000-4000-8000-000000000020','secret home address sentinel');
create function pg_temp.safety(actor uuid, scope text, target uuid, payload jsonb) returns jsonb language plpgsql as $$
begin
 perform set_config('beauty.command_context',jsonb_build_object('scope',scope,'principal_kind','authenticated','actor_id',actor,'transaction_id',pg_current_xact_id()::text,'aal','aal1')::text,true);
 return command.safety_command(jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),'aggregate_id',target,'expected_version',null,'payload',payload));
end $$;
select lives_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000001','safety.report','84000000-0000-4000-8000-000000000020','{"target_type":"BOOKING","reason_code":"HOME_VISIT_SAFETY"}')$$,'client can report a home visit');
select lives_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000002','safety.report','84000000-0000-4000-8000-000000000020','{"target_type":"BOOKING","reason_code":"HOME_VISIT_SAFETY"}')$$,'brand owner can report a home visit');
select throws_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000003','safety.report','84000000-0000-4000-8000-000000000020','{"target_type":"BOOKING","reason_code":"HOME_VISIT_SAFETY"}')$$,'P0001','HOME_VISIT_REPORT_TARGET_NOT_FOUND','unrelated user cannot report home visit');
select throws_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000001','safety.report','84000000-0000-4000-8000-000000000021','{"target_type":"BOOKING","reason_code":"HOME_VISIT_SAFETY"}')$$,'P0001','HOME_VISIT_REPORT_TARGET_NOT_FOUND','in-branch booking is not a home visit');
select throws_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000001','safety.report','84000000-0000-4000-8000-000000000010','{"target_type":"BRAND","reason_code":"HOME_VISIT_SAFETY"}')$$,'P0001','INVALID_SAFETY_REPORT','home-visit reason requires booking target');
select lives_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000001','safety.report','84000000-0000-4000-8000-000000000020','{"target_type":"BOOKING","reason_code":"HOME_VISIT_SAFETY"}')$$,'duplicate report is accepted');
select is((select count(*) from public.content_reports where reporter_user_id='84000000-0000-4000-8000-000000000001' and target_id='84000000-0000-4000-8000-000000000020'),1::bigint,'duplicate reports merge');
select ok(exists(select 1 from public.moderation_cases where target_id='84000000-0000-4000-8000-000000000020' and category='HOME_VISIT_SAFETY' and severity='HIGH'),'home visit queued as high severity');
select ok(not exists(select 1 from public.content_reports where target_id='84000000-0000-4000-8000-000000000020' and coalesce(note,'') like '%secret home address sentinel%'),'private address is not copied into report');
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id,case_status,decision_code,decided_at) values
 ('84000000-0000-4000-8000-000000000030','safety-decided','REPORT','HIGH','USER','84000000-0000-4000-8000-000000000001','84000000-0000-4000-8000-000000000001','DECIDED','NO_ACTION',now());
select lives_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000001','safety.appeal','84000000-0000-4000-8000-000000000030','{"note":"Please review"}')$$,'subject can appeal decision');
select is((select count(*) from public.moderation_cases where appeal_of_case_id='84000000-0000-4000-8000-000000000030' and category='APPEAL'),1::bigint,'appeal creates a linked case');
set local beauty.seed_environment='local';
\ir ../../fixtures/m6_05_castings_http.sql
update public.brands set brand_status='PUBLISHED' where id='60300000-0000-4000-8000-000000000011';
insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,
  venue_name,venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,
  visibility,casting_status,published_at)
values ('80400000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000011',
  '60300000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000001','Local casting',
  'Fixture','EDITORIAL','STUDIO','Local studio','Fixture','60300000-0000-4000-8000-000000000005',
  now()+interval '3 days',now()+interval '3 days 2 hours',2,'TFP','Fixture','PUBLIC_PROFESSIONAL','PUBLISHED',now());
insert into public.casting_applications(casting_id,model_user_id,origin)
values ('80400000-0000-4000-8000-000000000011','60500000-0000-4000-8000-000000000001','APPLIED');
select ok(command._casting_model_visible('60500000-0000-4000-8000-000000000001','80400000-0000-4000-8000-000000000011'),
  'model can see the authorized casting before blocking');
select is(pg_temp.safety('60500000-0000-4000-8000-000000000001','safety.block',
  '60300000-0000-4000-8000-000000000011','{"target_type":"BRAND"}')->>'state','BLOCKED','model can block the brand owner');
select ok(not command._casting_model_visible('60500000-0000-4000-8000-000000000001','80400000-0000-4000-8000-000000000011'),
  'casting access is hidden after a block');
select is((select count(*) from authz._model_casting_applications() a
  where a.casting_id='80400000-0000-4000-8000-000000000011'),0::bigint,'model application projection hides the blocked pair');
set local request.jwt.claim.sub='60300000-0000-4000-8000-000000000001';
select is((select count(*) from authz._brand_casting_applications() a
  where a.casting_id='80400000-0000-4000-8000-000000000011'),0::bigint,'brand application projection hides the blocked model');
select is(pg_temp.safety('60500000-0000-4000-8000-000000000001','safety.unblock',
  '60300000-0000-4000-8000-000000000011','{"target_type":"BRAND"}')->>'state','UNBLOCKED','caller can remove their block');
select ok(command._casting_model_visible('60500000-0000-4000-8000-000000000001','80400000-0000-4000-8000-000000000011'),
  'unblocking restores the ordinary casting access rule');
select throws_ok($$select pg_temp.safety('84000000-0000-4000-8000-000000000003','safety.appeal',
  '84000000-0000-4000-8000-000000000030','{"note":"I am not the subject"}')$$,
  'P0001','APPEAL_DECISION_NOT_FOUND','appeals cannot cross accounts');
select ok(not exists(select 1 from public.account_restrictions),'a user report does not apply a preventive restriction');
select * from finish();
rollback;
