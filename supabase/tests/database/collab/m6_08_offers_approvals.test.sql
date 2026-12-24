begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m6_05_castings_http.sql

update auth.users set phone = '+201012345671', phone_confirmed_at = now()
where id = '60500000-0000-4000-8000-000000000001';

create function pg_temp.actor_context(actor uuid, scope text)
returns text language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub',actor::text,true);
  return set_config('beauty.command_context',jsonb_build_object(
    'principal_kind','authenticated','actor_id',actor,'aal','aal1','scope',scope,
    'transaction_id',pg_current_xact_id()::text)::text,true);
end;
$$;
create function pg_temp.request(scope text, agreement uuid, agreement_version integer, payload jsonb)
returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),
    'idempotency_key',gen_random_uuid(),'aggregate_id',agreement,
    'expected_version',agreement_version,'payload',payload);
$$;
create function pg_temp.terms(kind text default 'PAID', delivery boolean default true)
returns jsonb language sql stable as $$
  select jsonb_build_object(
    'model_window',jsonb_build_object('starts_at',s.starts_at,'ends_at',s.ends_at),
    'venue',jsonb_build_object('type','STUDIO','name','Local studio','address_text','Local address'),
    'compensation',jsonb_build_object('type',kind,'payer','BRAND','payee','MODEL',
      'amount',case when kind='PAID' then 500 else null end,
      'currency',case when kind='PAID' then 'EGP' else null end,
      'due_at',case when kind='PAID' then s.ends_at else null end),
    'deliverables',case when delivery then jsonb_build_array(jsonb_build_object(
      'type','PHOTO','quantity',1,'owed_by','BRAND','due_at',s.ends_at)) else '[]'::jsonb end,
    'responsibilities',jsonb_build_object('brand',jsonb_build_array('Provide studio'),
      'model',jsonb_build_array('Attend on time')),
    'rights',jsonb_build_array(jsonb_build_object('scope','PORTFOLIO','allowed',true,'limits','{}'::jsonb)))
  from public.collaboration_sessions s where s.id='60800000-0000-4000-8000-000000000001';
$$;

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
values ('60800000-0000-4000-8000-000000000010','60300000-0000-4000-8000-000000000011',
  '60300000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000001',
  'Offer fixture','Synthetic','EDITORIAL','STUDIO','Local studio','Local address',
  '60300000-0000-4000-8000-000000000005',now()+interval '2 days',now()+interval '2 days 2 hours',
  2,'PAID','Fixed','INVITE_ONLY','PUBLISHED',now());
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select '60800000-0000-4000-8000-000000000001',id,brand_id,branch_id,starts_at,ends_at
from public.castings where id='60800000-0000-4000-8000-000000000010';
insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status) values
  ('60800000-0000-4000-8000-000000000011','60800000-0000-4000-8000-000000000010',
    '60500000-0000-4000-8000-000000000001','INVITED','OFFERED'),
  ('60800000-0000-4000-8000-000000000012','60800000-0000-4000-8000-000000000010',
    '60500000-0000-4000-8000-000000000002','INVITED','OFFERED');
insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id) values
  ('60800000-0000-4000-8000-000000000021','60800000-0000-4000-8000-000000000001',
    '60800000-0000-4000-8000-000000000010','60800000-0000-4000-8000-000000000011',
    '60500000-0000-4000-8000-000000000001','60300000-0000-4000-8000-000000000011'),
  ('60800000-0000-4000-8000-000000000022','60800000-0000-4000-8000-000000000001',
    '60800000-0000-4000-8000-000000000010','60800000-0000-4000-8000-000000000012',
    '60500000-0000-4000-8000-000000000002','60300000-0000-4000-8000-000000000011');

select pg_temp.actor_context('60300000-0000-4000-8000-000000000001','collaboration.offerOrCounter');
create temp table offer as select command.collaboration_offer_or_counter(pg_temp.request(
  'collaboration.offerOrCounter','60800000-0000-4000-8000-000000000021',1,
  jsonb_build_object('terms',pg_temp.terms()))) result;
select is((select result->>'state' from offer),'AWAITING_APPROVALS','authorized verified signer sends the offered version');
select is((select count(*) from public.agreement_versions where agreement_id='60800000-0000-4000-8000-000000000021'),1::bigint,
  'first offer writes one immutable version');
select is((select allowed from public.agreement_rights r join public.agreement_versions v on v.id=r.agreement_version_id
  where v.agreement_id='60800000-0000-4000-8000-000000000021' and scope='PAID_ADVERTISING'),false,
  'AT-08 paid advertising defaults to denied');
