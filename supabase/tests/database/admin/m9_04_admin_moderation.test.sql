begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;

insert into auth.users(id,phone_confirmed_at) values
 ('90400000-0000-4000-8000-000000000001',now()),
 ('90400000-0000-4000-8000-000000000002',now()),
 ('90400000-0000-4000-8000-000000000003',now()),
 ('90400000-0000-4000-8000-000000000004',now()),
 ('90400000-0000-4000-8000-000000000005',now());
insert into public.admin_staff_memberships(user_id,staff_role,status) values
 ('90400000-0000-4000-8000-000000000001','OWNER_SUPERADMIN','ACTIVE'),
 ('90400000-0000-4000-8000-000000000002','TRUST_SAFETY','ACTIVE'),
 ('90400000-0000-4000-8000-000000000003','TRUST_SAFETY','ACTIVE'),
 ('90400000-0000-4000-8000-000000000005','TRUST_SAFETY','ACTIVE');

create function pg_temp.moderation_context(p_actor uuid,p_scope text,p_aal text default 'aal2')
returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object(
    'principal_kind','authenticated','actor_id',p_actor,'scope',p_scope,'aal',p_aal,
    'verified_mfa_time',case when p_aal='aal2' then
      to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') end,
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.moderation_request(p_command text,p_target uuid,p_version integer,p_payload jsonb)
returns jsonb language sql as $$
  select jsonb_build_object('command',p_command,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',p_target,'expected_version',p_version,'payload',p_payload);
$$;

insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
values ('90400000-0000-4000-8000-000000000010','m9-04-primary','REPORT','HIGH','USER',
  '90400000-0000-4000-8000-000000000004','90400000-0000-4000-8000-000000000004');
insert into public.content_reports(id,reporter_user_id,target_type,target_id,reason_code,moderation_case_id,report_status)
values ('90400000-0000-4000-8000-000000000011','90400000-0000-4000-8000-000000000004','USER',
  '90400000-0000-4000-8000-000000000004','HARASSMENT','90400000-0000-4000-8000-000000000010','LINKED_TO_CASE');

-- Queue and case detail are safe, permissioned projections rather than raw tables.
set local role authenticated;
set local request.jwt.claim.sub='90400000-0000-4000-8000-000000000002';
set local request.jwt.claims='{"sub":"90400000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal1"}';
select is((select count(*) from public.v_admin_moderation_queue),0::bigint,'moderation queue requires AAL2');
set local request.jwt.claims='{"sub":"90400000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}';
select ok(exists(select 1 from public.v_admin_moderation_queue where id='90400000-0000-4000-8000-000000000010'),
  'authorized staff can read the moderation queue');
select ok((select public.admin_moderation_case_detail('90400000-0000-4000-8000-000000000010') ? 'id'),
  'authorized staff can read the narrow case detail projection');
select is((select sla_due_at from public.v_admin_moderation_queue where id='90400000-0000-4000-8000-000000000010'),
  null::timestamptz,'pending OD-08 applies no SLA by default');
reset role;
update public.app_config set value='{"REPORT":{"HIGH":8}}' where key='moderation_sla_hours';
set local role authenticated;
select is((select sla_due_at-created_at from public.v_admin_moderation_queue where id='90400000-0000-4000-8000-000000000010'),
  interval '8 hours','configured SLA is calculated by category and severity');
reset role;

-- Assignment links a case to its report and locks the case version for later decision.
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000002','admin.assignCase');
create temp table assigned as
select request.req,command.admin_assign_case(request.req) result from (
  select pg_temp.moderation_request('admin.assignCase','90400000-0000-4000-8000-000000000010',1,
    jsonb_build_object('target_type','CASE','assignee_id','90400000-0000-4000-8000-000000000003')) req
) request;
select is((select result->>'state' from assigned),'IN_REVIEW','assignment transitions the open case into review');
select ok((select (result->>'entity_id')::uuid='90400000-0000-4000-8000-000000000010'::uuid
  and (result->>'version')::integer=2 from assigned),'assignment returns the case identity and new version');
select is((select moderation_case_id from public.content_reports where id='90400000-0000-4000-8000-000000000011'),
  '90400000-0000-4000-8000-000000000010'::uuid,'linked report remains attached to its assigned case');
select is((select command.admin_assign_case(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from assigned),
  (select result from assigned),'assignment retry preserves its initial result');

-- Assignment does not manufacture a reviewer conflict; the assigned staff member
-- can decide an ordinary case, while subject/reporter conflicts remain blocked.
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000003','admin.decideCase');
create temp table decided as
select command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000010',2,
  '{"decision":"NO_ACTION","reason_code":"REVIEW_COMPLETE","reason_text":"No action warranted"}'::jsonb)) result;
select is((select result->>'state' from decided),'DECIDED','assigned reviewer can decide NO_ACTION');
select ok(exists(select 1 from public.moderation_cases where id='90400000-0000-4000-8000-000000000010'
  and decision_code='NO_ACTION' and decided_by='90400000-0000-4000-8000-000000000003'),
  'NO_ACTION decision records the assigned reviewer');
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
values ('90400000-0000-4000-8000-000000000012','m9-04-self-conflict','REPORT','NORMAL','USER',
  '90400000-0000-4000-8000-000000000005','90400000-0000-4000-8000-000000000005');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000005','admin.decideCase');
select throws_ok($$select command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000012',1,
  '{"decision":"NO_ACTION","reason_code":"REVIEW_COMPLETE","reason_text":"Self review is prohibited"}'::jsonb))$$,
  'P0001','MODERATION_TARGET_CONFLICT','a staff member cannot decide their own subject case');

