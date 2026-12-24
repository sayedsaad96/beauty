begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment = 'local';
\ir ../../../seed/config_defaults.sql
insert into private.flag_installation(environment) values ('dev') on conflict (singleton) do update set environment = excluded.environment;

create function pg_temp.model_context(actor uuid, scope text) returns text language sql as $$
  select set_config('beauty.command_context', jsonb_build_object('actor_id',actor,
    'principal_kind','authenticated','aal','aal1','scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.model_request(scope text, payload jsonb, target uuid default null,
  version integer default null, idem uuid default gen_random_uuid()) returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',idem,
    'aggregate_id',target,'expected_version',version,'payload',payload);
$$;
create function pg_temp.registration(years integer, photo uuid default '60200000-0000-4000-8000-000000000021')
returns jsonb language sql as $$
  select jsonb_build_object('display_name','Model Fixture','adult_declared',true,'profile_photo_media_id',photo,
    'terms_document_id','60200000-0000-4000-8000-000000000010',
    'date_of_birth', ((statement_timestamp() at time zone 'Africa/Cairo')::date - make_interval(years=>years))::date);
$$;

insert into auth.users (id,phone,phone_confirmed_at) values
  ('60200000-0000-4000-8000-000000000001','+12025550101',now()),
  ('60200000-0000-4000-8000-000000000002','+12025550102',null),
  ('60200000-0000-4000-8000-000000000003','+12025550103',now());
insert into public.legal_documents (id,doc_type,version,locale,body_md,status,published_at)
values ('60200000-0000-4000-8000-000000000010','TERMS',602,'ar','Synthetic terms','PUBLISHED',now()),
  ('60200000-0000-4000-8000-000000000011','TERMS',603,'ar','Synthetic draft','DRAFT',null);
insert into public.media_assets (id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status) values
  ('60200000-0000-4000-8000-000000000021','MODEL','60200000-0000-4000-8000-000000000001',
   'model-media','fixture/one/full','fixture/one/thumb','image/webp',100,100,100,'READY'),
  ('60200000-0000-4000-8000-000000000022','MODEL','60200000-0000-4000-8000-000000000001',
   'model-media','fixture/two/full','fixture/two/thumb','image/webp',100,100,100,'READY'),
  ('60200000-0000-4000-8000-000000000023','MODEL','60200000-0000-4000-8000-000000000003',
   'model-media','fixture/three/full','fixture/three/thumb','image/webp',100,100,100,'READY');

select ok(has_function_privilege('edge_command','command.model_register(jsonb)','execute')
  and not has_function_privilege('authenticated','command.model_register(jsonb)','execute'),
  'registration only executes through the Edge gateway');
select pg_temp.model_context('60200000-0000-4000-8000-000000000001','model.register');
update public.feature_flags set enabled=false where key='model_registration_enabled' and environment='dev';
select throws_ok($$select command.model_register(pg_temp.model_request('model.register',pg_temp.registration(25)))$$,
  'P0001','MODEL_REGISTRATION_DISABLED','registration respects the installation flag');
update public.feature_flags set enabled=true where key='model_registration_enabled' and environment='dev';
select throws_ok($$select command.model_register(pg_temp.model_request('model.register',pg_temp.registration(17)))$$,
  'P0001','UNDER_MINIMUM_AGE','AT-24 underage registration is rejected');
select throws_ok($$select command.model_register(pg_temp.model_request('model.register',
  pg_temp.registration(25) || '{"date_of_birth":"2020-02-30"}'))$$,
  'P0001','INVALID_DATE_OF_BIRTH','invalid calendar dates get a validation error');
select throws_ok($$select command.model_register(pg_temp.model_request('model.register',
  pg_temp.registration(25,'60200000-0000-4000-8000-000000000023')))$$,
  'P0001','MODEL_MEDIA_NOT_FOUND','AT-07 registration cannot use another account photo');
select throws_ok($$select command.model_register(pg_temp.model_request('model.register',
  pg_temp.registration(25) || '{"terms_document_id":"60200000-0000-4000-8000-000000000011"}'))$$,
  'P0001','INVALID_LEGAL_DOCUMENT','draft terms cannot be accepted');
select is((select count(*) from public.model_profiles),0::bigint,'failed registration leaves no model profile');
select pg_temp.model_context('60200000-0000-4000-8000-000000000002','model.register');
select throws_ok($$select command.model_register(pg_temp.model_request('model.register',pg_temp.registration(25)))$$,
  'P0001','VERIFIED_PHONE_REQUIRED','registration requires a phone confirmed by Auth');

select pg_temp.model_context('60200000-0000-4000-8000-000000000001','model.register');
create temp table reg_result as select command.model_register(pg_temp.model_request('model.register',pg_temp.registration(19),
  null,null,'60200000-0000-4000-8000-000000000051')) as body;
