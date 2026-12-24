begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m6_05_castings_http.sql

create function pg_temp.id(n integer) returns uuid language sql immutable as $$
  select ('60600000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.actor(actor uuid, scope text) returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
    'actor_id',actor,'aal','aal1','scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.request(scope text,payload jsonb,target uuid default null,version integer default null)
returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',version,'payload',payload);
$$;

update public.model_profiles set directory_visible = true;
insert into public.castings (id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
select pg_temp.id(n),'60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
  '60300000-0000-4000-8000-000000000001','Application fixture','Synthetic casting','EDITORIAL','STUDIO',
  'Shared studio','Professional location','60300000-0000-4000-8000-000000000005',
  now()+interval '2 days',now()+interval '2 days 4 hours',2,'PAID','Per model',
  case when n = 2 then 'INVITE_ONLY'::public.casting_visibility else 'PUBLIC_PROFESSIONAL' end,'PUBLISHED',now()
from generate_series(1,3) n;
insert into public.collaboration_sessions (id,casting_id,brand_id,branch_id,starts_at,ends_at)
select pg_temp.id(n+10),c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at
from generate_series(1,3) n join public.castings c on c.id=pg_temp.id(n);
create temp table applications (label text primary key,receipt jsonb);

select pg_temp.actor('60500000-0000-4000-8000-000000000001','casting.apply');
select throws_ok($$select command.casting_apply(pg_temp.request('casting.apply',
  jsonb_build_object('casting_id',pg_temp.id(2))))$$,'P0001','CASTING_NOT_VISIBLE','invite-only casting rejects uninvited applications');
select throws_ok($$select command.casting_apply(pg_temp.request('casting.apply',
  jsonb_build_object('casting_id',pg_temp.id(1),'note',repeat('a',301))))$$,
  'P0001','INVALID_APPLICATION_NOTE','note length is validated in the database');
insert into applications values ('applied',command.casting_apply(pg_temp.request('casting.apply',
  jsonb_build_object('casting_id',pg_temp.id(1),'note','Available'))));
select is((select receipt->>'state' from applications where label='applied'),'SUBMITTED','active model submits a request');
select is(command.casting_apply(pg_temp.request('casting.apply',jsonb_build_object('casting_id',pg_temp.id(1))))->>'entity_id',
  (select receipt->>'entity_id' from applications where label='applied'),'duplicate application returns the existing application');
select is((select count(*) from public.casting_applications where casting_id = pg_temp.id(1)),1::bigint,'one application per model and casting');
insert into public.app_config(key,value,value_type,description)
values ('applications_per_model_per_day','1','number','Fixture quota')
on conflict (key) do update set value = excluded.value;
select throws_ok($$select command.casting_apply(pg_temp.request('casting.apply',
  jsonb_build_object('casting_id',pg_temp.id(3))))$$,'P0001','DAILY_APPLICATION_LIMIT','configured per-model quota follows model across castings');

select pg_temp.actor('60300000-0000-4000-8000-000000000004','casting.inviteModel');
select throws_ok($$select command.casting_invite_model(pg_temp.request('casting.inviteModel',
  jsonb_build_object('casting_id',pg_temp.id(2),'model_user_id','60500000-0000-4000-8000-000000000002')))$$,
  'P0001','DIRECTORY_ACCESS_DENIED','inviter needs directory permission');
insert into public.user_blocks(blocker_user_id,blocked_user_id)
values ('60500000-0000-4000-8000-000000000002','60300000-0000-4000-8000-000000000001');
select pg_temp.actor('60300000-0000-4000-8000-000000000001','casting.inviteModel');
select throws_ok($$select command.casting_invite_model(pg_temp.request('casting.inviteModel',
  jsonb_build_object('casting_id',pg_temp.id(2),'model_user_id','60500000-0000-4000-8000-000000000002')))$$,
  'P0001','DIRECTORY_MODEL_NOT_FOUND','blocked pair cannot exchange invitations');
delete from public.user_blocks where blocker_user_id='60500000-0000-4000-8000-000000000002';
insert into applications values ('invite',command.casting_invite_model(pg_temp.request('casting.inviteModel',
  jsonb_build_object('casting_id',pg_temp.id(2),'model_user_id','60500000-0000-4000-8000-000000000002'))));
select is((select application_status::text||':'||origin::text from public.casting_applications where casting_id=pg_temp.id(2)),
  'OFFERED:INVITED','owner can invite a visible model to a published casting');
select is((select count(*) from public.collaboration_agreements),0::bigint,'invitation without a proposal does not draft an agreement');
insert into public.app_config(key,value,value_type,description)
values ('invites_per_brand_per_day_new','1','number','Fixture quota')
on conflict (key) do update set value = excluded.value;
select throws_ok($$select command.casting_invite_model(pg_temp.request('casting.inviteModel',
  jsonb_build_object('casting_id',pg_temp.id(3),'model_user_id','60500000-0000-4000-8000-000000000002')))$$,
  'P0001','DAILY_MODEL_INVITE_LIMIT','configured invite quota is shared by the brand');

select pg_temp.actor('60300000-0000-4000-8000-000000000001','casting.respondToApplication');
select is(command.casting_respond_to_application(pg_temp.request('casting.respondToApplication','{"action":"SHORTLIST"}',
  (select (receipt->>'entity_id')::uuid from applications where label='applied'),1))->>'state','SHORTLISTED','brand can shortlist submissions');
select throws_ok($$select command.casting_respond_to_application(pg_temp.request('casting.respondToApplication',
  '{"action":"DECLINE"}',(select (receipt->>'entity_id')::uuid from applications where label='applied'),1))$$,
  'P0001','APPLICATION_VERSION_CHANGED','stale application response cannot overwrite a shortlist');
select pg_temp.actor('60500000-0000-4000-8000-000000000001','casting.respondToApplication');
select is(command.casting_respond_to_application(pg_temp.request('casting.respondToApplication','{"action":"WITHDRAW"}',
  (select (receipt->>'entity_id')::uuid from applications where label='applied'),2))->>'state','WITHDRAWN','model can withdraw own application');
select throws_ok($$select command.casting_respond_to_application(pg_temp.request('casting.respondToApplication',
  '{"action":"DECLINE"}',(select (receipt->>'entity_id')::uuid from applications where label='invite'),1))$$,
  'P0001','APPLICATION_PERMISSION_REQUIRED','model cannot decline another model invitation');
select pg_temp.actor('60500000-0000-4000-8000-000000000002','casting.respondToApplication');
select is(command.casting_respond_to_application(pg_temp.request('casting.respondToApplication','{"action":"DECLINE"}',
  (select (receipt->>'entity_id')::uuid from applications where label='invite'),1))->>'state','DECLINED','invited model can decline the invitation');
select is((select count(*) from public.resource_reservations)+(select count(*) from public.model_busy_slots),0::bigint,
  'applications and invitations do not reserve resources or model time');

select ok(not has_table_privilege('authenticated','public.casting_applications','select')
  and not has_table_privilege('anon','public.v_model_casting_applications','select'),
  'applications have no raw or anonymous read access');
set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_model_casting_applications),1::bigint,'model can track only her own applications');
select is((select count(*) from public.v_brand_casting_applications),0::bigint,'a model cannot read brand application lists');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000004';
select is((select count(*) from public.v_brand_casting_applications),0::bigint,'manager without the relevant scope sees no applications');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_brand_casting_applications),2::bigint,'brand owner can review the applications for her castings');
reset role;

select * from finish();
rollback;
