begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select plan(22);

select has_table('public', 'benefit_bundles', 'benefit bundles are installed');
\ir ../../../seed/plans.sql

insert into auth.users(id, raw_user_meta_data) values
 ('20900000-0000-4000-8000-000000000001','{}'),
 ('20900000-0000-4000-8000-000000000002','{}'),
 ('20900000-0000-4000-8000-000000000003','{}');
insert into public.brands(id,brand_type,name,slug) values
 ('20900000-0000-4000-8000-000000000010','BEAUTY_CENTER','Test Studio','entitlement-test');
insert into public.brand_memberships(brand_id,user_id,member_role,status) values
 ('20900000-0000-4000-8000-000000000010','20900000-0000-4000-8000-000000000001','OWNER','ACTIVE'),
 ('20900000-0000-4000-8000-000000000010','20900000-0000-4000-8000-000000000002','MANAGER','ACTIVE');

select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-04-01Z')->>'source', 'FREE_BASE', 'free baseline applies without a subscription');
select is(command._effective_entitlement('20900000-0000-4000-8000-000000000010')->'limits'->>'portfolio_published_max', '12', 'free portfolio quota follows the approved bundle');
select is((select status::text from public.benefit_bundles where code='PRO'), 'DRAFT', 'OD-11 keeps Pro draft');

select throws_ok($$insert into public.promotion_grants(target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,reason,source,issued_by,idempotency_key)
 select 'BRAND','20900000-0000-4000-8000-000000000010',id,version,'2026-04-01Z','2026-05-01Z','Fixture','MANUAL_ADMIN','20900000-0000-4000-8000-000000000001',gen_random_uuid() from public.benefit_bundles where code='PRO'$$,
 'P0001','BENEFIT_BUNDLE_NOT_APPROVED','AT-46 draft bundle cannot be issued as an active grant');

insert into public.benefit_bundles(id,code,version,status,limits,approved_at)
values ('20900000-0000-4000-8000-000000000021','FIXTURE',1,'APPROVED',
 '{"portfolio_published_max":20,"branches_max":4,"managers_max":3,"castings_published_per_month":5,"insights_level":"EXTENDED_90D"}', now());
insert into public.subscription_states (brand_id,plan_id,state,trial_started_at,trial_expires_at)
select '20900000-0000-4000-8000-000000000010',id,'TRIAL_ACTIVE','2026-04-01Z','2026-06-01Z'
from public.pricing_plans where code='PROFESSIONAL_PRO';
select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-04-02Z')->>'source','FREE_BASE','trial cannot resolve through a draft bundle');
update public.plan_entitlements set benefit_bundle_id='20900000-0000-4000-8000-000000000021'
where plan_id=(select id from public.pricing_plans where code='PROFESSIONAL_PRO');
select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-04-02Z')->>'source','TRIAL','approved active trial precedes free');

insert into public.promotion_grants(target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,reason,source,issued_by,idempotency_key)
values ('BRAND','20900000-0000-4000-8000-000000000010','20900000-0000-4000-8000-000000000021',1,'2026-04-03Z','2026-05-01Z','Fixture','MANUAL_ADMIN','20900000-0000-4000-8000-000000000001',gen_random_uuid());
select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-04-02Z')->>'source','TRIAL','scheduled grant does not override trial early');
select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-04-03Z')->>'source','PROMOTIONAL_GRANT','AT-43 in-window grant takes precedence over trial');
select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-05-01Z')->>'source','TRIAL','grant end is exclusive even with stale ACTIVE status');
select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-06-01Z')->>'source','FREE_BASE','AT-46 expired trial and grant fall back to FREE without a job');

select throws_ok($$insert into public.promotion_grants(target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,reason,source,issued_by,idempotency_key)
 values ('BRAND','20900000-0000-4000-8000-000000000010','20900000-0000-4000-8000-000000000021',1,'2026-04-09Z','2026-05-09Z','Overlap','MANUAL_ADMIN','20900000-0000-4000-8000-000000000001',gen_random_uuid())$$,
 '23P01',null,'overlapping ACTIVE grants are rejected');
select throws_ok($$update public.subscription_states set state='PAID_ACTIVE',paid_verified_until='2026-06-03Z'$$,
 'P0001','COMMAND_FEATURE_DISABLED','AT-62 paid subscription writes are blocked while billing is off');
select throws_ok($$insert into public.feature_flags (key,environment,enabled,stage)
 values ('PAID_SUBSCRIPTIONS','dev',true,'BILLING_GATED')$$,'23514',null,'AT-62 the V1 flag constraint keeps billing unavailable');
update public.benefit_bundles set status='RETIRED' where code='FIXTURE';
select is(command._effective_entitlement_at('20900000-0000-4000-8000-000000000010','2026-04-03Z')->>'source',
 'PROMOTIONAL_GRANT','retiring a bundle preserves a previously granted entitlement through its expiry');
select throws_ok($$update public.benefit_bundles set limits=limits || '{"branches_max":99}'::jsonb where code='FREE'$$,
 'P0001','BENEFIT_BUNDLE_IMMUTABLE','approved benefit versions cannot be changed in place');
select lives_ok($$select command._check_quota('20900000-0000-4000-8000-000000000010','branches_max',0)$$,'a new branch fits under the active quota');
select throws_ok($$select command._check_quota('20900000-0000-4000-8000-000000000010','branches_max',99)$$,
 'P0001','QUOTA_EXCEEDED','AT-43 server rejects a new action at quota');

select ok(not has_function_privilege('authenticated','command._effective_entitlement_at(uuid,timestamptz)','execute'),'client cannot supply arbitrary brand or entitlement time to the SQL resolver');
create function pg_temp.entitlement_read(p_actor uuid) returns text language plpgsql as $$
declare amount text;
begin
  perform set_config('request.jwt.claim.sub',p_actor::text,true);
  set local role authenticated;
  select count(*)::text into amount from public.v_my_brand_entitlement;
  reset role;
  return amount;
end;
$$;
select is(pg_temp.entitlement_read('20900000-0000-4000-8000-000000000001'),'1','owner reads the effective brand entitlement');
select is(pg_temp.entitlement_read('20900000-0000-4000-8000-000000000002'),'1','manager reads the effective brand entitlement');
select is(pg_temp.entitlement_read('20900000-0000-4000-8000-000000000003'),'0','unrelated user cannot read internal brand usage');

select * from finish();
rollback;
