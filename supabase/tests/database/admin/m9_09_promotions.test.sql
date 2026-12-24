begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant usage on schema extensions to authenticated;
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m9_09_promotions_http.sql

create function pg_temp.ctx(actor uuid,scope text) returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',actor,'scope',scope,
    'aal','aal2','verified_mfa_time',to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.req(cmd text,target uuid,v integer,p jsonb) returns jsonb language sql as $$
  select jsonb_build_object('command',cmd,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',v,'payload',p);
$$;
create function pg_temp.iso(t timestamptz) returns text language sql as $$
  select to_char(t at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"');
$$;
create function pg_temp.promo(starts timestamptz,expires timestamptz,claim uuid default null,
  brand uuid default '90900000-0000-4000-8000-000000000010') returns jsonb language sql as $$
  select pg_temp.req('admin.grantPromo',brand,null,jsonb_strip_nulls(jsonb_build_object(
    'benefit_bundle_id','90900000-0000-4000-8000-000000000020','bundle_version',2,'starts_at',pg_temp.iso(starts),
    'expires_at',pg_temp.iso(expires),'reason_text','Pilot approval','invite_claim_id',claim)));
$$;
create function pg_temp.job_ctx() returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job','job','jobs.dispatch',
    'scope','jobs.dispatch','transaction_id',pg_current_xact_id()::text)::text,true);
$$;

select pg_temp.ctx('90900000-0000-4000-8000-000000000003','admin.grantPromo');
select throws_ok($$select command.admin_grant_promo(pg_temp.promo(now(),now()+interval '30 days'))$$,'P0001',
  'ADMIN_PERMISSION_REQUIRED','moderation authority cannot grant Pro');
select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.grantPromo');
select throws_ok($$select command.admin_grant_promo(pg_temp.promo(now(),now()+interval '30 days',null,'90900000-0000-4000-8000-000000000011'))$$,
  'P0001','SELF_GRANT_FORBIDDEN','owner cannot grant Pro to their own brand');
select throws_ok($$select command.admin_grant_promo(pg_temp.promo(now(),now()+interval '30 days',null,'90900000-0000-4000-8000-000000000002'))$$,
  'P0001','PROMO_BRAND_NOT_ELIGIBLE','a user account is not a Pro brand target');
select throws_ok($$select command.admin_grant_promo(jsonb_set(jsonb_set(pg_temp.promo(now(),now()+interval '30 days'),
  '{payload,benefit_bundle_id}',to_jsonb((select id from public.benefit_bundles where code='PRO' and version=1))),
  '{payload,bundle_version}','1'))$$,'P0001','BENEFIT_BUNDLE_NOT_APPROVED','no grant can use seeded draft Pro');

select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.issueFounderInvite');
create temp table invite as select command.admin_issue_founder_invite(pg_temp.req('admin.issueFounderInvite',null,null,
  '{"seat_limit":1,"expires_at":"2100-01-01T00:00:00Z","target_role":"BEAUTY_CENTER","campaign_id":"90900000-0000-4000-8000-000000000030"}')) result;
select pg_temp.ctx('90900000-0000-4000-8000-000000000002','founder.claimInvite');
create temp table claim as select command.founder_claim_invite(pg_temp.req('founder.claimInvite',null,null,
  jsonb_build_object('code',(result->>'next_action')::jsonb->>'code','target_role','BEAUTY_CENTER'))) result from invite;
select is((select result->>'state' from claim),'ACTIVATED','M9-08 links the activated founder claim to the existing brand');
select is((select count(*) from public.promotion_grants),0::bigint,'claiming does not create a grant');

select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.grantPromo');
create temp table main_grant as
select x.req,command.admin_grant_promo(x.req) result from (
  select pg_temp.promo(now()-interval '1 day',now()+interval '10 days',(select (result->>'entity_id')::uuid from claim)) req
) x;
grant select on main_grant to authenticated;
select is((select result->>'state' from main_grant),'ACTIVE','owner issues approved Pro grant');
select is((select command.admin_grant_promo(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from main_grant),
  (select result from main_grant),'grant replay is idempotent');
select ok(exists(select 1 from public.promotion_grants g join public.campaign_attributions a
  on a.claim_id=g.invite_claim_id and a.event='GRANTED' where g.source='FOUNDER_INVITE'
    and g.id=(select (result->>'entity_id')::uuid from main_grant)),
  'grant keeps the founder origin and creates campaign attribution');
select is(command._effective_entitlement_at('90900000-0000-4000-8000-000000000010',now())->>'source',
  'PROMOTIONAL_GRANT','approved grant supplies existing effective entitlement');
select is((select state::text from public.subscription_states where brand_id='90900000-0000-4000-8000-000000000010'),
  'FREE','promotional issuance leaves the subscription state free');
select throws_ok($$select command.admin_grant_promo(pg_temp.promo(now(),now()+interval '30 days'))$$,
  'P0001','GRANT_OVERLAP','overlapping issue is rejected by the exclusion constraint');
create temp table adjacent as select command.admin_grant_promo(pg_temp.promo(now()+interval '10 days',now()+interval '20 days')) result;
select is((select result->>'state' from adjacent),'ACTIVE','half-open periods allow adjacent grants');

set local role authenticated;
set local request.jwt.claim.sub='90900000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90900000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select is((select effective_status from public.v_admin_promotion_grants where id=(select (result->>'entity_id')::uuid from main_grant)),
  'EXPIRING_SOON','ledger derives expiring-soon status');