select is((select allowed from public.agreement_rights r join public.agreement_versions v on v.id=r.agreement_version_id
  where v.agreement_id='60800000-0000-4000-8000-000000000021' and scope='OTHER_COMMERCIAL'),false,
  'AT-08 other commercial use defaults to denied');

select pg_temp.actor_context('60500000-0000-4000-8000-000000000001','collaboration.offerOrCounter');
create temp table counter as select command.collaboration_offer_or_counter(pg_temp.request(
  'collaboration.offerOrCounter','60800000-0000-4000-8000-000000000021',3,
  jsonb_build_object('terms',pg_temp.terms()))) result;
select is((select result->>'state' from counter),'AWAITING_APPROVALS','model counter creates a fresh awaiting version');
select is((select count(*) from public.agreement_versions where agreement_id='60800000-0000-4000-8000-000000000021'),2::bigint,
  'counter creates a second immutable version on the same agreement');
select is((select count(*) from public.agreement_signatures where agreement_version_id=(select active_version_id from public.collaboration_agreements where id='60800000-0000-4000-8000-000000000021')),
  1::bigint,'counter signatures do not carry over to the new version');
select pg_temp.actor_context('60300000-0000-4000-8000-000000000001','collaboration.approveTerms');
select throws_ok($$select command.collaboration_approve_terms(pg_temp.request(
  'collaboration.approveTerms','60800000-0000-4000-8000-000000000021',3,
  jsonb_build_object('agreement_version_id',(select id from public.agreement_versions where agreement_id='60800000-0000-4000-8000-000000000021' and version_no=1))))$$,
  'P0001','TERMS_VERSION_CHANGED','AT-25 approval of a stale version fails');

select pg_temp.actor_context('60300000-0000-4000-8000-000000000001','collaboration.offerOrCounter');
select throws_ok($$select command.collaboration_offer_or_counter(pg_temp.request(
  'collaboration.offerOrCounter','60800000-0000-4000-8000-000000000022',1,
  jsonb_build_object('terms',pg_temp.terms('TFP',false))))$$,
  'P0001','TFP_DELIVERABLES_REQUIRED','TFP requires at least one deliverable');
select pg_temp.actor_context('60500000-0000-4000-8000-000000000002','collaboration.offerOrCounter');
select throws_ok($$select command.collaboration_offer_or_counter(pg_temp.request(
  'collaboration.offerOrCounter','60800000-0000-4000-8000-000000000022',1,
  jsonb_build_object('terms',pg_temp.terms())))$$,
  'P0001','SIGNED_OFFER_REQUIRED_FOR_COUNTER','an unsigned invited draft cannot be countered or bind a model');

select pg_temp.actor_context('60300000-0000-4000-8000-000000000001','collaboration.approveTerms');
create temp table approval as select command.collaboration_approve_terms(pg_temp.request(
  'collaboration.approveTerms','60800000-0000-4000-8000-000000000021',5,
  jsonb_build_object('agreement_version_id',(select active_version_id from public.collaboration_agreements where id='60800000-0000-4000-8000-000000000021')))) result;
select is((select result->>'state' from approval),'AWAITING_VERIFICATION',
  'both signatures on the same current version await verification');
select is((select application_status::text from public.casting_applications where id='60800000-0000-4000-8000-000000000011'),
  'ACCEPTED','application becomes accepted only after both signatures');
select is((select count(*) from public.agreement_signatures s join public.agreement_versions v on v.id=s.agreement_version_id
  where v.agreement_id='60800000-0000-4000-8000-000000000021' and v.version_no=2),
  2::bigint,'both signatures bind one exact version');

update auth.users set phone_confirmed_at=null where id='60300000-0000-4000-8000-000000000001';
select pg_temp.actor_context('60300000-0000-4000-8000-000000000001','collaboration.offerOrCounter');
create temp table unsigned_offer as select command.collaboration_offer_or_counter(pg_temp.request(
  'collaboration.offerOrCounter','60800000-0000-4000-8000-000000000022',1,
  jsonb_build_object('terms',pg_temp.terms('TFP')))) result;
select is((select result->>'state' from unsigned_offer),'DRAFT','unverified brand can only draft an unsigned proposal');
select is((select count(*) from public.agreement_signatures sig join public.agreement_versions v on v.id=sig.agreement_version_id
  where v.agreement_id='60800000-0000-4000-8000-000000000022'),0::bigint,'draft records no signatures');