select is((select body->>'state' from reg_result),'ACTIVE','AT-24 a 19-year-old registers with the required profile photo alone');
select is(command.model_register(pg_temp.model_request('model.register',pg_temp.registration(19),null,null,
  '60200000-0000-4000-8000-000000000051')),(select body from reg_result),'retry replays the original registration');
select is((select count(*) from public.user_consents where user_id='60200000-0000-4000-8000-000000000001'),2::bigint,
  'terms and adult declaration are each persisted once');
select is((select eligibility_state::text from public.model_profiles where user_id='60200000-0000-4000-8000-000000000001'),
  'PENDING_REVIEW','registration does not grant contract eligibility to a 19-year-old');
select is((select count(*) from public.user_roles where user_id='60200000-0000-4000-8000-000000000001' and role='MODEL'),
  1::bigint,'registration assigns MODEL role');
select ok((select after = '{"state":"ACTIVE","version":1}'::jsonb from public.audit_events
  where action_code='model.register' and actor_user_id='60200000-0000-4000-8000-000000000001'),
  'registration audit omits date of birth and media references');
select is((select count(*) from public.verification_checks),0::bigint,'registering requires no verification session');

select pg_temp.model_context('60200000-0000-4000-8000-000000000001','model.setOpenCall');
select is(command.model_set_open_call(pg_temp.model_request('model.setOpenCall',
  '{"is_active":true,"project_types":["Editorial"],"compensation_type":"PAID"}'))->>'state','ACTIVE','AT-24 model can publish her open call');
select is(command.model_set_open_call(pg_temp.model_request('model.setOpenCall','{"is_active":false}'))->>'state',
  'INACTIVE','AT-24 model can deactivate her open call');
select is((select count(*) from public.model_open_calls),1::bigint,'open call updates keep one row per model');
select is((select project_types from public.model_open_calls),array['Editorial'],
  'AT-24 toggling an open call keeps previously entered details');

select pg_temp.model_context('60200000-0000-4000-8000-000000000001','model.portfolioUpsert');
create temp table portfolio_result as select command.model_portfolio_upsert(pg_temp.model_request('model.portfolioUpsert',
  '{"media_asset_id":"60200000-0000-4000-8000-000000000021","caption":"Model portfolio"}')) as body;
select is((select body->>'state' from portfolio_result),'VISIBLE','AT-07 owner can create a private portfolio item');
select is((select count(*) from public.v_public_portfolio where id=(select (body->>'entity_id')::uuid from portfolio_result)),
  0::bigint,'AT-07 model portfolio is absent from public discovery');
select is(command.model_portfolio_upsert(pg_temp.model_request('model.portfolioUpsert',
  '{"media_asset_id":"60200000-0000-4000-8000-000000000021","is_hidden":true}',
  (select (body->>'entity_id')::uuid from portfolio_result),1))->>'state','HIDDEN','portfolio updates are versioned');

insert into public.verification_checks (subject_user_id,purpose,method,provider,result,reference_media_version,
  provider_session_id,checked_at,expires_at)
values ('60200000-0000-4000-8000-000000000001','OPTIONAL_EARLY','LIVENESS_FACE_MATCH','test','PASSED',1,
  'm6-02-photo',now()-interval '1 day',now()+interval '1 day');
select pg_temp.model_context('60200000-0000-4000-8000-000000000001','model.updateProfile');
select throws_ok($$select command.model_update_profile(pg_temp.model_request('model.updateProfile',
  '{"date_of_birth":"1900-01-01"}','60200000-0000-4000-8000-000000000001',1))$$,
  'P0001','INVALID_MODEL_PROFILE','profile update cannot set private birthdate');
select is(command.model_update_profile(pg_temp.model_request('model.updateProfile',
  '{"bio":"Updated bio","profile_photo_media_id":"60200000-0000-4000-8000-000000000022"}',
  '60200000-0000-4000-8000-000000000001',1))->>'version','2','owner can replace the reference photo');
select throws_ok($$select command.model_update_profile(pg_temp.model_request('model.updateProfile',
  '{"bio":"Stale"}','60200000-0000-4000-8000-000000000001',1))$$,
  'P0001','VERSION_CONFLICT','stale model profile updates are rejected');
select is((select profile_photo_version from public.model_profiles where user_id='60200000-0000-4000-8000-000000000001'),
  2,'the replacement advances the reference photo version');
set local role authenticated;
set local request.jwt.claim.sub = '60200000-0000-4000-8000-000000000001';
select ok((select phone_verified and verification_status='EXPIRED' and eligibility_state='PENDING_REVIEW'
  from public.v_my_capabilities),'phone, outdated photo check, and age eligibility are independent');
set local request.jwt.claim.sub = '60200000-0000-4000-8000-000000000002';
select ok((select not phone_verified and verification_status is null from public.v_my_capabilities),
  'other user cannot see the model verification badge');
select is((select count(*) from public.model_open_calls),0::bigint,'AT-24 ordinary client cannot read model open calls');
reset role;

select * from finish();
rollback;
