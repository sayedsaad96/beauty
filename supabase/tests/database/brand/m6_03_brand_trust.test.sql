begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m6_03_brand_trust_http.sql

create function pg_temp.trust_context(actor uuid, scope text, aal text default 'aal1', mfa_at timestamptz default null)
returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
    'actor_id',actor,'aal',aal,'verified_mfa_time',mfa_at,'scope',scope,
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.trust_request(scope text, brand uuid, version integer, payload jsonb default '{}'::jsonb,
  idem uuid default gen_random_uuid()) returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',idem,
    'aggregate_id',brand,'expected_version',version,'payload',payload);
$$;
create function pg_temp.review(brand uuid, version integer, decision text, idem uuid default gen_random_uuid())
returns jsonb language sql as $$
  select command.admin_review_brand_trust(pg_temp.trust_request('admin.reviewBrandTrust',brand,version,
    jsonb_build_object('decision',decision,'reason_code','LOCAL_TEST','reason_text','Synthetic test decision'),idem));
$$;

select pg_temp.trust_context('60300000-0000-4000-8000-000000000001','brand.publish');
select is(command.brand_publish(pg_temp.trust_request('brand.publish','60300000-0000-4000-8000-000000000011',1))->>'state',
  'PUBLISHED','brand can publish before applying for professional trust');
select pg_temp.trust_context('60300000-0000-4000-8000-000000000002','brand.publish');
select is(command.brand_publish(pg_temp.trust_request('brand.publish','60300000-0000-4000-8000-000000000012',1))->>'state',
  'PUBLISHED','brand with zero published photos can publish its public profile');
select is((select count(*) from public.brands where slug like 'trust-fixture-%' and trust_status='NOT_REQUESTED'),
  2::bigint,'AT-32 publishing never changes either trust state');

select pg_temp.trust_context('60300000-0000-4000-8000-000000000004','brand.requestProfessionalAccess');
select throws_ok($$select command.brand_request_professional_access(pg_temp.trust_request(
  'brand.requestProfessionalAccess','60300000-0000-4000-8000-000000000011',2))$$,
  'P0001','BRAND_OWNER_REQUIRED','AT-32 manager cannot request professional access');
select pg_temp.trust_context('60300000-0000-4000-8000-000000000002','brand.requestProfessionalAccess');
create temp table pending as select command.brand_request_professional_access(pg_temp.trust_request(
  'brand.requestProfessionalAccess','60300000-0000-4000-8000-000000000012',2,'{}',
  '60300000-0000-4000-8000-000000000051')) as body;
select is((select body->>'state' from pending),'PENDING_REVIEW','AT-32 verified phone and published profile with zero photos need review');
select is(command.brand_request_professional_access(pg_temp.trust_request(
  'brand.requestProfessionalAccess','60300000-0000-4000-8000-000000000012',2,'{}',
  '60300000-0000-4000-8000-000000000051')),(select body from pending),'owner retry returns the original result');
select is((select count(*) from public.moderation_cases where target_id='60300000-0000-4000-8000-000000000012'
  and category='BRAND_TRUST_REVIEW' and case_status='OPEN'),1::bigint,'owner retry opens one review case');
select is((select result from public.brand_trust_checks where brand_id='60300000-0000-4000-8000-000000000012'
  and check_type='PORTFOLIO_MIN'),'FAIL','minimum portfolio check reports failure');
select ok(not authz.auth_brand_trusted('60300000-0000-4000-8000-000000000012'),'AT-22 pending brand has no trusted access');

savepoint failed_checks;
update auth.users set phone_confirmed_at=null where id='60300000-0000-4000-8000-000000000001';
update public.brands set description=null where id='60300000-0000-4000-8000-000000000011';
update public.branches set area_id=null where id='60300000-0000-4000-8000-000000000021';
update public.services set is_active=false where id='60300000-0000-4000-8000-000000000031';
update public.app_config set value='4' where key='trust_min_portfolio_items';
update public.app_config set value='31' where key='trust_min_account_age_days';
insert into public.account_restrictions (subject_type,subject_id,scope,reason_code)
values ('BRAND','60300000-0000-4000-8000-000000000011','MODEL_DIRECTORY','LOCAL_TEST');
insert into public.moderation_cases (case_code,category,severity,target_type,target_id)
values ('TRUST-RISK-FIXTURE','IMPERSONATION','HIGH','BRAND','60300000-0000-4000-8000-000000000011');
select ok(not command._run_brand_trust_checks('60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000001'),
  'automatic checks collectively fail when source conditions change');
select is((select array_agg(check_type order by check_type) from public.brand_trust_checks
  where brand_id='60300000-0000-4000-8000-000000000011' and result='FAIL'),
  array['ACCOUNT_AGE','LOCATION_SET','PHONE_VERIFIED','PORTFOLIO_MIN','PROFILE_COMPLETE',
    'RESTRICTIONS_CLEAR','RISK_SIGNALS','SERVICE_PUBLISHED'],'each of the eight automatic checks can independently fail');
rollback to savepoint failed_checks;

select pg_temp.trust_context('60300000-0000-4000-8000-000000000001','brand.requestProfessionalAccess');
select is(command.brand_request_professional_access(pg_temp.trust_request(
  'brand.requestProfessionalAccess','60300000-0000-4000-8000-000000000011',2))->>'state',
  'ACTIVE','AT-32 all eight checks passing activates professional trust');
select is((select count(*) from public.brand_trust_checks where brand_id='60300000-0000-4000-8000-000000000011' and result='PASS'),
  8::bigint,'all successful automatic checks are recorded');