-- REPORT intake creates and assigns a case when its report was not pre-linked.
insert into public.content_reports(id,reporter_user_id,target_type,target_id,reason_code)
values ('90400000-0000-4000-8000-000000000013','90400000-0000-4000-8000-000000000004','USER',
  '90400000-0000-4000-8000-000000000005','SPAM');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000002','admin.assignCase');
create temp table report_intake as
select command.admin_assign_case(pg_temp.moderation_request('admin.assignCase',
  '90400000-0000-4000-8000-000000000013',null,
  jsonb_build_object('target_type','REPORT','assignee_id','90400000-0000-4000-8000-000000000003'))) result;
select is((select result->>'state' from report_intake),'IN_REVIEW','unlinked report intake creates an assigned review case');
select ok(exists(select 1 from public.content_reports where id='90400000-0000-4000-8000-000000000013'
  and moderation_case_id=(select (result->>'entity_id')::uuid from report_intake)),
  'unlinked report is linked to the case created by intake');
select ok((select public.admin_moderation_case_detail((select (result->>'entity_id')::uuid from report_intake))
  ->'reports'->0->>'reporter_masked'='true' from report_intake),'case detail masks report reporters');

-- Scope restriction decisions require both moderation and account-restriction authority.
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
values ('90400000-0000-4000-8000-000000000020','m9-04-restrict','REPORT','HIGH','USER',
  '90400000-0000-4000-8000-000000000004','90400000-0000-4000-8000-000000000004');
update public.admin_permission_grants set revoked_at=clock_timestamp()
where user_id='90400000-0000-4000-8000-000000000002' and permission='ACCOUNT_RESTRICT' and revoked_at is null;
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000002','admin.decideCase');
select throws_ok($$select command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000020',1,
  '{"decision":"RESTRICT_SCOPE","scope":"CONTENT_PUBLISH","reason_code":"RIGHTS_REVIEW","reason_text":"Rights review required"}'::jsonb))$$,
  'P0001','ADMIN_PERMISSION_REQUIRED','moderation permission alone cannot impose an account restriction');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000001','admin.decideCase');
select is(command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000020',1,
  '{"decision":"RESTRICT_SCOPE","scope":"CONTENT_PUBLISH","reason_code":"RIGHTS_REVIEW","reason_text":"Rights review required"}'::jsonb))->>'state',
  'DECIDED','owner can decide a scope restriction');
