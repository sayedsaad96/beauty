begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m6_05_castings_http.sql

create function pg_temp.id(n integer) returns uuid language sql immutable as $$
  select ('60900000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.command_context(actor uuid, scope text) returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
    'actor_id',actor,'aal','aal1','scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.start_request(replay_key uuid default gen_random_uuid()) returns jsonb language sql as $$
  select jsonb_build_object('command','verification.start','request_id',gen_random_uuid(),
    'idempotency_key',replay_key,'aggregate_id',null,'expected_version',null,'payload','{}'::jsonb);
$$;
create function pg_temp.callback(event_id text, session_id text, outcome text default 'PASSED') returns jsonb
language sql stable as $$
  select jsonb_build_object('external_event_id',event_id,'provider_session_id',session_id,'result',outcome,
    'reference_media_version',(select v.reference_media_version from public.verification_checks v where v.provider_session_id=session_id),
    'assurance_level','LOCAL_SYNTHETIC','evidence_ref','fake_synthetic_'||event_id,
    'checked_at',statement_timestamp(),'source_payload_sha256',repeat('a',64));
$$;
create function pg_temp.provider_context() returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','provider',
    'scope','verification.recordResult','provider','FAKE_LOCAL',
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;

insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
values
  (pg_temp.id(11),'MODEL','60500000-0000-4000-8000-000000000001','model-media',
    'm6-09/model-one/full','m6-09/model-one/thumb','image/jpeg',100,100,100,'READY'),
  (pg_temp.id(12),'MODEL','60500000-0000-4000-8000-000000000001','model-media',
    'm6-09/model-one-v2/full','m6-09/model-one-v2/thumb','image/jpeg',100,100,100,'READY');
update public.model_profiles set profile_photo_media_id=pg_temp.id(11),eligibility_state='ELIGIBLE'
where user_id='60500000-0000-4000-8000-000000000001';
insert into private.local_verification_subjects(user_id) values ('60500000-0000-4000-8000-000000000001');

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
values (pg_temp.id(21),'60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
  '60300000-0000-4000-8000-000000000001','Verification fixture','Synthetic','EDITORIAL','STUDIO',
  'Synthetic studio','Synthetic address','60300000-0000-4000-8000-000000000005',
  now()+interval '2 days',now()+interval '2 days 2 hours',1,'PAID','Fixed','INVITE_ONLY','PUBLISHED',now());
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select pg_temp.id(22),id,brand_id,branch_id,starts_at,ends_at from public.castings where id=pg_temp.id(21);
insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status)
values (pg_temp.id(23),pg_temp.id(21),'60500000-0000-4000-8000-000000000001','INVITED','ACCEPTED');
insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id,agreement_status)
values (pg_temp.id(24),pg_temp.id(22),pg_temp.id(21),pg_temp.id(23),
  '60500000-0000-4000-8000-000000000001','60300000-0000-4000-8000-000000000011','AWAITING_VERIFICATION');
insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by)
values (pg_temp.id(25),pg_temp.id(24),1,'{}','60300000-0000-4000-8000-000000000001');
update public.collaboration_agreements set active_version_id=pg_temp.id(25) where id=pg_temp.id(24);
insert into public.agreement_signatures(agreement_version_id,party,actor_user_id) values
  (pg_temp.id(25),'BRAND','60300000-0000-4000-8000-000000000001'),
  (pg_temp.id(25),'MODEL','60500000-0000-4000-8000-000000000001');

select ok(not has_function_privilege('authenticated','command.verification_record_result(jsonb)','execute')
  and has_function_privilege('edge_verification','command.verification_record_result(jsonb)','execute'),
  'verification callbacks have a dedicated database principal');
select pg_temp.command_context('60300000-0000-4000-8000-000000000001','verification.start');
select throws_ok($$select command.verification_start(pg_temp.start_request())$$,
  'P0001','MODEL_VERIFICATION_REQUIRED','non-model cannot begin liveness verification');
select pg_temp.command_context('60500000-0000-4000-8000-000000000002','verification.start');
select throws_ok($$select command.verification_start(pg_temp.start_request())$$,
  'P0001','VERIFICATION_REFERENCE_PHOTO_REQUIRED','model needs a reference photo');

select pg_temp.command_context('60500000-0000-4000-8000-000000000001','verification.start');
create temp table started as select command.verification_start(pg_temp.start_request(pg_temp.id(51))) as receipt;
select is((select receipt->>'state' from started),'PENDING','synthetic local model starts a pending liveness check');
select is(command.verification_start(pg_temp.start_request(pg_temp.id(51))),(select receipt from started),
  'start idempotency returns the original check');