select is(command._brand_professional_invite_limit('60300000-0000-4000-8000-000000000011'),10,'new brand receives the lower invite cap');
select is(command._brand_professional_invite_limit('60300000-0000-4000-8000-000000000012'),0,'pending brand has no professional invite cap');

set local role authenticated;
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000001';
select is((select count(*) from public.brand_trust_checks),8::bigint,'owner sees only her brand checks');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000004';
select is((select count(*) from public.brand_trust_checks),0::bigint,'manager cannot read trust evidence');
select is((select count(*) from public.v_admin_brand_trust_status),0::bigint,'manager cannot read staff version projection');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000003';
set local request.jwt.claims = '{"role":"authenticated","aal":"aal2"}';
select is((select version from public.v_admin_brand_trust_status where brand_id='60300000-0000-4000-8000-000000000012'),
  3,'moderator can fetch the current version without brand membership');
reset role;

select pg_temp.trust_context('60300000-0000-4000-8000-000000000003','admin.reviewBrandTrust');
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE')$$,
  'P0001','MFA_REQUIRED','staff review requires AAL2');
select pg_temp.trust_context('60300000-0000-4000-8000-000000000003','admin.reviewBrandTrust','aal2',now()-interval '6 minutes');
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE')$$,
  'P0001','RECENT_MFA_REQUIRED','staff review requires recent MFA');
select pg_temp.trust_context('60300000-0000-4000-8000-000000000004','admin.reviewBrandTrust','aal2',now());
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE')$$,
  'P0001','ADMIN_PERMISSION_REQUIRED','AAL2 without staff permission cannot decide trust');
insert into public.admin_staff_memberships (user_id,staff_role)
values ('60300000-0000-4000-8000-000000000004','TRUST_SAFETY');
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000011',3,'RESTRICT')$$,
  'P0001','BRAND_TRUST_SELF_REVIEW','staff reviewer cannot decide trust for a brand they manage');
select pg_temp.trust_context('60300000-0000-4000-8000-000000000003','admin.reviewBrandTrust','aal2',now());
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',2,'APPROVE')$$,
  'P0001','VERSION_CONFLICT','admin decision checks current version');
select throws_ok($$select command.admin_review_brand_trust(pg_temp.trust_request(
  'admin.reviewBrandTrust','60300000-0000-4000-8000-000000000012',3,
  '{"decision":"APPROVE","reason_code":"LOCAL_TEST","reason_text":"   "}'))$$,
  'P0001','INVALID_BRAND_TRUST_REVIEW','admin decision requires a reason');

insert into public.account_restrictions (subject_type,subject_id,scope,reason_code)
values ('BRAND','60300000-0000-4000-8000-000000000012','ACCOUNT','LOCAL_TEST');
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE')$$,
  'P0001','BRAND_TRUST_RESTRICTION_ACTIVE','manual approval cannot override an active restriction');
delete from public.account_restrictions where subject_id='60300000-0000-4000-8000-000000000012';
update public.brands set brand_status='RESTRICTED' where id='60300000-0000-4000-8000-000000000012';
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE')$$,
  'P0001','BRAND_TRUST_RESTRICTION_ACTIVE','manual approval cannot override restricted brand status');
update public.brands set brand_status='PUBLISHED' where id='60300000-0000-4000-8000-000000000012';
update public.profiles set account_status='SUSPENDED' where user_id='60300000-0000-4000-8000-000000000002';
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE')$$,
  'P0001','BRAND_TRUST_RESTRICTION_ACTIVE','manual approval cannot grant access with a suspended owner');
update public.profiles set account_status='ACTIVE' where user_id='60300000-0000-4000-8000-000000000002';
create temp table approved as select pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE',
  '60300000-0000-4000-8000-000000000052') as body;
select is((select body->>'state' from approved),'ACTIVE','staff can approve pending professional trust');
select is(pg_temp.review('60300000-0000-4000-8000-000000000012',3,'APPROVE',
  '60300000-0000-4000-8000-000000000052'),(select body from approved),'admin retry does not decide twice');
select is((select count(*) from public.moderation_cases where target_id='60300000-0000-4000-8000-000000000012'
  and case_status='DECIDED' and decision_code='BRAND_TRUST_APPROVE' and decision_reason='Synthetic test decision'),
  1::bigint,'moderation case retains the decision and reason');
select is(pg_temp.review('60300000-0000-4000-8000-000000000011',3,'RESTRICT')->>'state','RESTRICTED',
  'staff can restrict active trust');
select is(pg_temp.review('60300000-0000-4000-8000-000000000012',4,'REVOKE')->>'state','REVOKED',
  'staff can revoke active trust');
select throws_ok($$select pg_temp.review('60300000-0000-4000-8000-000000000012',5,'APPROVE')$$,
  'P0001','INVALID_BRAND_TRUST_TRANSITION','staff approval cannot silently reactivate revoked trust');
select ok(not authz.auth_brand_trusted('60300000-0000-4000-8000-000000000011')
  and not authz.auth_brand_trusted('60300000-0000-4000-8000-000000000012'),'AT-22 both moderation transitions remove professional access');
select is((select count(*) from public.audit_events where target_id in (
  '60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000012')
  and action_code in ('brand.requestProfessionalAccess','admin.reviewBrandTrust')),5::bigint,'each trust transition is audited exactly once');
select is((select count(*) from private.outbox_events where aggregate_id in (
  '60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000012')
  and event_type='brand.trust_changed'),5::bigint,'each transition queues one notification event');
select * from finish();
rollback;