select ok(exists(select 1 from public.account_restrictions where subject_id='90400000-0000-4000-8000-000000000004'
  and scope='CONTENT_PUBLISH'),'scope decision creates its enforcement restriction');

-- An appeal cannot be upheld by the staff member who made the original decision.
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id,case_status,
  decision_code,decided_by,decided_at,appeal_of_case_id)
values ('90400000-0000-4000-8000-000000000030','m9-04-appeal','APPEAL','NORMAL','USER',
  '90400000-0000-4000-8000-000000000004','90400000-0000-4000-8000-000000000004','OPEN',null,null,null,
  '90400000-0000-4000-8000-000000000010');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000003','admin.decideCase');
select throws_ok($$select command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000030',1,
  '{"decision":"UPHOLD","reason_code":"REVIEW_COMPLETE","reason_text":"Original decision remains correct"}'::jsonb))$$,
  'P0001','MODERATION_INDEPENDENT_REVIEW_REQUIRED','original reviewer cannot decide the appeal');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000002','admin.decideCase');
select is(command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000030',1,
  '{"decision":"UPHOLD","reason_code":"REVIEW_COMPLETE","reason_text":"Original decision remains correct"}'::jsonb))->>'state',
  'DECIDED','a separate reviewer can uphold the appeal decision');

-- Reversing the appeal lifts only the restriction created for that decision and
-- advances the M9-03 account version without touching unrelated scopes.
insert into public.account_restrictions(subject_type,subject_id,scope,reason_code,created_by)
values ('USER','90400000-0000-4000-8000-000000000004','BOOKING_CREATE','INDEPENDENT_SCOPE',
  '90400000-0000-4000-8000-000000000001');
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id,case_status,appeal_of_case_id)
values ('90400000-0000-4000-8000-000000000021','m9-04-restrict-appeal','APPEAL','NORMAL','USER',
  '90400000-0000-4000-8000-000000000004','90400000-0000-4000-8000-000000000004','OPEN',
  '90400000-0000-4000-8000-000000000020');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000001','admin.decideCase');
select throws_ok($$select command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000021',1,
  '{"decision":"REVERSE","reason_code":"REVIEW_COMPLETE","reason_text":"Restriction must be reversed"}'::jsonb))$$,
  'P0001','MODERATION_INDEPENDENT_REVIEW_REQUIRED','original restriction reviewer cannot reverse their own appeal');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000003','admin.decideCase');
select is(command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',
  '90400000-0000-4000-8000-000000000021',1,
  '{"decision":"REVERSE","reason_code":"REVIEW_COMPLETE","reason_text":"Restriction must be reversed"}'::jsonb))->>'state',
  'DECIDED','independent appeal reviewer can reverse a restriction decision');
select ok(exists(select 1 from public.account_restrictions where moderation_case_id='90400000-0000-4000-8000-000000000020'
  and ends_at<=clock_timestamp()),'reversal ends the case restriction and retains its history');
select ok(exists(select 1 from public.account_restrictions where subject_id='90400000-0000-4000-8000-000000000004'
  and scope='BOOKING_CREATE'),'reversal preserves unrelated active restriction scopes');
select ok((select version>=3 from public.profiles where user_id='90400000-0000-4000-8000-000000000004'),
  'restriction and reversal advance the M9-03 account version');

-- Content holds remain an internal moderation capability: clients cannot alter
-- visibility directly or inspect the case-to-content mapping.
select ok(not has_table_privilege('authenticated','private.moderation_content_holds','SELECT'),
  'content moderation holds are private');
select ok(not has_function_privilege('authenticated','private.moderation_set_content(public.moderation_cases,boolean)','EXECUTE'),
  'clients cannot invoke the internal hide or restore primitive');
set local role authenticated;
set local request.jwt.claim.sub='90400000-0000-4000-8000-000000000002';
set local request.jwt.claims='{"sub":"90400000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}';
select throws_ok($$update public.service_reviews set status='HIDDEN_BY_MODERATION'$$,
  '42501',null,'staff cannot directly hide service-review content outside moderation command');
