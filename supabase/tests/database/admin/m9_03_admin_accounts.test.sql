begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;

-- The four users are deliberately isolated from prior M9 fixtures so this file
-- can be replayed under the database test runner.
insert into auth.users(id,phone,phone_confirmed_at) values
 ('90300000-0000-4000-8000-000000000001',null,null),
 ('90300000-0000-4000-8000-000000000002',null,null),
 ('90300000-0000-4000-8000-000000000003','+12025550903',now()),
 ('90300000-0000-4000-8000-000000000004',null,null);
insert into public.admin_staff_memberships(user_id,staff_role,status) values
 ('90300000-0000-4000-8000-000000000001','OWNER_SUPERADMIN','ACTIVE'),
 ('90300000-0000-4000-8000-000000000002','TRUST_SAFETY','ACTIVE');
update public.profiles set display_name='ليلى الحسابات' where user_id='90300000-0000-4000-8000-000000000003';
insert into public.user_roles(user_id,role,source) values
 ('90300000-0000-4000-8000-000000000003','MODEL','FIXTURE');
insert into public.model_profiles(user_id,display_name) values
 ('90300000-0000-4000-8000-000000000003','ليلى الحسابات');

create function pg_temp.admin_context(p_actor uuid,p_scope text,p_aal text default 'aal2',p_fresh boolean default true)
returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object(
    'principal_kind','authenticated','actor_id',p_actor,'scope',p_scope,'aal',p_aal,
    'verified_mfa_time',case when p_fresh then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') end,
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.envelope(p_command text,p_target uuid,p_version integer,p_payload jsonb)
returns jsonb language sql as $$
  select jsonb_build_object('command',p_command,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',p_target,'expected_version',p_version,'payload',p_payload);
$$;

-- Account directory does not disclose raw identifiers and is authorization gated.
set local role authenticated;
set local request.jwt.claim.sub='90300000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90300000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal1"}';
select is((select count(*) from public.v_admin_accounts),0::bigint,'account directory requires admin AAL2');
set local request.jwt.claims='{"sub":"90300000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select ok(exists(select 1 from public.v_admin_accounts where id='90300000-0000-4000-8000-000000000003'
  and display_name='ليلى الحسابات' and masked_phone='••••03' and account_status='ACTIVE'
  and version>=2 and 'MODEL'=any(roles)),'account directory returns the permitted masked projection');
select ok(exists(select 1 from public.admin_search_accounts('ليلى') where id='90300000-0000-4000-8000-000000000003'),
  'account directory supports normalized Arabic-name search');
select ok((select public.admin_account_detail('90300000-0000-4000-8000-000000000003')->'account' ? 'masked_phone'),
  'account detail contains its safe account projection');
reset role;
select ok(not has_table_privilege('authenticated','private.admin_account_projection','SELECT'),
  'raw administrator account projection is private');

-- A restriction is a concurrency-protected command, not a direct client write.
select pg_temp.admin_context('90300000-0000-4000-8000-000000000002','admin.restrictAccount');
create temp table restricted as
select request.req,command.admin_account_action(request.req) result from (
  select pg_temp.envelope('admin.restrictAccount','90300000-0000-4000-8000-000000000003',2,
    jsonb_build_object('scope','ACCOUNT','reason_code','SAFETY_REVIEW','reason_text','Verified safety restriction')) req
) request;
select is((select result->>'state' from restricted),'RESTRICTED','trust and safety can impose an account restriction');
select ok((select (result->>'entity_id')::uuid is not null and (result->>'version')::integer=3 from restricted),
  'restriction command returns a restriction identity and next profile version');
