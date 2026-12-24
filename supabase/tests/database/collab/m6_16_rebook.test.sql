begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions,public,pg_catalog;
set local beauty.seed_environment = 'local';
select no_plan();
grant execute on all functions in schema extensions to authenticated;
\ir ../../fixtures/m6_05_castings_http.sql
\ir ../../fixtures/m6_16_rebook_http.sql

create function pg_temp.person(who text) returns uuid language sql immutable as $$
  select case who when 'brand' then '60300000-0000-4000-8000-000000000001'::uuid
    when 'outside' then '60300000-0000-4000-8000-000000000002'::uuid
    when 'staff' then '60300000-0000-4000-8000-000000000003'::uuid
    when 'manager' then '60300000-0000-4000-8000-000000000004'::uuid
    when 'model' then '60500000-0000-4000-8000-000000000001'::uuid
    when 'other_model' then '60500000-0000-4000-8000-000000000002'::uuid end;
$$;
create function pg_temp.source(n integer) returns uuid language sql immutable as $$
  select ('61600000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid;
$$;
grant execute on function pg_temp.source(integer) to authenticated;
create function pg_temp.window(day_offset integer) returns jsonb language sql stable as $$
  select jsonb_build_object('starts_at',now()+make_interval(days=>day_offset),
    'ends_at',now()+make_interval(days=>day_offset)+interval '2 hours');
$$;
create function pg_temp.invoke(who text,scope text,target uuid,payload jsonb,saved jsonb default null)
returns jsonb language plpgsql as $$
declare
  v integer;
  fn text;
  answer jsonb;
  code text;
begin
  fn := case scope
    when 'retention.rebookCollaboration' then 'retention_rebook_collaboration'
    when 'casting.publish' then 'casting_publish'
    when 'admin.reviewCasting' then 'admin_review_casting'
    when 'collaboration.offerOrCounter' then 'collaboration_offer_or_counter'
    when 'collaboration.approveTerms' then 'collaboration_approve_terms'
    when 'collaboration.confirmAgreement' then 'collaboration_confirm_agreement' end;
  if scope in ('casting.publish','admin.reviewCasting') then
    select version into strict v from public.castings where id=target;
  else
    select version into strict v from public.collaboration_agreements where id=target;
  end if;
  perform set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
    'actor_id',pg_temp.person(who),'aal',case when who='staff' then 'aal2' else 'aal1' end,
    'verified_mfa_time',case when who='staff' then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') end,
    'scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true);
  execute format('select command.%I($1)',fn) into answer using coalesce(saved,jsonb_build_object(
    'command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),'aggregate_id',target,
    'expected_version',v,'payload',payload));
  return answer;
exception when sqlstate 'P0001' then
  get stacked diagnostics code=pg_exception_detail;
  return jsonb_build_object('error',jsonb_build_object('code',code,'message',sqlerrm));
end;
$$;
create function pg_temp.rebook(who text,n integer,day_offset integer) returns jsonb language sql as $$
  select pg_temp.invoke(who,'retention.rebookCollaboration',pg_temp.source(n),pg_temp.window(day_offset));
$$;

select ok(has_function_privilege('edge_command','command.retention_rebook_collaboration(jsonb)','execute')
  and not has_function_privilege('authenticated','command.retention_rebook_collaboration(jsonb)','execute')
  and not has_table_privilege('authenticated','public.rebook_source_links','insert'),
  'rebook RPC and source-link writes are restricted to server commands');
select is(pg_temp.rebook('outside',31,3)#>>'{error,code}','FORBIDDEN_SCOPE','another brand cannot use an unrelated agreement');
select is(pg_temp.rebook('other_model',31,3)#>>'{error,code}','FORBIDDEN_SCOPE','another model from the same session cannot rebook this agreement');
select is(pg_temp.rebook('manager',31,3)#>>'{error,code}','FORBIDDEN_SCOPE','manager needs branch-scoped casting permission');
insert into public.branches(id,brand_id,name,area_id) values
  (pg_temp.source(90),'60300000-0000-4000-8000-000000000011','Other same-brand branch','60300000-0000-4000-8000-000000000005');
insert into public.branch_permissions(membership_id,branch_id,permission)
select id,pg_temp.source(90),'COLLAB_CASTING_WRITE' from public.brand_memberships where user_id=pg_temp.person('manager');
select is(pg_temp.rebook('manager',31,3)#>>'{error,code}','FORBIDDEN_SCOPE','casting permission on a different branch is insufficient');
select is(pg_temp.rebook('brand',31,-1)#>>'{error,code}','VALIDATION_ERROR','a rebook needs a new future session window');
update public.collaboration_agreements set agreement_status='CANCELLED' where id=pg_temp.source(32);
select is(pg_temp.rebook('brand',32,3)#>>'{error,message}','REBOOK_SOURCE_NOT_CONFIRMED','cancelled participation cannot be used as a source');
update public.collaboration_agreements set agreement_status='CONFIRMED' where id=pg_temp.source(32);
update public.model_profiles set eligibility_state='PENDING_REVIEW' where user_id=pg_temp.person('model');
select is(pg_temp.rebook('brand',31,3)#>>'{error,code}','ELIGIBILITY_PENDING','rebook checks the current model eligibility');
update public.model_profiles set eligibility_state='ELIGIBLE' where user_id=pg_temp.person('model');
update public.brands set trust_status='RESTRICTED' where id='60300000-0000-4000-8000-000000000011';
select is(pg_temp.rebook('model',31,3)#>>'{error,code}','NOT_TRUSTED','model cannot initiate under a restricted brand');
update public.brands set trust_status='ACTIVE' where id='60300000-0000-4000-8000-000000000011';
insert into public.user_blocks(blocker_user_id,blocked_user_id) values(pg_temp.person('model'),pg_temp.person('brand'));
select is(pg_temp.rebook('model',31,3)#>>'{error,message}','REBOOK_PAIR_BLOCKED','a blocked model-initiated pair cannot rebook');
select is(pg_temp.rebook('brand',31,3)#>>'{error,message}','REBOOK_PAIR_BLOCKED','a blocked brand-initiated pair cannot rebook');
delete from public.user_blocks where blocker_user_id=pg_temp.person('model') and blocked_user_id=pg_temp.person('brand');

create temp table pending as select pg_temp.rebook('brand',31,3) body;
alter table pending add column detail jsonb generated always as ((body->>'next_action')::jsonb) stored;
select is((select body->>'state' from pending),'PENDING_REVIEW','first casting requires moderation review on a rebook');
select ok((select c.visibility='INVITE_ONLY' and c.model_slots=1 and c.casting_status='DRAFT'
  and s.session_status='SCHEDULED' and s.id<>pg_temp.source(21)
  from pending p join public.castings c on c.id=(p.detail->>'casting_id')::uuid
  join public.collaboration_sessions s on s.casting_id=c.id),'the new invite-only casting owns a different pre-created session');
select ok((select a.agreement_status='DRAFT' and a.confirmed_version_id is null and a.id<>pg_temp.source(31)
  and a.model_user_id=pg_temp.person('model') and app.origin='INVITED' and app.application_status='OFFERED'
  from pending p join public.collaboration_agreements a on a.id=(p.body->>'entity_id')::uuid
  join public.casting_applications app on app.id=a.application_id),'same parties get a fresh unconfirmed agreement and invitation');
select ok(not exists(select 1 from pending p join public.agreement_signatures s on s.agreement_version_id=(p.detail->>'agreement_version_id')::uuid)
  and (select count(*)=4 and not bool_or(r.allowed) from pending p join public.agreement_rights r
    on r.agreement_version_id=(p.detail->>'agreement_version_id')::uuid),'AT-52 no signature or granted right carries over');
select ok((select v.terms#>>'{compensation,amount}'='640'
  and (v.terms#>>'{compensation,due_at}')::timestamptz=s.ends_at+interval '2 days'
  and (v.terms#>>'{deliverables,0,due_at}')::timestamptz=s.ends_at+interval '3 days'
  and (v.terms#>>'{model_window,starts_at}')::timestamptz=s.starts_at
  from pending p join public.agreement_versions v on v.id=(p.detail->>'agreement_version_id')::uuid
  join public.collaboration_sessions s on s.id=(p.detail->>'session_id')::uuid),
  'the draft reuses nonbinding suggestions with newly based dates');
select ok(not exists(select 1 from pending p join public.session_resource_requirements r on r.session_id=(p.detail->>'session_id')::uuid)
  and not exists(select 1 from pending p join public.model_busy_slots b on b.agreement_id=(p.body->>'entity_id')::uuid)
  and not exists(select 1 from pending p join public.agreement_payment_summaries a on a.agreement_id=(p.body->>'entity_id')::uuid)
  and not exists(select 1 from pending p join public.collaboration_deliverables d on d.agreement_id=(p.body->>'entity_id')::uuid)
  and not exists(select 1 from pending p join public.phone_share_consents c on c.agreement_id=(p.body->>'entity_id')::uuid),
  'the draft inherits neither holds, resources, payments, delivered files, nor phone consent');
select ok((select e.payload='{"initiator_role":"BRAND"}'::jsonb from private.outbox_events e join pending p
  on e.aggregate_id=(p.body->>'entity_id')::uuid where e.event_type='rebook_collab_started'),'the start fact contains role only');
select set_config('beauty.test_rebook_application',(select detail->>'application_id' from pending),true);
select set_config('beauty.test_rebook_agreement',(select body->>'entity_id' from pending),true);
set local role authenticated;
set local request.jwt.claim.sub='60500000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_model_casting_applications
  where id=current_setting('beauty.test_rebook_application')::uuid),0::bigint,'pending moderation cannot expose the invitation');
reset role;
select is((select pg_temp.invoke('staff','admin.reviewCasting',(detail->>'casting_id')::uuid,
  '{"decision":"APPROVE","reason_code":"REBOOK_REVIEW","reason_text":"Synthetic approval"}')->>'state' from pending),
  'PUBLISHED','moderator approves through the standard casting review command');
select is((select s.id::text from public.collaboration_sessions s join pending p on s.casting_id=(p.detail->>'casting_id')::uuid),
  (select detail->>'session_id' from pending),'publication preserves the existing rebook session identifier');
set local role authenticated;
set local request.jwt.claim.sub='60500000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_model_casting_applications where id=current_setting('beauty.test_rebook_application')::uuid),
  1::bigint,'approved invitation reaches only the invited model');
select is((select count(*) from public.rebook_source_links where new_agreement_id=current_setting('beauty.test_rebook_agreement')::uuid),
  1::bigint,'the invited model sees their own approved source link');
set local request.jwt.claim.sub='60500000-0000-4000-8000-000000000002';
select is((select count(*) from public.rebook_source_links where new_agreement_id=current_setting('beauty.test_rebook_agreement')::uuid),
  0::bigint,'another model in the previous session cannot see the link');
reset role;

create temp table model_request as select jsonb_build_object('command','retention.rebookCollaboration',
  'aggregate_id',pg_temp.source(31),'expected_version',(select version from public.collaboration_agreements where id=pg_temp.source(31)),
  'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),'payload',pg_temp.window(5)) body;
create temp table model_rebook as select pg_temp.invoke('model','retention.rebookCollaboration',pg_temp.source(31),'{}',body) body
from model_request;
alter table model_rebook add column detail jsonb generated always as ((body->>'next_action')::jsonb) stored;
select is((select body->>'state' from model_rebook),'DRAFT','prior model can start a draft but cannot publish for a brand');
select is((select pg_temp.invoke('model','retention.rebookCollaboration',pg_temp.source(31),'{}',body) from model_request),
  (select body from model_rebook),'same request is idempotent and does not create a second new agreement');
select is(command._brand_daily_model_invites('60300000-0000-4000-8000-000000000011',
  (statement_timestamp() at time zone 'Africa/Cairo')::date::timestamp at time zone 'Africa/Cairo'),1::bigint,
  'a model-started unpublished draft does not consume the brand invitation quota');
select is((select pg_temp.invoke('model','casting.publish',(detail->>'casting_id')::uuid,'{}')#>>'{error,code}' from model_rebook),
  'FORBIDDEN_SCOPE','model cannot make the draft a live brand casting');
update public.app_config set value='1' where key='invites_per_brand_per_day_new';
select is((select pg_temp.invoke('brand','casting.publish',(detail->>'casting_id')::uuid,'{}')#>>'{error,message}' from model_rebook),
  'DAILY_MODEL_INVITE_LIMIT','rebook publication respects the same daily limit as direct invitations');
update public.app_config set value='30' where key='invites_per_brand_per_day_new';
select is((select pg_temp.invoke('brand','casting.publish',(detail->>'casting_id')::uuid,'{}')->>'state' from model_rebook),
  'PUBLISHED','authorized brand publishes the model-started draft through the existing command');
select throws_ok(format('insert into public.casting_applications(casting_id,model_user_id,origin) values (%L,%L,%L)',
  (select detail->>'casting_id' from model_rebook),pg_temp.person('other_model'),'INVITED'),'P0001',
  'REBOOK_INVITEE_FIXED','another invitee cannot be attached to a rebook casting');

select is((select pg_temp.invoke('brand','collaboration.confirmAgreement',(body->>'entity_id')::uuid,jsonb_build_object(
  'agreement_version_id',(select confirmed_version_id from public.collaboration_agreements where id=pg_temp.source(31))))#>>'{error,code}'
  from model_rebook),'TERMS_VERSION_CHANGED','old confirmation and signatures cannot confirm the new agreement');
select is((select pg_temp.invoke('model','collaboration.approveTerms',(body->>'entity_id')::uuid,jsonb_build_object(
  'agreement_version_id',detail->>'agreement_version_id'))#>>'{error,code}' from model_rebook),
  'FORBIDDEN_SCOPE','the new draft cannot be approved before the brand sends a signed offer');

create temp table new_offer as select pg_temp.invoke('brand','collaboration.offerOrCounter',(p.body->>'entity_id')::uuid,
  jsonb_build_object('terms',jsonb_set(v.terms,'{rights}',
    '[{"scope":"PORTFOLIO","allowed":true,"limits":{}}]'::jsonb))) body
from model_rebook p join public.agreement_versions v on v.id=(p.detail->>'agreement_version_id')::uuid;
select is((select body->>'state' from new_offer),'AWAITING_APPROVALS','brand sends a fresh offer with explicitly chosen rights');
select is((select pg_temp.invoke('model','collaboration.approveTerms',(body->>'entity_id')::uuid,jsonb_build_object(
  'agreement_version_id',detail->>'agreement_version_id'))#>>'{error,code}' from model_rebook),
  'TERMS_VERSION_CHANGED','an earlier draft version cannot be signed after the rights change');
select is((select pg_temp.invoke('model','collaboration.approveTerms',a.id,jsonb_build_object(
  'agreement_version_id',a.active_version_id))->>'state' from model_rebook p join public.collaboration_agreements a
  on a.id=(p.body->>'entity_id')::uuid),'AWAITING_VERIFICATION','the second fresh signature still applies the existing verification gate');
select is((select pg_temp.invoke('brand','collaboration.confirmAgreement',a.id,jsonb_build_object('agreement_version_id',a.active_version_id))
  #>>'{error,code}' from model_rebook p join public.collaboration_agreements a on a.id=(p.body->>'entity_id')::uuid),
  'CONFIRMATION_BLOCKED','no historical agreement replaces the verification gate');
insert into private.local_verification_subjects(user_id) values (pg_temp.person('model'));
insert into public.verification_checks(subject_user_id,purpose,method,provider,result,reference_media_version,
  provider_session_id,checked_at,expires_at)
select user_id,'FIRST_AGREEMENT','LIVENESS_FACE_MATCH','FAKE_LOCAL','PASSED',profile_photo_version,
  'm6-16-local-pass',clock_timestamp()-interval '1 hour',clock_timestamp()+interval '1 day'
from public.model_profiles where user_id=pg_temp.person('model');

insert into public.user_blocks(blocker_user_id,blocked_user_id) values(pg_temp.person('brand'),pg_temp.person('model'));
select is((select pg_temp.invoke('brand','collaboration.confirmAgreement',a.id,jsonb_build_object('agreement_version_id',a.active_version_id))
  #>>'{error,message}' from model_rebook p join public.collaboration_agreements a on a.id=(p.body->>'entity_id')::uuid),
  'REBOOK_PAIR_BLOCKED','a block after both signatures still prevents final confirmation');
select ok(not exists(select 1 from model_rebook p join public.model_busy_slots b on b.agreement_id=(p.body->>'entity_id')::uuid),
  'a confirmation failure rolls back the attempted busy slot');
delete from public.user_blocks where blocker_user_id=pg_temp.person('brand') and blocked_user_id=pg_temp.person('model');
select is((select pg_temp.invoke('brand','collaboration.confirmAgreement',a.id,jsonb_build_object('agreement_version_id',a.active_version_id))
  ->>'state' from model_rebook p join public.collaboration_agreements a on a.id=(p.body->>'entity_id')::uuid),
  'CONFIRMED','the normal M6-10 command confirms the new agreement after fresh approval and live verification');
select ok((select command._rights_allow_publish(array[a.confirmed_version_id],'PORTFOLIO')
  and not command._rights_allow_publish(array[a.confirmed_version_id],'PAID_ADVERTISING')
  from model_rebook p join public.collaboration_agreements a on a.id=(p.body->>'entity_id')::uuid),
  'only the specifically reapproved image rights become effective');
select ok((select count(*)=2 from model_rebook p join public.collaboration_agreements a on a.id=(p.body->>'entity_id')::uuid
  join public.agreement_signatures s on s.agreement_version_id=a.confirmed_version_id),
  'confirmation owns two signatures on the new version only');
select ok(not exists (select 1 from private.outbox_events where event_type='rebook_collab_confirmed'),
  'confirmation facts exclude locally verified test accounts');

update public.profiles set is_test=true where user_id=pg_temp.person('other_model');
create temp table test_rebook as select pg_temp.rebook('brand',32,7) body;
select is((select body->>'state' from test_rebook),'INVITED','a later authorized rebook is directly invited when review is already satisfied');
select ok(not exists (select 1 from test_rebook p join private.outbox_events e on e.aggregate_id=(p.body->>'entity_id')::uuid
  where e.event_type='rebook_collab_started'),'test-account flags also suppress start facts');
select ok(command._rights_allow_publish(array[(select confirmed_version_id from public.collaboration_agreements
  where id=pg_temp.source(31))],'PAID_ADVERTISING'),'the source agreement and its historic grants remain intact');

select * from finish();
rollback;