set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_model_agreements),0::bigint,'unsent draft is hidden from the invited model');
select is((select count(*) from public.v_agreement_versions),0::bigint,'unsent version terms are hidden from the invited model');
reset role;
select pg_temp.actor_context('60500000-0000-4000-8000-000000000002','collaboration.approveTerms');
select throws_ok($$select command.collaboration_approve_terms(pg_temp.request(
  'collaboration.approveTerms','60800000-0000-4000-8000-000000000022',2,
  jsonb_build_object('agreement_version_id',(select active_version_id from public.collaboration_agreements
    where id='60800000-0000-4000-8000-000000000022'))))$$,
  'P0001','AGREEMENT_SIGNATURE_REQUIRED','invited model cannot accept unsigned terms');

update auth.users set phone_confirmed_at=now() where id='60300000-0000-4000-8000-000000000001';
select pg_temp.actor_context('60300000-0000-4000-8000-000000000001','collaboration.offerOrCounter');
select is(command.collaboration_offer_or_counter(pg_temp.request('collaboration.offerOrCounter',
  '60800000-0000-4000-8000-000000000022',2,jsonb_build_object('terms',pg_temp.terms('TFP'))))->>'state',
  'AWAITING_APPROVALS','verified signer sends existing draft');
select is((select count(*) from public.agreement_versions where agreement_id='60800000-0000-4000-8000-000000000022'),
  1::bigint,'sending unchanged terms reuses the original draft version');

update public.model_profiles set eligibility_state='ELIGIBLE',profile_photo_version=2
where user_id='60500000-0000-4000-8000-000000000002';
insert into private.local_verification_subjects(user_id) values ('60500000-0000-4000-8000-000000000002');
insert into public.verification_checks(subject_user_id,purpose,method,provider,result,reference_media_version,
  provider_session_id,checked_at,expires_at) values
  ('60500000-0000-4000-8000-000000000002','FIRST_AGREEMENT','LIVENESS_FACE_MATCH','FAKE_LOCAL','PASSED',1,
    'm6-08-old-reference',now()-interval '1 minute',now()+interval '1 day');
select ok(not command._collaboration_ready_to_confirm('60500000-0000-4000-8000-000000000002'),
  'verification cannot be reused for a different reference photo');
insert into public.verification_checks(subject_user_id,purpose,method,provider,result,reference_media_version,
  provider_session_id,checked_at,expires_at) values
  ('60500000-0000-4000-8000-000000000002','FIRST_AGREEMENT','LIVENESS_FACE_MATCH','FAKE_LOCAL','PASSED',2,
    'm6-08-current-reference',now()-interval '1 minute',now()+interval '1 day');
select pg_temp.actor_context('60500000-0000-4000-8000-000000000002','collaboration.approveTerms');
select is(command.collaboration_approve_terms(pg_temp.request('collaboration.approveTerms',
  '60800000-0000-4000-8000-000000000022',3,jsonb_build_object('agreement_version_id',(
    select active_version_id from public.collaboration_agreements where id='60800000-0000-4000-8000-000000000022'))))->>'state',
  'READY_TO_CONFIRM','eligible model with current verification is ready after both approvals');
select is((select agreement_status::text from public.collaboration_agreements where id='60800000-0000-4000-8000-000000000021'),
  'AWAITING_VERIFICATION','another model approval leaves the first agreement untouched');

insert into auth.users(id) values ('60800000-0000-4000-8000-000000000003');
insert into public.model_profiles(user_id,display_name) values ('60800000-0000-4000-8000-000000000003','New model');
update public.castings set visibility='PUBLIC_PROFESSIONAL' where id='60800000-0000-4000-8000-000000000010';
select pg_temp.actor_context('60800000-0000-4000-8000-000000000003','casting.apply');
create temp table applicant as select command.casting_apply(pg_temp.request('casting.apply',null,null,
  '{"casting_id":"60800000-0000-4000-8000-000000000010"}')) result;
select pg_temp.actor_context('60300000-0000-4000-8000-000000000001','collaboration.offerOrCounter');
create temp table first_offer as select pg_temp.request('collaboration.offerOrCounter',
  (select (result->>'entity_id')::uuid from applicant),1,jsonb_build_object('terms',pg_temp.terms())) as request;
create temp table first_offer_receipt as select command.collaboration_offer_or_counter(request) as result from first_offer;
select is((select result->>'state' from first_offer_receipt),'AWAITING_APPROVALS','first offer creates agreement from a submitted application');
select is((select command.collaboration_offer_or_counter(request) from first_offer),(select result from first_offer_receipt),
  'retrying the first offer returns its original receipt');
select is((select count(*) from public.collaboration_agreements where model_user_id='60800000-0000-4000-8000-000000000003'),
  1::bigint,'first offer retry creates no duplicate agreement');
select is((select count(*) from public.model_busy_slots)+(select count(*) from public.resource_reservations)
  +(select count(*) from public.collaboration_deliverables),0::bigint,'approval leaves reservations and deliverables for confirmation');

select * from finish();
rollback;