select is((select command.admin_account_action(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from restricted),
  (select result from restricted),'restriction retry is idempotent despite a new transport request id');
select is((select count(*) from public.account_restrictions where subject_id='90300000-0000-4000-8000-000000000003' and scope='ACCOUNT'),
  1::bigint,'restriction retry does not duplicate the enforcement row');

set local role authenticated;
set local request.jwt.claim.sub='90300000-0000-4000-8000-000000000003';
set local request.jwt.claims='{"sub":"90300000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal1"}';
select is(authz.auth_is_active(),false,'account restriction immediately makes the subject inactive');
reset role;
set local role authenticated;
set local request.jwt.claim.sub='90300000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90300000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select is((select account_status::text from public.v_admin_accounts where id='90300000-0000-4000-8000-000000000003'),
  'SUSPENDED','ACCOUNT scope is shown as effective suspension to administrators');
reset role;

-- The action must leave an auditable, appealable decision rather than an opaque block.
select ok(exists(select 1 from public.audit_events where actor_user_id='90300000-0000-4000-8000-000000000002'
  and action_code='admin.restrictAccount' and target_type='account_restriction'
  and target_id=(select (result->>'entity_id')::uuid from restricted)),
  'account restriction is audit logged against its enforcement record');
select ok(exists(select 1 from public.moderation_cases c where c.subject_user_id='90300000-0000-4000-8000-000000000003'
  and c.decision_code is not null and c.case_status in ('DECIDED','CLOSED')),
  'account restriction creates an appealable moderation decision');
select pg_temp.admin_context('90300000-0000-4000-8000-000000000003','safety.appeal','aal1',false);
select is(command.safety_command(pg_temp.envelope('safety.appeal',
  (select moderation_case_id from public.account_restrictions where id=(select (result->>'entity_id')::uuid from restricted)),null,
  '{"note":"I request a review of this restriction"}'::jsonb))->>'state','OPEN',
  'restricted subject can submit an appeal against the administrator decision');

select pg_temp.admin_context('90300000-0000-4000-8000-000000000002','admin.unrestrictAccount');
create temp table unrestricted as
select command.admin_account_action(pg_temp.envelope('admin.unrestrictAccount',
  '90300000-0000-4000-8000-000000000003',3,
  jsonb_build_object('restriction_id',(select result->>'entity_id' from restricted),'reason_code','REVIEW_COMPLETE','reason_text','Restriction lifted'))) result;
select is((select result->>'state' from unrestricted),'UNRESTRICTED','staff can lift the current restriction');
set local role authenticated;
set local request.jwt.claim.sub='90300000-0000-4000-8000-000000000003';
set local request.jwt.claims='{"sub":"90300000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal1"}';
select is(authz.auth_is_active(),true,'lifting the restriction restores active authorization');
reset role;

-- Sensitive reveal is separately permissioned, AAL2-fresh, short-lived and never persisted in audit/idempotency output.
select pg_temp.admin_context('90300000-0000-4000-8000-000000000002','admin.revealSensitive','aal2',true);
select throws_ok($$select command.admin_reveal_sensitive(pg_temp.envelope('admin.revealSensitive',
  '90300000-0000-4000-8000-000000000003',null,
  '{"kind":"ACCOUNT_PHONE","reason_code":"SAFETY_REVIEW","reason_text":"Need to contact subject"}'::jsonb))$$,
  'P0001','ADMIN_PERMISSION_REQUIRED','trust and safety lacks sensitive reveal by default');
select pg_temp.admin_context('90300000-0000-4000-8000-000000000001','admin.revealSensitive','aal2',false);
select throws_ok($$select command.admin_reveal_sensitive(pg_temp.envelope('admin.revealSensitive',
  '90300000-0000-4000-8000-000000000003',null,
  '{"kind":"ACCOUNT_PHONE","reason_code":"SAFETY_REVIEW","reason_text":"Need to contact subject"}'::jsonb))$$,
  'P0001','RECENT_MFA_REQUIRED','sensitive reveal requires fresh MFA');
