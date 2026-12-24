begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;

insert into auth.users(id,phone,phone_confirmed_at) values
 ('80900000-0000-4000-8000-000000000011','+12025550171',now()),
 ('80900000-0000-4000-8000-000000000012','+12025550172',now()),
 ('80900000-0000-4000-8000-000000000013','+12025550173',now()),
 ('80900000-0000-4000-8000-000000000014','+12025550174',now()),
 ('80900000-0000-4000-8000-000000000015','+12025550175',null);
insert into public.brands(id,brand_type,slug,name)
values ('80900000-0000-4000-8000-000000000001','BEAUTY_CENTER','ownership-fixture','Recovery fixture');
insert into public.brand_memberships(brand_id,user_id,member_role,status) values
 ('80900000-0000-4000-8000-000000000001','80900000-0000-4000-8000-000000000011','OWNER','ACTIVE'),
 ('80900000-0000-4000-8000-000000000001','80900000-0000-4000-8000-000000000012','MANAGER','REVOKED');
insert into public.admin_staff_memberships(user_id,staff_role,status)
select id,'TRUST_SAFETY','ACTIVE' from auth.users where id::text like '8090%' and phone_confirmed_at is not null;

create function pg_temp.recovery_context(actor uuid,scope text,level text default 'aal1') returns text
language sql as $$
  select set_config('beauty.command_context',jsonb_build_object(
    'principal_kind','authenticated','actor_id',actor,'scope',scope,'aal',level,
    'verified_mfa_time',case when level='aal2' then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') end,
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.recovery_envelope(scope text,p jsonb,target uuid default null,expected integer default null) returns jsonb
language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',expected,'payload',p);
$$;
create temp table recovery_draft as select pg_temp.recovery_envelope('brand.requestOwnershipRecovery',
  '{"brand_slug":"ownership-fixture","evidence_refs":[{"type":"BRAND_OWNERSHIP","reference":"Registry proof A"},
  {"type":"PREVIOUS_BRAND_CONTROL","reference":"Historic control proof B"}]}') req;

select pg_temp.recovery_context('80900000-0000-4000-8000-000000000015','brand.requestOwnershipRecovery');
select throws_ok($$select command.brand_request_ownership_recovery(req) from recovery_draft$$,
  'P0001','RECOVERY_VERIFIED_PHONE_REQUIRED','new account must verify its phone');
select pg_temp.recovery_context('80900000-0000-4000-8000-000000000012','brand.requestOwnershipRecovery');
select throws_ok($$select command.brand_request_ownership_recovery(pg_temp.recovery_envelope('brand.requestOwnershipRecovery',
  '{"brand_slug":"ownership-fixture","evidence_refs":[{"type":"BRAND_OWNERSHIP","reference":"Old phone only"}]}'))$$,
  'P0001','RECOVERY_EVIDENCE_CHECKLIST_REQUIRED','an old number or a single reference cannot start recovery');
create temp table recovery_submitted as select command.brand_request_ownership_recovery(req) result from recovery_draft;
create function pg_temp.recovery_id() returns uuid language sql
as $$ select (result->>'entity_id')::uuid from recovery_submitted $$;
select is((select result->>'state' from recovery_submitted),'SUBMITTED','a verified requester can file evidence');
select is((select command.brand_request_ownership_recovery(req) from recovery_draft),(select result from recovery_submitted),
  'submission retry preserves the original case');
select ok((select claimed_new_phone='+12025550172' from public.brand_ownership_recovery_requests where id=pg_temp.recovery_id()),
  'the verified phone is derived from Auth');

create function pg_temp.review_recovery(step text,expected integer default 1) returns jsonb
language sql as $$
  select pg_temp.recovery_envelope('admin.reviewRecovery',jsonb_build_object(
    'step',step,'decision','APPROVE','reason_code','EVIDENCE_VERIFIED'),pg_temp.recovery_id(),expected);
$$;
select pg_temp.recovery_context('80900000-0000-4000-8000-000000000013','admin.reviewRecovery');
select throws_ok($$select command.admin_review_recovery(pg_temp.review_recovery('FIRST'))$$,
  'P0001','MFA_REQUIRED','staff needs AAL2 to review');
select pg_temp.recovery_context('80900000-0000-4000-8000-000000000013','admin.reviewRecovery','aal2');
select throws_ok($$select command.admin_review_recovery(pg_temp.review_recovery('SECOND'))$$,
  'P0001','RECOVERY_FIRST_REVIEW_REQUIRED','approval cannot skip the first review');
select is(command.admin_review_recovery(pg_temp.review_recovery('FIRST'))->>'state','PENDING_SECOND_REVIEW',
  'first reviewer can only recommend a transfer');
select is((select user_id from public.brand_memberships where brand_id='80900000-0000-4000-8000-000000000001'
  and member_role='OWNER' and status='ACTIVE'),'80900000-0000-4000-8000-000000000011'::uuid,
  'first review does not change ownership');
select throws_ok($$select command.admin_review_recovery(pg_temp.review_recovery('SECOND',2))$$,
  'P0001','RECOVERY_REVIEWER_CONFLICT','one staff reviewer cannot approve twice');
select pg_temp.recovery_context('80900000-0000-4000-8000-000000000011','admin.reviewRecovery','aal2');
select throws_ok($$select command.admin_review_recovery(pg_temp.review_recovery('SECOND',2))$$,
  'P0001','RECOVERY_REVIEWER_CONFLICT','current owner cannot approve');
select pg_temp.recovery_context('80900000-0000-4000-8000-000000000012','admin.reviewRecovery','aal2');
select throws_ok($$select command.admin_review_recovery(pg_temp.review_recovery('SECOND',2))$$,
  'P0001','RECOVERY_REVIEWER_CONFLICT','requester cannot approve even with an admin grant');
select pg_temp.recovery_context('80900000-0000-4000-8000-000000000014','admin.reviewRecovery','aal2');
select throws_ok($$select command.admin_review_recovery(pg_temp.review_recovery('SECOND'))$$,
  'P0001','RECOVERY_VERSION_CHANGED','stale second review cannot transfer');
update auth.users set phone='+12025550180' where id='80900000-0000-4000-8000-000000000012';
select throws_ok($$select command.admin_review_recovery(pg_temp.review_recovery('SECOND',2))$$,
  'P0001','RECOVERY_PHONE_CHANGED','changed phone invalidates the approved evidence');
update auth.users set phone='+12025550172' where id='80900000-0000-4000-8000-000000000012';

create temp table second_review as select pg_temp.review_recovery('SECOND',2) req;
create temp table recovery_approved as select command.admin_review_recovery(req) result from second_review;
select is((select result->>'state' from recovery_approved),'APPROVED','distinct authorized staff can approve');
select is((select command.admin_review_recovery(req) from second_review),(select result from recovery_approved),
  'approval retry does not transfer or notify twice');
select ok(exists(select 1 from public.brand_memberships where brand_id='80900000-0000-4000-8000-000000000001'
  and user_id='80900000-0000-4000-8000-000000000012' and member_role='OWNER' and status='ACTIVE')
  and exists(select 1 from public.brand_memberships where brand_id='80900000-0000-4000-8000-000000000001'
    and user_id='80900000-0000-4000-8000-000000000011' and status='REVOKED'),
  'approval promotes the requester and revokes the former owner in one transaction');
select is((select count(*) from public.notifications where template_key='brand_ownership_recovery_completed'),2::bigint,
  'both parties are notified once');
select ok(not has_table_privilege('authenticated','public.brand_ownership_recovery_requests','SELECT'),
  'clients cannot read raw phone and evidence records');

set local role authenticated;
set local request.jwt.claim.sub='80900000-0000-4000-8000-000000000012';
select is((select status from public.v_my_brand_recovery_requests),'APPROVED','requester can read their current status');
set local request.jwt.claim.sub='80900000-0000-4000-8000-000000000011';
select is((select count(*) from public.v_my_brand_recovery_requests),0::bigint,'a former owner cannot read requester evidence or status');
set local request.jwt.claim.sub='80900000-0000-4000-8000-000000000014';
set local request.jwt.claims='{"sub":"80900000-0000-4000-8000-000000000014","role":"authenticated","aal":"aal2"}';
select is((select phone_last_two from public.v_admin_brand_recovery_requests),'72','recovery reviewer sees only the phone suffix');
reset role;
select * from finish();
rollback;