select is(public.admin_promo_grant_preview('90900000-0000-4000-8000-000000000010','90900000-0000-4000-8000-000000000020',
  2,now(),now()+interval '3 days')->>'overlap','true','preview discloses overlaps before confirmation');
set local request.jwt.claim.sub='90900000-0000-4000-8000-000000000003';
set local request.jwt.claims='{"sub":"90900000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2"}';
select is((select count(*) from public.v_admin_promotion_grants),0::bigint,'moderation authority cannot read promo ledger');
reset role;

select pg_temp.job_ctx();
select is(command.sweep_expirations()->>'grant_reminders','1','existing expiry job queues the 14-day reminder');
select is(command.sweep_expirations()->>'grant_reminders','0','same deadline and lead are deduplicated');
select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.extendPromo');
select throws_ok($$select command.admin_extend_or_revoke_promo(pg_temp.req('admin.extendPromo',
  (select (result->>'entity_id')::uuid from main_grant),1,jsonb_build_object('expires_at',pg_temp.iso(now()+interval '15 days'),'reason_text','Overlap extension')))$$,
  'P0001','GRANT_OVERLAP','extension cannot run into an adjacent grant');
select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.revokePromo');
select is(command.admin_extend_or_revoke_promo(pg_temp.req('admin.revokePromo',(select (result->>'entity_id')::uuid from adjacent),1,
  '{"reason_text":"Remove future grant"}'))->>'state','REVOKED','future grant can be revoked');
select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.extendPromo');
select is(command.admin_extend_or_revoke_promo(pg_temp.req('admin.extendPromo',(select (result->>'entity_id')::uuid from main_grant),1,
  jsonb_build_object('expires_at',pg_temp.iso(now()+interval '30 days'),'reason_text','Extend pilot')))->>'version','2',
  'owner can extend once the overlapping grant is revoked');
select pg_temp.job_ctx();
create temp table old_events as select value as event from jsonb_array_elements(command.claim_outbox_batch());
select ok(command.deliver_outbox_event((event->>'id')::uuid,(event->>'claim_token')::uuid,false),
  'stale queued reminder can be acknowledged') from old_events where event->>'event_type'='grant.expiry_reminder';
select is((select count(*) from public.notifications where category='GRANT_OPERATIONAL'),0::bigint,
  'old deadline does not produce a reminder after extension');

select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.revokePromo');
select is(command.admin_extend_or_revoke_promo(pg_temp.req('admin.revokePromo',(select (result->>'entity_id')::uuid from main_grant),2,
  '{"reason_text":"Close pilot"}'))->>'state','REVOKED','owner revokes current grant');
select is(command._effective_entitlement_at('90900000-0000-4000-8000-000000000010',now())->>'source',
  'FREE_BASE','revocation falls back to Free entitlement immediately');
set local role authenticated;
set local request.jwt.claim.sub='90900000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90900000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select is(jsonb_array_length(public.admin_promo_grant_detail((select (result->>'entity_id')::uuid from main_grant))->'history'),
  3,'grant detail includes issue, extension and revocation in append-only audit');
reset role;

select pg_temp.ctx('90900000-0000-4000-8000-000000000001','admin.grantPromo');
select throws_ok($$select command.admin_grant_promo(pg_temp.promo(now(),now()+interval '2 days',(select (result->>'entity_id')::uuid from claim)))$$,
  'P0001','FOUNDER_CLAIM_ALREADY_GRANTED','same founder claim cannot issue a second founder grant');
create temp table imminent as select command.admin_grant_promo(pg_temp.promo(now()-interval '1 minute',now()+interval '2 days')) result;
select pg_temp.job_ctx();
select is(command.sweep_expirations()->>'grant_reminders','2','current expiry can queue both configured leads');
create temp table current_events as select value as event from jsonb_array_elements(command.claim_outbox_batch());
select ok(command.deliver_outbox_event((event->>'id')::uuid,(event->>'claim_token')::uuid,false),
  'worker can deliver the current queued reminder') from current_events where event->>'event_type'='grant.expiry_reminder';
select is((select array_agg(template_key order by template_key) from public.notifications
  where category='GRANT_OPERATIONAL' and user_id='90900000-0000-4000-8000-000000000002'),
  array['grant_expiry_reminder_14_days','grant_expiry_reminder_3_days'],'only the current brand owner gets both notices');
select is(command._effective_entitlement_at('90900000-0000-4000-8000-000000000010',now()+interval '2 days')->>'source',
  'FREE_BASE','benefits expire at the exclusive end of the grant window');
select * from finish();
rollback;