select throws_ok($$update public.castings set casting_status='DRAFT'$$,
  '42501',null,'staff cannot directly restore or alter casting visibility');
reset role;

set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql
select command._recompute_review_eligibility('3a000000-0000-4000-8000-000000000014');

insert into public.service_reviews(id,booking_id,brand_id,branch_id,client_user_id,rating,body)
select '90400000-0000-4000-8000-000000000040',id,brand_id,branch_id,client_user_id,4,'Original review text'
from public.service_bookings where id='3a000000-0000-4000-8000-000000000014';
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
values ('90400000-0000-4000-8000-000000000041','m9-04-review-hide','REPORT','NORMAL','SERVICE_REVIEW',
  '90400000-0000-4000-8000-000000000040','3a000000-0000-4000-8000-000000000001');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000003','admin.moderateContent');
select is(command.admin_moderate_content(pg_temp.moderation_request('admin.moderateContent',
  '90400000-0000-4000-8000-000000000041',1,
  '{"action":"HIDE","reason_code":"REVIEW_HIDDEN","reason_text":"Temporarily hidden following review"}'))->>'state',
  'DECIDED','the content command hides a service review');
select is((select count(*) from public.v_public_service_reviews
  where id='90400000-0000-4000-8000-000000000040'),0::bigint,'hidden review leaves the public projection');

set local role authenticated;
set local request.jwt.claim.sub='3a000000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"3a000000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal1"}';
select ok(exists(select 1 from public.v_my_moderation_decisions where id='90400000-0000-4000-8000-000000000041'
  and decision_reason='Temporarily hidden following review' and appeal_command='safety.appeal'),
  'affected review author can read the decision reason and appeal route');
reset role;
select pg_temp.moderation_context('3a000000-0000-4000-8000-000000000001','safety.appeal','aal1');
create temp table review_appeal as
select (command.safety_command(pg_temp.moderation_request('safety.appeal','90400000-0000-4000-8000-000000000041',null,
  '{"note":"I would like an independent moderation review."}'))->>'entity_id')::uuid as id;
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000001','admin.decideCase');
select is(command.admin_decide_case(pg_temp.moderation_request('admin.decideCase',(select id from review_appeal),1,
  '{"decision":"REVERSE","reason_code":"REVIEW_COMPLETE","reason_text":"Independent review found no violation"}'))->>'state',
  'DECIDED','an independent appeal reviewer can reverse a content hide');
select is((select body from public.v_public_service_reviews where id='90400000-0000-4000-8000-000000000040'),
  'Original review text','appeal restores the original public review unchanged');

insert into public.model_profiles(user_id,display_name)
values ('90400000-0000-4000-8000-000000000004','Moderation test model');
insert into public.areas(id,level,name_ar)
values ('90400000-0000-4000-8000-000000000049','GOVERNORATE','منطقة اختبار الإشراف');
update public.brands set trust_status='ACTIVE' where id='33000000-0000-4000-8000-000000000001';
insert into public.castings(id,brand_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status)
select '90400000-0000-4000-8000-000000000050',brand_id,'35000000-0000-4000-8000-000000000002','Synthetic casting',
  'Synthetic casting brief','MAKEUP','STUDIO','Studio','Private studio address','90400000-0000-4000-8000-000000000049',now()+interval '1 day',
  now()+interval '2 days',1,'PAID','Test fee','PUBLIC_PROFESSIONAL','PUBLISHED'
from public.branches where id='33000000-0000-4000-8000-000000000002';
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
values ('90400000-0000-4000-8000-000000000051','m9-04-casting-hide','REPORT','HIGH','CASTING',
  '90400000-0000-4000-8000-000000000050','35000000-0000-4000-8000-000000000002');
select ok(command._casting_model_visible('90400000-0000-4000-8000-000000000004','90400000-0000-4000-8000-000000000050'),
  'active casting is discoverable by the model before moderation');
