begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m6_04_directory_http.sql

create function pg_temp.directory_context(actor uuid, scope text)
returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind',
    case when actor is null then 'anonymous' else 'authenticated' end,'actor_id',actor,
    'aal',case when actor is not null then 'aal1' end,'scope',scope,
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.request(scope text,p jsonb,k uuid default gen_random_uuid())
returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',k,
    'aggregate_id',null,'expected_version',null,'payload',p);
$$;
create function pg_temp.search(filters jsonb default '{}'::jsonb)
returns jsonb language sql as $$
  select command.directory_search(pg_temp.request('directory.search',
    '{"brand_id":"60300000-0000-4000-8000-000000000011"}'::jsonb || filters));
$$;
create function pg_temp.profile(model uuid)
returns jsonb language sql as $$
  select command.directory_profile(pg_temp.request('directory.profile',
    jsonb_build_object('brand_id','60300000-0000-4000-8000-000000000011','model_user_id',model)));
$$;
create function pg_temp.link(token text)
returns jsonb language sql as $$
  select command.share_resolve(pg_temp.request('share.resolve',jsonb_build_object('token',token)));
$$;

select ok(not has_table_privilege('authenticated','private.v_model_directory','select')
  and not has_function_privilege('authenticated','command.directory_profile(jsonb)','execute')
  and has_function_privilege('edge_command','command.directory_profile(jsonb)','execute'),
  'AT-22 directory projection requires the command gateway');
select pg_temp.directory_context('60400000-0000-4000-8000-000000000003','directory.search');
select throws_ok($$select pg_temp.search()$$,'P0001','DIRECTORY_ACCESS_DENIED','AT-22 ordinary client cannot search');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000002','directory.search');
select throws_ok($$select pg_temp.search('{"brand_id":"60300000-0000-4000-8000-000000000012"}')$$,
  'P0001','DIRECTORY_ACCESS_DENIED','AT-22 pending brand cannot search');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000004','directory.search');
select throws_ok($$select pg_temp.search()$$,'P0001','DIRECTORY_ACCESS_DENIED','AT-22 manager requires the brand-wide permission');
insert into public.branch_permissions(membership_id,branch_id,permission)
select id,'60300000-0000-4000-8000-000000000021','COLLAB_DIRECTORY_VIEW' from public.brand_memberships
where user_id='60300000-0000-4000-8000-000000000004';
select throws_ok($$select pg_temp.search()$$,'P0001','DIRECTORY_ACCESS_DENIED','branch-local permission cannot open the whole directory');
insert into public.branch_permissions(membership_id,permission)
select id,'COLLAB_DIRECTORY_VIEW' from public.brand_memberships where user_id='60300000-0000-4000-8000-000000000004';
create temp table first_page as select (pg_temp.search('{"limit":1}')->>'next_action')::jsonb as body;
select is((select body->'items'->0->>'display_name' from first_page),'A model','permitted manager gets the first visible match');
select is((select body->>'next_offset' from first_page),'1','results expose deterministic pagination');
select is(jsonb_array_length((pg_temp.search('{"offset":1}')->>'next_action')::jsonb->'items'),1,
  'second page excludes hidden models');
