begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant usage on schema extensions to authenticated;
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m9_09_promotions_http.sql
\ir ../../../seed/config_defaults.sql

insert into private.flag_installation(singleton,environment) values(true,'dev');

create function pg_temp.iso(p_at timestamptz) returns text language sql as $$
  select to_char(p_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"');
$$;
create function pg_temp.ctx(p_scope text,p_actor uuid default '90900000-0000-4000-8000-000000000001',
  p_delay interval default interval '0') returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',p_actor,
    'scope',p_scope,'aal','aal2','verified_mfa_time',pg_temp.iso(clock_timestamp()-p_delay),
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.req(p_cmd text,p_target uuid,p_version integer,p_payload jsonb) returns jsonb language sql as $$
  select jsonb_build_object('command',p_cmd,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',p_target,'expected_version',p_version,'payload',p_payload);
$$;
create function pg_temp.flag_req(p_target uuid,p_version integer,p_enabled boolean,p_reason text) returns jsonb language sql as $$
  select pg_temp.req('admin.setFlag',p_target,p_version,
    jsonb_build_object('enabled',p_enabled,'reason_text',p_reason));
$$;
create function pg_temp.config_req(p_key text,p_version integer,p_value jsonb,p_reason text) returns jsonb language sql as $$
  select pg_temp.req('admin.setConfig',null,p_version,
    jsonb_build_object('key',p_key,'value',p_value,'reason_text',p_reason));
$$;

create temp table flag_ids as
select key,id,version from public.feature_flags where environment='dev';
grant select on flag_ids to authenticated;

select ok(not has_function_privilege('authenticated','command.admin_set_flag(jsonb)','EXECUTE')
  and not has_function_privilege('authenticated','command.admin_set_config(jsonb)','EXECUTE'),
  'flags and configuration mutate only through the Edge command role');
select is((select value from public.app_config where key='billing_approved'),'false'::jsonb,
  'billing approval is installed false by default');
insert into public.feature_flags(key,environment,enabled,stage)
values ('test_future_billing_feature','dev',true,'BILLING_GATED');
select ok(not command._flag_enabled('test_future_billing_feature'),
  'runtime fails closed for a billing-gated row while approval is false');

select pg_temp.ctx('admin.setFlag','90900000-0000-4000-8000-000000000003');
select throws_ok($$select command.admin_set_flag(pg_temp.flag_req(
  (select id from flag_ids where key='model_registration_enabled'),1,false,'Moderator attempt'))$$,
  'P0001','ADMIN_PERMISSION_REQUIRED','Trust Safety cannot mutate flags');
select pg_temp.ctx('admin.setConfig','90900000-0000-4000-8000-000000000001',interval '6 minutes');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'booking_request_ttl_hours',1,'48'::jsonb,'Stale MFA attempt'))$$,
  'P0001','RECENT_MFA_REQUIRED','stale MFA cannot mutate configuration');

insert into public.feature_flags(key,environment,enabled,stage,client_visible)
values('model_registration_enabled','staging',false,'P0_CONFIG',true);
select pg_temp.ctx('admin.setFlag');
select throws_ok($$select command.admin_set_flag(pg_temp.flag_req(
  (select id from public.feature_flags where key='model_registration_enabled' and environment='staging'),1,true,'Wrong environment'))$$,
  'P0001','FLAG_ENVIRONMENT_MISMATCH','a local admin cannot mutate a different environment flag');
select throws_ok($$select command.admin_set_flag(pg_temp.flag_req(
  (select id from flag_ids where key='first_casting_review_required'),1,false,'Disable safety review'))$$,
  'P0001','FLAG_LOCKED','first-casting review remains locked on');
select throws_ok($$select command.admin_set_flag(pg_temp.flag_req(
  (select id from flag_ids where key='PORTFOLIO_VIDEO'),1,true,'Enable P1 video'))$$,
  'P0001','FLAG_LOCKED','P1 flags remain locked in a V1 build');
select throws_ok($$select command.admin_set_flag(pg_temp.flag_req(
  (select id from flag_ids where key='PAID_SUBSCRIPTIONS'),1,true,'Enable paid billing'))$$,
  'P0001','OD13_APPROVAL_REQUIRED','billing flag needs the OD-13 approval record');

-- A database operator may record the decision, but V1's hard gate still wins.
update public.app_config set value='true'::jsonb,version=version+1 where key='billing_approved';
select throws_ok($$select command.admin_set_flag(pg_temp.flag_req(
  (select id from flag_ids where key='PAID_SUBSCRIPTIONS'),1,true,'Try V1 billing after approval'))$$,
  'P0001','FLAG_LOCKED','paid subscriptions stay locked even after an approval value is present');

