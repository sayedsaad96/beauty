begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
set local beauty.seed_environment = 'local';
select no_plan();
\ir ../../fixtures/m6_05_castings_http.sql

create function pg_temp.id(n integer) returns uuid language sql immutable as $$
  select ('61000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.owner_id() returns uuid language sql immutable as $$
  select '60300000-0000-4000-8000-000000000001'::uuid;
$$;
create function pg_temp.model_id(n integer) returns uuid language sql immutable as $$
  select ('60500000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.context(actor uuid,scope text) returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object(
    'principal_kind','authenticated','actor_id',actor,'aal','aal1','scope',scope,
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.request(scope text,target uuid,expected integer,payload jsonb)
returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',expected,'payload',payload);
$$;

insert into auth.users(id) values(pg_temp.model_id(3));
insert into public.model_profiles(user_id,display_name) values(pg_temp.model_id(3),'Third synthetic model');
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
values (pg_temp.id(40),'MODEL',pg_temp.model_id(1),'model-media','m6-10/confirmed/full',
  'm6-10/confirmed/thumb','image/jpeg',100,100,100,'READY');
update public.model_profiles set profile_photo_media_id=pg_temp.id(40) where user_id=pg_temp.model_id(1);
update public.model_profiles set eligibility_state='ELIGIBLE' where user_id in
  (pg_temp.model_id(1),pg_temp.model_id(2),pg_temp.model_id(3));
insert into private.local_verification_subjects(user_id) select pg_temp.model_id(n) from generate_series(1,3) n;
insert into public.verification_checks(subject_user_id,purpose,method,provider,result,reference_media_version,
  provider_session_id,checked_at,expires_at)
select pg_temp.model_id(n),'FIRST_AGREEMENT','LIVENESS_FACE_MATCH','FAKE_LOCAL','PASSED',1,
  'confirm-fixture-'||n,now()-interval '1 hour',now()+interval '1 day'
from generate_series(2,3) n;

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
select pg_temp.id(n),'60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
  pg_temp.owner_id(),'Confirmation test','Synthetic','EDITORIAL','STUDIO','Test studio','Synthetic address',
  '60300000-0000-4000-8000-000000000005',now()+interval '3 days',now()+interval '3 days 2 hours',
  2,'PAID','Per model','PUBLIC_PROFESSIONAL','PUBLISHED',now()
from generate_series(1,3) n;
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select pg_temp.id(n+10),c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at
from generate_series(1,3) n join public.castings c on c.id=pg_temp.id(n);
insert into public.session_resource_requirements(session_id,brand_id,branch_id,resource_id,units)
select s.id,s.brand_id,s.branch_id,'60500000-0000-4000-8000-000000000020',1
from public.collaboration_sessions s where s.id in (pg_temp.id(11),pg_temp.id(12));
insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status) values
  (pg_temp.id(21),pg_temp.id(1),pg_temp.model_id(1),'APPLIED','SUBMITTED'),
  (pg_temp.id(22),pg_temp.id(1),pg_temp.model_id(2),'APPLIED','SUBMITTED'),
  (pg_temp.id(23),pg_temp.id(1),pg_temp.model_id(3),'APPLIED','SUBMITTED'),
  (pg_temp.id(24),pg_temp.id(2),pg_temp.model_id(3),'APPLIED','SUBMITTED'),
  (pg_temp.id(25),pg_temp.id(3),pg_temp.model_id(1),'APPLIED','SUBMITTED');

create function pg_temp.negotiate(application_id uuid,compensation_type text) returns uuid language plpgsql as $$
declare
  app public.casting_applications%rowtype;
  c public.castings%rowtype;
  terms jsonb;
  offer jsonb;
  approval jsonb;
  agreement uuid;
  version_id uuid;
begin
  select * into strict app from public.casting_applications where id=application_id;
  select * into strict c from public.castings where id=app.casting_id;
  terms:=jsonb_build_object(
    'model_window',jsonb_build_object('starts_at',c.starts_at+interval '15 minutes','ends_at',c.ends_at-interval '15 minutes'),
    'venue',jsonb_build_object('type',c.venue_type,'name',c.venue_name,'address_text',c.venue_address_text),
    'compensation',jsonb_build_object('type',compensation_type,'payer','BRAND','payee','MODEL',
      'amount',case when compensation_type='PAID' then 450 end,
      'currency',case when compensation_type='PAID' then 'EGP' end,
      'due_at',case when compensation_type='PAID' then c.ends_at+interval '2 days' end),
    'deliverables',jsonb_build_array(jsonb_build_object('type','PHOTO','quantity',3,'owed_by','BRAND',
      'due_at',c.ends_at+interval '3 days')),
    'responsibilities',jsonb_build_object('brand','[]'::jsonb,'model','[]'::jsonb),'rights','[]'::jsonb);
  perform pg_temp.context(pg_temp.owner_id(),'collaboration.offerOrCounter');
  offer:=command.collaboration_offer_or_counter(pg_temp.request('collaboration.offerOrCounter',
    app.id,app.version,jsonb_build_object('terms',terms)));
  agreement:=(offer->>'entity_id')::uuid;
  version_id:=(offer->>'next_action')::jsonb->>'agreement_version_id';
  perform pg_temp.context(app.model_user_id,'collaboration.approveTerms');
  approval:=command.collaboration_approve_terms(pg_temp.request('collaboration.approveTerms',
    agreement,(offer->>'version')::integer,jsonb_build_object('agreement_version_id',version_id)));
  if approval->>'state' not in ('READY_TO_CONFIRM','AWAITING_VERIFICATION') then
    raise exception 'Fixture approval did not record both signatures';
  end if;
  return agreement;
end;
$$;
create temp table agreements(label integer primary key, id uuid not null);
insert into agreements select n,pg_temp.negotiate(pg_temp.id(n),'PAID') from (values(21),(23),(24),(25)) v(n);
insert into agreements values (22,pg_temp.negotiate(pg_temp.id(22),'TFP'));

select is((select a.agreement_status::text from public.collaboration_agreements a join agreements f on f.id=a.id
  where f.label=21),'AWAITING_VERIFICATION','M6-08 approval waits for the model verification');
select pg_temp.context(pg_temp.model_id(1),'verification.start');
create temp table starter as select command.verification_start(pg_temp.request('verification.start',null,null,'{}')) receipt;
select set_config('beauty.command_context',jsonb_build_object('principal_kind','provider','provider','FAKE_LOCAL',
  'scope','verification.recordResult','transaction_id',pg_current_xact_id()::text)::text,true);
select is(command.verification_record_result(jsonb_build_object('external_event_id',pg_temp.id(41),
  'provider_session_id',(receipt->>'next_action')::jsonb->>'provider_session_id','reference_media_version',1,
  'result','PASSED','assurance_level','LOCAL_SYNTHETIC','evidence_ref','m6-10-fixture',
  'checked_at',statement_timestamp(),'source_payload_sha256',repeat('a',64)))->>'state','PASSED',
  'the M6-09 provider command records the current-photo pass')
from starter;
select is((select a.agreement_status::text from public.collaboration_agreements a join agreements f on f.id=a.id
  where f.label=21),'READY_TO_CONFIRM','the M6-09 result readies the exact signed M6-08 agreement');

create function pg_temp.confirm_request(label integer, terms_id uuid default null) returns jsonb language sql as $$
  select pg_temp.request('collaboration.confirmAgreement',a.id,a.version,
    jsonb_build_object('agreement_version_id',coalesce(terms_id,a.active_version_id)))
  from public.collaboration_agreements a join agreements f on f.id=a.id where f.label=confirm_request.label;
$$;
create function pg_temp.confirm_error_code(label integer, terms_id uuid default null) returns text
language plpgsql as $$
declare error_code text;
begin
  return command.collaboration_confirm_agreement(pg_temp.confirm_request(label,terms_id)) #>> '{error,code}';
exception when sqlstate 'P0001' then
  get stacked diagnostics error_code=pg_exception_detail;
  return error_code;
end;
$$;

select ok(has_function_privilege('edge_command','command.collaboration_confirm_agreement(jsonb)','execute')
  and not has_function_privilege('authenticated','command.collaboration_confirm_agreement(jsonb)','execute'),
  'confirmation requires the Edge command role');
select pg_temp.context(pg_temp.owner_id(),'collaboration.confirmAgreement');
update public.brands set trust_status='REVOKED' where id='60300000-0000-4000-8000-000000000011';
select is(pg_temp.confirm_error_code(21),'NOT_TRUSTED','revoked brand trust blocks confirmation');
update public.brands set trust_status='ACTIVE' where id='60300000-0000-4000-8000-000000000011';
select pg_temp.context(pg_temp.model_id(1),'collaboration.confirmAgreement');
select is(pg_temp.confirm_error_code(21),'FORBIDDEN_SCOPE','model cannot confirm on behalf of the brand');
select pg_temp.context('60300000-0000-4000-8000-000000000004','collaboration.confirmAgreement');
select is(pg_temp.confirm_error_code(21),'FORBIDDEN_SCOPE','manager without signing permission cannot confirm');
select pg_temp.context(pg_temp.owner_id(),'collaboration.confirmAgreement');
update auth.users set phone_confirmed_at=null where id=pg_temp.owner_id();
select is(pg_temp.confirm_error_code(21),'FORBIDDEN_SCOPE','owner needs a verified phone to confirm');
update auth.users set phone_confirmed_at=now() where id=pg_temp.owner_id();
select is(pg_temp.confirm_error_code(21,gen_random_uuid()),'TERMS_VERSION_CHANGED','stale immutable terms version cannot be confirmed');
delete from public.agreement_signatures where party='MODEL' and agreement_version_id=(
  select a.active_version_id from public.collaboration_agreements a join agreements f on f.id=a.id where f.label=21);
select is(pg_temp.confirm_error_code(21),'TERMS_VERSION_CHANGED','the active version must carry both signatures');
insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
select a.active_version_id,'MODEL',a.model_user_id
from public.collaboration_agreements a join agreements f on f.id=a.id where f.label=21;

set local beauty.seed_environment = 'staging';
select is(pg_temp.confirm_error_code(21),'CONFIRMATION_BLOCKED','a synthetic pass cannot confirm an agreement in staging');
set local beauty.seed_environment = 'local';
update public.model_profiles set eligibility_state='PENDING_REVIEW' where user_id=pg_temp.model_id(1);
select is(pg_temp.confirm_error_code(21),'ELIGIBILITY_PENDING','a photo pass does not confer contractual eligibility');
update public.model_profiles set eligibility_state='ELIGIBLE' where user_id=pg_temp.model_id(1);
update public.verification_checks set checked_at=now()-interval '2 days',expires_at=now()-interval '1 day'
where subject_user_id=pg_temp.model_id(1);
select is(pg_temp.confirm_error_code(21),
  'CONFIRMATION_BLOCKED','expired verification blocks confirmation even if the stored agreement was ready');
select throws_ok($$select command.collaboration_confirm_agreement(pg_temp.confirm_request(21))$$,
  'P0001','VERIFICATION_REQUIRED','expired local proof asks for a fresh verification');
update public.verification_checks set checked_at=now()-interval '1 hour',expires_at=now()+interval '1 day'
where subject_user_id=pg_temp.model_id(1);
select is((select count(*) from public.model_busy_slots)+(select count(*) from public.resource_reservations),
  0::bigint,'failed gates before allocation leave no busy slots or reservations');

create temp table original_request as select pg_temp.confirm_request(21) as body;
create temp table first_confirmation as
  select command.collaboration_confirm_agreement(body) as receipt from original_request;
select is((select receipt->>'state' from first_confirmation),'CONFIRMED','first model confirms the agreed and verified version');
select is((select command.collaboration_confirm_agreement(body) from original_request),
  (select receipt from first_confirmation),'confirmation retries return the original receipt');
select is((select a.confirmed_version_id from public.collaboration_agreements a join agreements f on f.id=a.id where f.label=21),
  (select a.active_version_id from public.collaboration_agreements a join agreements f on f.id=a.id where f.label=21),
  'confirmation pins the exact active signed version');
select ok((select lower(b.period)=s.starts_at+interval '15 minutes' and upper(b.period)=s.ends_at-interval '15 minutes'
  from public.model_busy_slots b join public.collaboration_agreements a on a.id=b.agreement_id
  join public.collaboration_sessions s on s.id=a.session_id where a.id=(select id from agreements where label=21)),
  'the model busy slot covers only the agreed window');
select ok((select r.start_at=s.starts_at and r.end_at=s.ends_at and r.reservation_kind='CONFIRMED_SESSION'
  from public.resource_reservations r join public.collaboration_sessions s on s.id=r.source_id
  where s.id=pg_temp.id(11) and r.reservation_status='ACTIVE'),
  'shared studio is reserved for the entire session');
select is((select fulfillment_status::text from public.agreement_fulfillments where agreement_id=(select id from agreements where label=21)),
  'OPEN','confirmation starts fulfillment');
select is((select quantity from public.collaboration_deliverables where agreement_id=(select id from agreements where label=21)),
  3,'deliverables come from the immutable confirmed terms');
select is((select payment_status::text from public.agreement_payment_summaries where agreement_id=(select id from agreements where label=21)),
  'AWAITING_PAYMENT','cash terms start in awaiting payment');

update public.collaboration_agreements set agreement_status='DISPUTED' where id=(select id from agreements where label=21);
select is(command.collaboration_confirm_agreement(pg_temp.confirm_request(22))->>'state',
  'CONFIRMED','another model can occupy a different seat and share the existing studio reservation');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.id(11) and reservation_status='ACTIVE'),
  1::bigint,'a disputed and a confirmed participant share exactly one reservation');
