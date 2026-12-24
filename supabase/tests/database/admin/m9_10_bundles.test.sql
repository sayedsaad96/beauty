begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant usage on schema extensions to authenticated;
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m9_09_promotions_http.sql

create function pg_temp.iso(p_at timestamptz) returns text language sql as $$
  select to_char(p_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"');
$$;
create function pg_temp.ctx(p_scope text,p_actor uuid default '90900000-0000-4000-8000-000000000001',
  p_delay interval default interval '0') returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',p_actor,
    'scope',p_scope,'aal','aal2','verified_mfa_time',pg_temp.iso(clock_timestamp()-p_delay),
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.req(p_cmd text,p_target uuid,p_revision integer,p_payload jsonb) returns jsonb language sql as $$
  select jsonb_build_object('command',p_cmd,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',p_target,'expected_version',p_revision,'payload',p_payload);
$$;
create function pg_temp.draft_request(p_id uuid,p_revision integer,p_branches integer) returns jsonb language sql as $$
  select pg_temp.req('admin.upsertBenefitBundleDraft',p_id,p_revision,jsonb_build_object('code','PRO',
    'limits',jsonb_build_object('branches_max',p_branches,'managers_max',2,'portfolio_published_max',20,
      'castings_published_per_month',5,'insights_level','EXTENDED_90D'),'reason_text','Prepare synthetic Pro limits'));
$$;
create function pg_temp.approve_request(p_id uuid,p_revision integer,p_ref text,p_map boolean) returns jsonb language sql as $$
  select pg_temp.req('admin.approveBenefitBundle',p_id,p_revision,jsonb_strip_nulls(jsonb_build_object(
    'approval_ref',p_ref,'apply_to_plan',p_map,'reason_text','Review synthetic approval evidence')));
$$;
create function pg_temp.grant_request(p_id uuid,p_version integer) returns jsonb language sql as $$
  select pg_temp.req('admin.grantPromo','90900000-0000-4000-8000-000000000010',null,jsonb_build_object(
    'benefit_bundle_id',p_id,'bundle_version',p_version,'starts_at',pg_temp.iso(now()-interval '5 seconds'),
    'expires_at',pg_temp.iso(now()+interval '10 days'),'reason_text','Synthetic Pro grant'));
$$;

select ok(not has_function_privilege('authenticated','command.admin_approve_benefit_bundle(jsonb)','EXECUTE')
  and not has_function_privilege('service_role','command.admin_approve_benefit_bundle(jsonb)','EXECUTE'),
  'approval can only run through the dedicated Edge role');
select ok(not has_table_privilege('authenticated','private.benefit_bundle_od11_approvals','INSERT')
  and not has_table_privilege('edge_command','private.benefit_bundle_od11_approvals','INSERT'),
  'application users and the command role cannot record OD-11 evidence');
select ok(not has_table_privilege('anon','public.v_admin_benefit_bundles','SELECT'),'anonymous users cannot list private drafts');
select pg_temp.ctx('admin.upsertBenefitBundleDraft','90900000-0000-4000-8000-000000000003');
select throws_ok($$select command.admin_upsert_benefit_bundle_draft(pg_temp.draft_request(null,null,1))$$,
  'P0001','ADMIN_PERMISSION_REQUIRED','a moderator cannot manage bundles');
select pg_temp.ctx('admin.upsertBenefitBundleDraft',p_delay=>interval '6 minutes');
select throws_ok($$select command.admin_upsert_benefit_bundle_draft(pg_temp.draft_request(null,null,1))$$,
  'P0001','RECENT_MFA_REQUIRED','stale MFA prevents draft mutation');
select pg_temp.ctx('admin.upsertBenefitBundleDraft');
select throws_ok($$select command.admin_upsert_benefit_bundle_draft(
  jsonb_set(pg_temp.draft_request(null,null,1),'{payload,limits,trial_days}','30'))$$,
  'P0001','INVALID_BENEFIT_BUNDLE_REQUEST','only predefined keys are accepted');

create temp table draft as select (response->>'entity_id')::uuid id,response
from (select command.admin_upsert_benefit_bundle_draft(pg_temp.draft_request(null,null,1)) response) created;
grant select on draft to authenticated;
select is((select b.version from public.benefit_bundles b join draft d using(id)),3,'draft uses the next bundle version');
select pg_temp.ctx('admin.grantPromo');
select throws_ok($$select command.admin_grant_promo(pg_temp.grant_request((select id from draft),3))$$,
  'P0001','BENEFIT_BUNDLE_NOT_APPROVED','M9-09 rejects issuing against the draft');
select pg_temp.ctx('admin.approveBenefitBundle');
select throws_ok($$select command.admin_approve_benefit_bundle(pg_temp.approve_request((select id from draft),1,null,true))$$,
  'P0001','OD11_APPROVAL_REQUIRED','Pro approval requires a recorded decision');
insert into private.benefit_bundle_od11_approvals(bundle_id,limits,approval_ref,decision_date,decided_by)
select b.id,b.limits,'OD11-LOCAL',current_date-1,'Synthetic Owner' from public.benefit_bundles b join draft d using(id);

select pg_temp.ctx('admin.upsertBenefitBundleDraft');
select is(command.admin_upsert_benefit_bundle_draft(pg_temp.draft_request((select id from draft),1,0))->>'version',
  '2','editing the draft increments the revision, not its bundle version');
select throws_ok($$select command.admin_upsert_benefit_bundle_draft(pg_temp.draft_request((select id from draft),1,2))$$,
  'P0001','VERSION_CONFLICT','an older draft editor cannot overwrite the new revision');
select pg_temp.ctx('admin.approveBenefitBundle');
select throws_ok($$select command.admin_approve_benefit_bundle(pg_temp.approve_request((select id from draft),2,'OD11-LOCAL',true))$$,
  'P0001','OD11_APPROVAL_REQUIRED','the recorded decision does not cover edited limits');
update private.benefit_bundle_od11_approvals a set limits=b.limits
from public.benefit_bundles b where b.id=a.bundle_id and b.id=(select id from draft);
select throws_ok($$select command.admin_approve_benefit_bundle(pg_temp.approve_request((select id from draft),2,'WRONG',true))$$,
  'P0001','OD11_APPROVAL_REQUIRED','approval reference must match the recorded decision');

insert into public.branches(brand_id,name) values ('90900000-0000-4000-8000-000000000010','Synthetic branch');
set local role authenticated;
set local request.jwt.claim.sub='90900000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90900000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select is((select public.admin_benefit_bundle_impact(id)->>'brands_above_any_limit' from draft),
  '1','the preview counts a brand that already exceeds the proposed branch quota');
select is((select public.admin_benefit_bundle_impact(id)#>>'{over_limit_counts,branches_max}' from draft),
  '1','the preview reports the affected quota');
select is((select bundle_status::text from public.v_admin_pricing_plans where code='PROFESSIONAL_PRO'),
  'DRAFT','the admin can see the currently mapped draft before approval');
set local request.jwt.claim.sub='90900000-0000-4000-8000-000000000003';
set local request.jwt.claims='{"sub":"90900000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2"}';
select is((select count(*) from public.v_admin_benefit_bundles),0::bigint,'moderators cannot list admin bundles');
select is((select public.admin_benefit_bundle_impact(id) from draft),null::jsonb,'moderators cannot preview impact');
reset role;

select pg_temp.ctx('admin.approveBenefitBundle');
select is(command.admin_approve_benefit_bundle(pg_temp.approve_request((select id from draft),2,'OD11-LOCAL',true))->>'state',
  'APPROVED','the Owner approves the exact recorded limits');
select is((select e.benefit_bundle_id from public.plan_entitlements e join public.pricing_plans p on p.id=e.plan_id
  where p.code='PROFESSIONAL_PRO'),(select id from draft),'approval maps the intended Pro version');
select is((select a.after->>'approval_ref' from public.audit_events a
  where a.action_code='admin.approveBenefitBundle' and a.target_id=(select id from draft)),
  'OD11-LOCAL','approval reference is stored in the audit event');
select pg_temp.ctx('admin.upsertBenefitBundleDraft');
select throws_ok($$select command.admin_upsert_benefit_bundle_draft(pg_temp.draft_request((select id from draft),3,4))$$,
  'P0001','BENEFIT_BUNDLE_IMMUTABLE','an approved version cannot be edited');
select pg_temp.ctx('admin.retireBenefitBundle');
select throws_ok($$select command.admin_retire_benefit_bundle(pg_temp.req('admin.retireBenefitBundle',
  (select id from draft),3,'{"reason_text":"Retire mapped version"}'))$$,
  'P0001','BENEFIT_BUNDLE_MAPPED','a mapped version cannot retire without replacement');

select pg_temp.ctx('admin.grantPromo');
select is(command.admin_grant_promo(pg_temp.grant_request((select id from draft),3))->>'state','ACTIVE',
  'M9-09 accepts the approved version');
select pg_temp.ctx('admin.upsertBenefitBundleDraft');
create temp table replacement as select (command.admin_upsert_benefit_bundle_draft(pg_temp.draft_request(null,null,9))->>'entity_id')::uuid id;
insert into private.benefit_bundle_od11_approvals(bundle_id,limits,approval_ref,decision_date,decided_by)
select b.id,b.limits,'OD11-LOCAL-2',current_date-1,'Synthetic Owner' from public.benefit_bundles b join replacement r using(id);
select pg_temp.ctx('admin.approveBenefitBundle');
select is(command.admin_approve_benefit_bundle(pg_temp.approve_request((select id from replacement),1,'OD11-LOCAL-2',true))->>'state',
  'APPROVED','a new immutable version can replace the mapped bundle');
select pg_temp.ctx('admin.retireBenefitBundle');
select is(command.admin_retire_benefit_bundle(pg_temp.req('admin.retireBenefitBundle',
  (select id from draft),3,'{"reason_text":"Retire superseded version"}'))->>'state',
  'RETIRED','the superseded version can retire');
select pg_temp.ctx('admin.grantPromo');
select throws_ok($$select command.admin_grant_promo(pg_temp.grant_request((select id from draft),3))$$,
  'P0001','BENEFIT_BUNDLE_NOT_APPROVED','M9-09 rejects new grants against a retired version');
select is(command._effective_entitlement_at('90900000-0000-4000-8000-000000000010',now())#>>'{limits,branches_max}',
  '0','the current grant keeps the original limits after replacement and retirement');
select is(command._effective_entitlement_at('90900000-0000-4000-8000-000000000010',now()+interval '11 days')->>'source',
  'FREE_BASE','expiry still falls back to Free');
select is((select count(*) from public.branches where brand_id='90900000-0000-4000-8000-000000000010'),1::bigint,
  'preview, approval and expiry preserve existing branch records');
select ok(not command._flag_enabled('PAID_SUBSCRIPTIONS'),'bundle approval does not enable billing');
select * from finish();
rollback;