select pg_temp.moderation_context('90400000-0000-4000-8000-000000000001','admin.moderateContent');
select is(command.admin_moderate_content(pg_temp.moderation_request('admin.moderateContent',
  '90400000-0000-4000-8000-000000000051',1,
  '{"action":"HIDE","reason_code":"CASTING_HIDDEN","reason_text":"Casting is hidden following moderation"}'))->>'state',
  'DECIDED','casting moderation records a hide decision');
select ok(not command._casting_model_visible('90400000-0000-4000-8000-000000000004','90400000-0000-4000-8000-000000000050'),
  'casting hold immediately removes model discovery');
select throws_ok($$insert into public.casting_applications(casting_id,model_user_id,origin)
  values ('90400000-0000-4000-8000-000000000050','90400000-0000-4000-8000-000000000004','INVITED')$$,
  'P0001','CASTING_APPLICATIONS_CLOSED','hidden casting cannot receive a new invitation');
select is((select casting_status::text from public.castings where id='90400000-0000-4000-8000-000000000050'),
  'PUBLISHED','moderation hide preserves the casting lifecycle state');
select is(command.admin_moderate_content(pg_temp.moderation_request('admin.moderateContent',
  '90400000-0000-4000-8000-000000000051',2,
  '{"action":"RESTORE","reason_code":"REVIEW_COMPLETE","reason_text":"Casting hold can be lifted"}'))->>'version',
  '3','restoring casting visibility advances the version');
select ok(command._casting_model_visible('90400000-0000-4000-8000-000000000004','90400000-0000-4000-8000-000000000050'),
  'restored casting returns to model discovery');

insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
values ('90400000-0000-4000-8000-000000000060','BRAND','33000000-0000-4000-8000-000000000001','private-media',
  'moderation-test/full','moderation-test/thumb','image/webp',128,12,12,'READY');
insert into public.portfolio_items(id,brand_id,media_asset_id,title,caption)
values ('90400000-0000-4000-8000-000000000061','33000000-0000-4000-8000-000000000001',
  '90400000-0000-4000-8000-000000000060','Original item','Original caption');
insert into public.rights_evidence(id,portfolio_item_id,kind,declaration_doc_version,all_subjects_consented,photographer_rights_declared)
values ('90400000-0000-4000-8000-000000000062','90400000-0000-4000-8000-000000000061','SELF_DECLARATION','1',true,true);
update public.portfolio_items set publish_status='PUBLISHED',published_at=now(),
  rights_evidence_id='90400000-0000-4000-8000-000000000062',public_path='90400000-0000-4000-8000-000000000063'
where id='90400000-0000-4000-8000-000000000061';
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
values ('90400000-0000-4000-8000-000000000064','m9-04-portfolio-hide','REPORT','HIGH','PORTFOLIO_ITEM',
  '90400000-0000-4000-8000-000000000061','35000000-0000-4000-8000-000000000002');
select is(command.admin_moderate_content(pg_temp.moderation_request('admin.moderateContent',
  '90400000-0000-4000-8000-000000000064',1,
  '{"action":"HIDE","reason_code":"CONTENT_HIDDEN","reason_text":"The portfolio item is hidden following moderation"}'))->>'state',
  'DECIDED','portfolio moderation records the hide decision');
select ok(exists(select 1 from private.portfolio_publication_cleanup where public_path='90400000-0000-4000-8000-000000000063'),
  'portfolio hide queues retirement of the exact public generation');
select is(command.admin_moderate_content(pg_temp.moderation_request('admin.moderateContent',
  '90400000-0000-4000-8000-000000000064',2,
  '{"action":"RESTORE","reason_code":"REVIEW_COMPLETE","reason_text":"The portfolio item may be republished"}'))->>'state',
  'DECIDED','portfolio moderation can release the publication hold');
select ok(exists(select 1 from public.portfolio_items where id='90400000-0000-4000-8000-000000000061'
  and publish_status='HIDDEN' and public_path is null and caption='Original caption'),
  'release preserves original content and requires a new rights-checked public generation');

select * from finish();
rollback;