select is((select payment_status::text from public.agreement_payment_summaries where agreement_id=(select id from agreements where label=22)),
  'NOT_APPLICABLE','TFP without cash starts without a payment obligation');
select is(pg_temp.confirm_error_code(23),'CASTING_FULL','a previously confirmed disputed participant still fills the last seat');
select is(pg_temp.confirm_error_code(24),'SLOT_UNAVAILABLE','a different session cannot reserve the same occupied studio');
select is(pg_temp.confirm_error_code(25),'SLOT_UNAVAILABLE','the same model cannot confirm an overlapping session');
select is((select count(*) from public.model_busy_slots where status='ACTIVE'),2::bigint,
  'nor do failures after allocation leave partial model slots');
select is((select count(*) from public.resource_reservations where reservation_status='ACTIVE'),1::bigint,
  'all losing confirmations leave no resource reservation');
select is((select count(*) from public.agreement_fulfillments),2::bigint,'losers and replays create no fulfillment');
select is((select count(*) from public.audit_events where action_code='collaboration.confirmAgreement'),2::bigint,
  'only successful confirmations produce audit records');
select is((select count(*) from private.outbox_events where event_type='collaboration.agreement_confirmed'),2::bigint,
  'each successful agreement generates one outbox event');

select * from finish();
rollback;
