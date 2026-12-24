begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
insert into auth.users(id,raw_user_meta_data) values
  ('80300000-0000-4000-8000-000000000001','{}'),
  ('80300000-0000-4000-8000-000000000002','{}');
create function pg_temp.preferences(payload jsonb, version int default 1,
  idem uuid default gen_random_uuid()) returns jsonb language sql
as $$ select jsonb_build_object('command','retention.updatePreferences','aggregate_id',null,
  'request_id',gen_random_uuid(),'expected_version',version,'idempotency_key',idem,'payload',payload) $$;
select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
  'actor_id','80300000-0000-4000-8000-000000000001','aal','aal1','scope','retention.updatePreferences',
  'transaction_id',pg_current_xact_id()::text)::text,true);
select throws_ok($$select command.retention_update_preferences(pg_temp.preferences('{"booking_transactional":false}'))$$,
  'P0001','MANDATORY_NOTIFICATION_PREFERENCES','booking alerts cannot be disabled');
select throws_ok($$select command.retention_update_preferences(pg_temp.preferences('{"safety_alerts":false}'))$$,
  'P0001','MANDATORY_NOTIFICATION_PREFERENCES','safety alerts cannot be disabled');
select throws_ok($$select command.retention_update_preferences(pg_temp.preferences('{"quiet_hours_start":"22:00"}'))$$,
  'P0001','INVALID_QUIET_HOURS','quiet hours must be submitted together');
select throws_ok($$select command.retention_update_preferences(pg_temp.preferences('{"user_id":"80300000-0000-4000-8000-000000000002"}'))$$,
  'P0001','INVALID_PREFERENCES','no caller-supplied preference owner');
create temp table preference_update as
select pg_temp.preferences('{"collaboration_operational":false,"quiet_hours_start":"22:00","quiet_hours_end":"07:00",
  "rebook_reminders_opt_in":true,"weekly_marketing_cap":0}') as req;
create temp table preference_result as
select command.retention_update_preferences(req) response from preference_update;
select is((select response->>'state' from preference_result),'UPDATED','preference update returns state');
select is((select command.retention_update_preferences(req) from preference_update),
  (select response from preference_result),'identical retries return the original audit and version');
select ok((select not collaboration_operational and rebook_reminders_opt_in and booking_transactional and safety_alerts
  and not marketing_opt_in and quiet_hours_start='22:00'::time and quiet_hours_end='07:00'::time and weekly_marketing_cap=0
  from public.engagement_preferences where user_id='80300000-0000-4000-8000-000000000001'),
  'requested settings were persisted with locked alerts and default marketing off');
select is((select version from public.engagement_preferences where user_id='80300000-0000-4000-8000-000000000002'),1,
  'a second user is unaffected');
select throws_ok($$select command.retention_update_preferences(pg_temp.preferences('{"marketing_opt_in":true}'))$$,
  'P0001','PREFERENCES_VERSION_CHANGED','stale version cannot overwrite a later update');

insert into public.user_consents(user_id,consent_type,granted,granted_at,source)
values ('80300000-0000-4000-8000-000000000001','ANALYTICS',true,now(),'fixture');
select lives_ok($$select command.retention_update_preferences(pg_temp.preferences(
  '{"quiet_hours_start":null,"quiet_hours_end":null,"analytics":{"enabled":false}}',2))$$,
  'a user can revoke consent and clear the window');
select ok((select revoked_at is not null from public.user_consents
  where user_id='80300000-0000-4000-8000-000000000001'),'prior analytics consent was revoked');
select ok((select quiet_hours_start is null and quiet_hours_end is null from public.engagement_preferences
  where user_id='80300000-0000-4000-8000-000000000001'),'quiet hours cleared');
select ok(not has_function_privilege('authenticated','command.retention_update_preferences(jsonb)','EXECUTE'),
  'preferences are available through the Edge gateway');
select * from finish();
rollback;