select is(jsonb_array_length((pg_temp.search('{"area_id":"60300000-0000-4000-8000-000000000005","work_type":"HAIR",
  "compensation_type":"NEGOTIABLE","has_open_call":true}')->>'next_action')::jsonb->'items'),1,
  'AT-24 area descendants, active open call, work and compensation filters combine');
select throws_ok($$select pg_temp.search('{"limit":21,"offset":201}')$$,'P0001','INVALID_DIRECTORY_FILTERS','page limits are enforced in SQL');

select pg_temp.directory_context('60300000-0000-4000-8000-000000000001','directory.profile');
create temp table details as select (pg_temp.profile('60400000-0000-4000-8000-000000000001')->>'next_action')::jsonb->'profile' as profile;
select is((select profile->>'eligible_to_confirm' from details),'PENDING','only confirmation readiness is exposed');
select ok((select not (profile ?| array['phone','phone_e164','date_of_birth','eligibility_state','verification_status']) from details),
  'AT-22 protected identity and eligibility fields are absent');
select is((select jsonb_array_length(profile->'portfolio') from details),1,'AT-24 only visible portfolio items are projected');
select is((select profile->'portfolio'->0->>'thumbnail_path' from details),'directory/thumb','SQL projects thumbnail rendition for Edge signing');
select is((select profile->'rating' from details),'{"average":null,"sample_size":0}'::jsonb,'no published rating returns an empty sample');
select is((select count(*) from public.audit_events where action_code='directory.profile_viewed'
  and target_id='60400000-0000-4000-8000-000000000001'),1::bigint,'successful profile access is audited');

select pg_temp.directory_context('60400000-0000-4000-8000-000000000001','share.createLink');
create temp table first_link as select command.share_create_link(pg_temp.request('share.createLink',
  '{"target_type":"MODEL_PROFILE","target_id":"60400000-0000-4000-8000-000000000001"}',
  '60400000-0000-4000-8000-000000000050')) as response;
select matches((select response->>'next_action' from first_link),'^/m/[0-9a-f]{48}$','model owner can issue a restricted profile link');
select is(command.share_create_link(pg_temp.request('share.createLink',
  '{"target_type":"MODEL_PROFILE","target_id":"60400000-0000-4000-8000-000000000001"}','60400000-0000-4000-8000-000000000050')),
  (select response from first_link),'same key replays the original model link');
create temp table rotated as select right(command.share_create_link(pg_temp.request('share.createLink',
  '{"target_type":"MODEL_PROFILE","target_id":"60400000-0000-4000-8000-000000000001"}'))->>'next_action',48) as token;
select pg_temp.directory_context(null,'share.resolve');
select throws_ok($$select pg_temp.link((select right(response->>'next_action',48) from first_link))$$,
  'P0001','SHARE_NOT_FOUND','rotating invalidates the old model link');
select ok((select r->>'state'='SIGN_IN_REQUIRED' and r->>'entity_id'='' from (select pg_temp.link(token) r from rotated) s),
  'AT-22 guest link response omits the model identifier');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000002','share.resolve');
select ok((select r->>'state'='NOT_ALLOWED' and r->>'entity_id'='' from (select pg_temp.link(token) r from rotated) s),
  'AT-22 untrusted brand receives no identifier from a link');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000004','share.resolve');
select is((select pg_temp.link(token)->>'state' from rotated),'AUTHORIZED','authorized model link reuses directory access');
insert into public.user_blocks(blocker_user_id,blocked_user_id)
values ('60400000-0000-4000-8000-000000000001','60300000-0000-4000-8000-000000000001');
select ok((select r->>'state'='NOT_ALLOWED' and r->>'entity_id'='' from (select pg_temp.link(token) r from rotated) s),
  'a model block against the brand owner applies to delegated users');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000004','directory.profile');
select is(pg_temp.profile('60400000-0000-4000-8000-000000000001')->'error'->>'code','NOT_FOUND','profile never discloses a blocked model');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000004','directory.search');
select is(jsonb_array_length((pg_temp.search('{"work_type":"HAIR"}')->>'next_action')::jsonb->'items'),0,
  'search removes blocked model matches');
delete from public.user_blocks where blocker_user_id='60400000-0000-4000-8000-000000000001';

insert into public.app_config(key,value,value_type,description)
values ('directory_profile_views_per_brand_per_day','2','number','Local quota fixture')
on conflict(key) do update set value=excluded.value;
delete from private.rate_limit_buckets where bucket_key='model-directory:60300000-0000-4000-8000-000000000011';
select is(pg_temp.search()->>'state','RESULTS','first search spends shared brand quota');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000001','directory.profile');
select is(pg_temp.profile('60400000-0000-4000-8000-000000000001')->>'state','AVAILABLE','profile spends same quota across members');
select ok((select (r->>'next_action')::jsonb->>'reset_at' is not null and r->'error'->>'code'='RATE_LIMITED'
  from (select pg_temp.profile('60400000-0000-4000-8000-000000000001') r) s),'daily limit includes a reset timestamp');
select pg_temp.directory_context('60300000-0000-4000-8000-000000000004','share.resolve');
select is((select pg_temp.link(token)->'error'->>'code' from rotated),'RATE_LIMITED','link resolution cannot bypass the shared quota');

select * from finish();
rollback;