select pg_temp.admin_context('90300000-0000-4000-8000-000000000001','admin.revealSensitive');
create temp table revealed as
select request.req,command.admin_reveal_sensitive(request.req) result from (
  select pg_temp.envelope('admin.revealSensitive','90300000-0000-4000-8000-000000000003',null,
    '{"kind":"ACCOUNT_PHONE","reason_code":"SAFETY_REVIEW","reason_text":"Need to contact subject"}'::jsonb) req
) request;
select is((select result->>'state' from revealed),'REVEALED','owner with fresh MFA can reveal the requested phone');
select ok((select (result->>'next_action')::jsonb->>'kind'='ACCOUNT_PHONE' and (result->>'next_action')::jsonb ? 'value'
  and (result->>'next_action')::jsonb ? 'expires_at' from revealed),'reveal returns the value only as expiring next action data');
select is((select command.admin_reveal_sensitive(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from revealed),
  (select result from revealed),'unexpired sensitive reveal retry returns the same lease result');
select is((select count(*) from private.admin_sensitive_reveals),1::bigint,'reveal creates one private lease');
select ok(not has_table_privilege('authenticated','private.admin_sensitive_reveals','SELECT'),
  'client roles cannot read reveal leases');
select ok(not exists(select 1 from public.audit_events a where a.action_code='admin.revealSensitive'
  and to_jsonb(a)::text like '%+12025550903%'),
  'audit event never stores the revealed phone');
select ok(not exists(select 1 from private.command_idempotency where command='admin.revealSensitive'
  and response::text like '%+12025550903%'),
  'idempotency receipt never stores the revealed phone');
update private.admin_sensitive_reveals set expires_at=clock_timestamp()-interval '1 microsecond';
select throws_ok($$select command.admin_reveal_sensitive(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from revealed$$,
  'P0001','SENSITIVE_REVEAL_EXPIRED','expired reveal lease cannot replay the sensitive value');

-- Verify a timed restriction does not behave like a full suspension.
select pg_temp.admin_context('90300000-0000-4000-8000-000000000002','admin.restrictAccount');
create temp table publish_restriction as
select command.admin_account_action(pg_temp.envelope('admin.restrictAccount',
  '90300000-0000-4000-8000-000000000003',4,jsonb_build_object('scope','CONTENT_PUBLISH',
  'ends_at',now()+interval '1 hour','reason_code','RIGHTS_REVIEW','reason_text','Content review pending'))) result;
select pg_temp.admin_context('90300000-0000-4000-8000-000000000003','portfolio.publish','aal1',false);
select throws_ok($$select command._assert_active_actor('90300000-0000-4000-8000-000000000003')$$,
  'P0001','ACCOUNT_ACTION_RESTRICTED','content restriction blocks publication through its ordinary guard');
select pg_temp.admin_context('90300000-0000-4000-8000-000000000003','portfolio.hide','aal1',false);
select lives_ok($$select command._assert_active_actor('90300000-0000-4000-8000-000000000003')$$,
  'content restriction still allows the author to hide material');
select pg_temp.admin_context('90300000-0000-4000-8000-000000000002','admin.restrictAccount');
select throws_ok($$select command.admin_account_action(pg_temp.envelope('admin.restrictAccount',
  '90300000-0000-4000-8000-000000000001',1,'{"scope":"ACCOUNT","reason_code":"SAFETY_REVIEW","reason_text":"Staff protection fixture"}'))$$,
  'P0001','ACCOUNT_MODERATION_TARGET_PROTECTED','account moderation cannot suspend a current staff member');

insert into public.brands(id,name,slug,brand_type)
values ('90300000-0000-4000-8000-000000000101','Audit fixture','audit-fixture','BEAUTY_CENTER');
insert into public.brand_memberships(brand_id,user_id,member_role,status)
values ('90300000-0000-4000-8000-000000000101','90300000-0000-4000-8000-000000000003','OWNER','ACTIVE');
insert into public.brand_customers(id,brand_id,display_name,phone_e164,phone_source,created_via)
values ('90300000-0000-4000-8000-000000000102','90300000-0000-4000-8000-000000000101',
  'Synthetic CRM customer','+12025550107','ENTERED_BY_BRAND','BUSINESS_APP');
insert into public.verification_checks(id,subject_user_id,purpose,method,provider,result,
  reference_media_version,provider_session_id,checked_at,evidence_ref)
values ('90300000-0000-4000-8000-000000000103','90300000-0000-4000-8000-000000000003',
  'RECHECK','LIVENESS_FACE_MATCH','FIXTURE','FAILED',1,'fixture-reference-903',now(),'opaque.fixture.reference');

select pg_temp.admin_context('90300000-0000-4000-8000-000000000001','admin.revealSensitive');
select is(((command.admin_reveal_sensitive(pg_temp.envelope('admin.revealSensitive',
  '90300000-0000-4000-8000-000000000003',null,
  '{"kind":"CRM_PHONE","resource_id":"90300000-0000-4000-8000-000000000102","reason_code":"CASE_REVIEW","reason_text":"Assigned CRM case"}')))->>'next_action')::jsonb->>'value',
  '+12025550107','authorized exceptional CRM reveal is tied to the reviewed account brand');
select throws_ok($$select command.admin_reveal_sensitive(pg_temp.envelope('admin.revealSensitive',
  '90300000-0000-4000-8000-000000000004',null,
  '{"kind":"CRM_PHONE","resource_id":"90300000-0000-4000-8000-000000000102","reason_code":"CASE_REVIEW","reason_text":"Wrong brand fixture"}'))$$,
  'P0001','SENSITIVE_RECORD_UNAVAILABLE','another account cannot be used to reveal the CRM contact');
select is(((command.admin_reveal_sensitive(pg_temp.envelope('admin.revealSensitive',
  '90300000-0000-4000-8000-000000000003',null,
  '{"kind":"VERIFICATION_REFERENCE","resource_id":"90300000-0000-4000-8000-000000000103","reason_code":"CASE_REVIEW","reason_text":"Assigned provider evidence case"}')))->>'next_action')::jsonb->>'value',
  'opaque.fixture.reference','verified permissions reveal only the referenced provider evidence identifier');
select throws_ok($$select command.admin_reveal_sensitive(pg_temp.envelope('admin.revealSensitive',
  '90300000-0000-4000-8000-000000000004',null,
  '{"kind":"VERIFICATION_REFERENCE","resource_id":"90300000-0000-4000-8000-000000000103","reason_code":"CASE_REVIEW","reason_text":"Wrong model fixture"}'))$$,
  'P0001','SENSITIVE_RECORD_UNAVAILABLE','another model cannot be used to reveal the evidence reference');

update public.admin_permission_grants set revoked_at=clock_timestamp()
where user_id='90300000-0000-4000-8000-000000000002' and permission='AUDIT_READ' and revoked_at is null;
set local role authenticated;
set local request.jwt.claim.sub='90300000-0000-4000-8000-000000000002';
set local request.jwt.claims='{"sub":"90300000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}';
select is((select public.admin_account_detail('90300000-0000-4000-8000-000000000003')->'audit'),'[]'::jsonb,
  'account restriction permission cannot replace the audit grant');
select ok((select jsonb_array_length(public.admin_account_detail('90300000-0000-4000-8000-000000000003')->'moderation')>0),
  'moderation access survives revocation of the independent audit grant');
reset role;

update public.admin_permission_grants set revoked_at=clock_timestamp()
where user_id='90300000-0000-4000-8000-000000000002' and permission='MODERATION_DECIDE' and revoked_at is null;
set local role authenticated;
select is((select public.admin_account_detail('90300000-0000-4000-8000-000000000003')->'moderation'),'[]'::jsonb,
  'account restriction permission cannot replace the moderation grant');
select ok(exists(select 1 from public.v_admin_accounts where id='90300000-0000-4000-8000-000000000003'),
  'masked account search remains available with the account restriction grant');
reset role;

select * from finish();
rollback;