create temp table flag_change as
select req,command.admin_set_flag(req) response from (
  select pg_temp.flag_req((select id from flag_ids where key='model_registration_enabled'),1,false,
    'Pause model registration') req
) request;
grant select on flag_change to authenticated;
select is((select response->>'state' from flag_change),'UPDATED','editable installed flag updates');
select is((select response->>'version' from flag_change),'2','flag update advances revision');
select is((select command.admin_set_flag(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from flag_change),
  (select response from flag_change),'flag retry returns the stored response');
select throws_ok($$select command.admin_set_flag(pg_temp.flag_req(
  (select id from flag_ids where key='model_registration_enabled'),1,true,'Stale editor'))$$,
  'P0001','VERSION_CONFLICT','flag update rejects a stale revision');
select is((select enabled from public.public_flags where key='model_registration_enabled' and environment='dev'),false,
  'client-visible projection follows the committed flag');
select ok(not command._flag_enabled('model_registration_enabled'),
  'server resolver reads the installed dev flag after the update');
select is((select count(*) from public.audit_events where action_code='admin.setFlag'
  and target_id=(select id from flag_ids where key='model_registration_enabled')),1::bigint,
  'idempotent flag retry does not create a second audit event');

select pg_temp.ctx('admin.setConfig');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'billing_approved',2,'false'::jsonb,'Attempt to reset approval'))$$,
  'P0001','CONFIG_LOCKED','billing approval record is not console editable');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'trial_duration_days',1,'30'::jsonb,'Set a trial'))$$,
  'P0001','CONFIG_LOCKED','trial duration stays locked while OD-13 is open');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'missing_config',1,'1'::jsonb,'Unknown setting'))$$,
  'P0001','CONFIG_NOT_FOUND','unknown configuration keys are refused');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'retention_actor_salt',1,to_jsonb('x'::text),'Read secret'))$$,
  'P0001','CONFIG_NOT_FOUND','private retention salt is not an admin configuration');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'booking_request_ttl_hours',1,to_jsonb('24'::text),'Wrong type'))$$,
  'P0001','INVALID_CONFIG_VALUE','TTL rejects a string value');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'booking_request_ttl_hours',1,'1.5'::jsonb,'Fractional hours'))$$,
  'P0001','INVALID_CONFIG_VALUE','TTL rejects non-integer values');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'booking_request_ttl_hours',1,'0'::jsonb,'Too short'))$$,
  'P0001','INVALID_CONFIG_VALUE','TTL enforces its lower bound');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'booking_request_ttl_hours',1,'169'::jsonb,'Too long'))$$,
  'P0001','INVALID_CONFIG_VALUE','TTL enforces its upper bound');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'review_min_sample_for_average',1,'2'::jsonb,'Too few reviews'))$$,
  'P0001','INVALID_CONFIG_VALUE','review sample count enforces its lower bound');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'review_min_sample_for_average',1,'51'::jsonb,'Too many reviews'))$$,
  'P0001','INVALID_CONFIG_VALUE','review sample count enforces its upper bound');

create temp table config_change as
select req,command.admin_set_config(req) response from (
  select pg_temp.config_req('booking_request_ttl_hours',1,'48'::jsonb,'Pilot request lifetime') req
) request;
grant select on config_change to authenticated;
select is((select response->>'state' from config_change),'UPDATED','editable typed config updates');
select is((select response->>'version' from config_change),'2','config update advances revision');
select is((select command.admin_set_config(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from config_change),
  (select response from config_change),'config retry returns the stored response');
select throws_ok($$select command.admin_set_config(pg_temp.config_req(
  'booking_request_ttl_hours',1,'24'::jsonb,'Stale config editor'))$$,
  'P0001','VERSION_CONFLICT','config update rejects stale revision');
select is((select value from public.app_config where key='booking_request_ttl_hours'),'48'::jsonb,
  'config stores the typed numeric value');
select is((select count(*) from public.audit_events where action_code='admin.setConfig'
  and after->>'key'='booking_request_ttl_hours'),1::bigint,
  'idempotent config retry does not create a second audit event');
select is(command.admin_set_config(pg_temp.config_req('review_min_sample_for_average',1,'4'::jsonb,
  'Pilot review sample'))->>'state','UPDATED','review sample config accepts an in-range integer');
select is((select value from public.public_config where key='review_min_sample_for_average'),'4'::jsonb,
  'client-visible config projection follows an allowed update');

set local role authenticated;
set local request.jwt.claim.sub='90900000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90900000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select ok((select locked_reason is not null from public.v_admin_feature_flags
  where key='first_casting_review_required'), 'owner sees the effective reason for a locked safety flag');
select ok((select locked_reason is not null from public.v_admin_feature_flags
  where key='PORTFOLIO_VIDEO'), 'owner sees the effective V1 lock for a P1 flag');
select is((select count(*) from public.v_admin_app_config where key='retention_actor_salt'),0::bigint,
  'admin config view never exposes the private retention salt');
select ok((select value is null and version is null and locked_reason is not null
  from public.v_admin_app_config where key='trial_duration_days'),
  'trial duration is visibly locked and has no default');
set local request.jwt.claim.sub='90900000-0000-4000-8000-000000000003';
set local request.jwt.claims='{"sub":"90900000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2"}';
select is((select count(*) from public.v_admin_feature_flags),0::bigint,
  'Trust Safety cannot read flag administration view');
select is((select count(*) from public.v_admin_app_config),0::bigint,
  'Trust Safety cannot read config administration view');
reset role;

select * from finish();
rollback;