select is((select (receipt->>'next_action')::jsonb #>> '{provider_payload,provider}' from started),'FAKE_LOCAL',
  'the local check returns fake SDK metadata');
select is((select count(*) from public.verification_checks where subject_user_id='60500000-0000-4000-8000-000000000001'),
  1::bigint,'one idempotent pending verification check');

create temp table callback_data as
select pg_temp.callback(pg_temp.id(61)::text,
  (select provider_session_id from public.verification_checks where id=(receipt->>'entity_id')::uuid)) as payload
from started;
select pg_temp.provider_context();
select is((command.verification_record_result((select payload from callback_data))->>'state'),'PASSED',
  'signed-provider database principal records a passed liveness and face match result');
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.id(24)),
  'READY_TO_CONFIRM','passed current-photo verification refreshes agreement readiness');
select is((select count(*) from public.model_busy_slots)+(select count(*) from public.resource_reservations),
  0::bigint,'verification readiness does not reserve a slot or shared resource');
select is((command.verification_record_result((select payload from callback_data))->>'replayed')::boolean,true,
  'same provider event is idempotently replayed');
select is((select count(*) from private.webhook_inbox),1::bigint,'replay does not create a second webhook inbox row');
select throws_ok($$select command.verification_record_result(
  jsonb_set((select payload from callback_data),'{evidence_ref}','"changed"'))$$,
  'P0001','VERIFICATION_EVENT_REUSED','event id cannot be replayed with a changed payload');

set local beauty.seed_environment = 'staging';
select ok(not command._collaboration_ready_to_confirm('60500000-0000-4000-8000-000000000001'),
  'synthetic verification never grants readiness in staging');
select throws_ok($$select command.verification_record_result((select payload from callback_data))$$,
  'P0001','VERIFICATION_PROVIDER_NOT_APPROVED','staging rejects even a known synthetic callback');
set local beauty.seed_environment = 'local';
select pg_temp.command_context('60500000-0000-4000-8000-000000000001','verification.start');
create temp table retried as select command.verification_start(pg_temp.start_request()) as receipt;
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.id(24)),
  'READY_TO_CONFIRM','a pending retry preserves the last completed result');
create temp table failure_payload as
select pg_temp.callback(pg_temp.id(62)::text,
  (select provider_session_id from public.verification_checks where id=(receipt->>'entity_id')::uuid),'FAILED') as payload
from retried;
select pg_temp.provider_context();
select throws_ok($$select command.verification_record_result(
  jsonb_set((select payload from failure_payload),'{reference_media_version}','2'))$$,
  'P0001','VERIFICATION_REFERENCE_CHANGED','callback must name the reference on its pending check');
select is(command.verification_record_result((select payload from failure_payload))->>'state','FAILED',
  'a failed provider result closes the pending check');
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.id(24)),
  'AWAITING_VERIFICATION','the latest failed check supersedes the previous pass');

update public.model_profiles set profile_photo_media_id=pg_temp.id(12),profile_photo_version=profile_photo_version+1
where user_id='60500000-0000-4000-8000-000000000001';
select is((select result::text from public.verification_checks where id=(select (receipt->>'entity_id')::uuid from started)),
  'EXPIRED','changing the reference photo expires the old passed result');
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.id(24)),
  'AWAITING_VERIFICATION','reference photo change revokes readiness on the agreement');

insert into public.verification_checks(subject_user_id,purpose,method,provider,result,reference_media_version,
  provider_session_id,checked_at,expires_at) values
  ('60500000-0000-4000-8000-000000000001','RECHECK','LIVENESS_FACE_MATCH','FAKE_LOCAL','PASSED',2,
    'm6-09-timed-expiry',now()-interval '2 days',now()-interval '1 day');
update public.collaboration_agreements set agreement_status='READY_TO_CONFIRM' where id=pg_temp.id(24);
select is(command.verification_expire_due(),1,'the background sweep processes a due verification');
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.id(24)),
  'AWAITING_VERIFICATION','the expiry sweep revokes stale readiness');
select is(command.verification_expire_due(),0,'a repeated expiry sweep has no effect');

insert into public.app_config(key,value,value_type,description)
values ('verification_attempts_per_day','1','number','M6-09 local quota')
on conflict(key) do update set value=excluded.value;
select pg_temp.command_context('60500000-0000-4000-8000-000000000001','verification.start');
select throws_ok($$select command.verification_start(pg_temp.start_request())$$,
  'P0001','VERIFICATION_ATTEMPTS_EXCEEDED','daily verification quota limits repeated starts');

select * from finish();
rollback;
