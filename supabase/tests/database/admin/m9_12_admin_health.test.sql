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

create function pg_temp.uid(n integer) returns uuid language sql immutable as $$
  select ('90900000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.login(n integer,aal text default 'aal2') returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub',pg_temp.uid(n)::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',pg_temp.uid(n),'role','authenticated','aal',aal)::text,true);
end;
$$;
create function pg_temp.ctx(scope text,n integer default 1,age interval default interval '0') returns void language plpgsql as $$
begin
  perform set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',pg_temp.uid(n),
    'scope',scope,'aal','aal2','verified_mfa_time',to_char((clock_timestamp()-age) at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
    'transaction_id',pg_current_xact_id()::text)::text,true);
end;
$$;
create function pg_temp.req(cmd text,target uuid,v integer,payload jsonb) returns jsonb language sql as $$
  select jsonb_build_object('command',cmd,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',v,'payload',payload);
$$;

grant execute on function pg_temp.uid(integer),pg_temp.login(integer,text) to authenticated;
select pg_temp.ctx('admin.setFlag');
select command.admin_set_flag(pg_temp.req('admin.setFlag',id,version,'{"enabled":false,"reason_text":"private_marker"}'))
from public.feature_flags where key='model_registration_enabled' and environment='dev';
select pg_temp.ctx('admin.setConfig');
select command.admin_set_config(pg_temp.req('admin.setConfig',null,1,
  '{"key":"booking_request_ttl_hours","value":48,"reason_text":"private_marker"}'));

insert into public.audit_events(id,request_id,actor_user_id,actor_kind,action_code,target_type,target_id,
  reason_code,reason_text,before,after,created_at)
select pg_temp.uid(n),pg_temp.uid(n+10),pg_temp.uid(1),'ADMIN','test.health','user',pg_temp.uid(2),
  'private_marker','private_marker','{"phone":"private_marker","state":"ACTIVE","nested":{"email":"private_marker"}}',
  '{"status":"private_marker","version":2,"value":"private_marker"}',now()
from generate_series(50,51) n;
insert into private.outbox_events(id,event_type,aggregate_type,aggregate_id,payload,status,attempts,last_error)
select pg_temp.uid(n),'test.health','user',pg_temp.uid(2),'{"phone":"private_marker"}','DEAD',7,'private_marker'
from generate_series(70,71) n;
insert into private.otp_events(event_ref,outcome,is_test,occurred_at) values
  (repeat('a',64),'FAILED',false,now()),(repeat('b',64),'FAILED',true,now()),
  (repeat('c',64),'FAILED',false,now()-interval '25 hours');
insert into private.command_idempotency(actor_id,command,idempotency_key,request_fingerprint,response)
values (pg_temp.uid(1),'booking.confirm',pg_temp.uid(61),'test',
  '{"error":{"code":"SLOT_UNAVAILABLE"},"alternatives":["private_marker"]}');
insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id)
values(pg_temp.uid(80),'M9-12-REPORT','REPORT','HIGH','USER',pg_temp.uid(1));
insert into public.content_reports(reporter_user_id,target_type,target_id,reason_code,note,moderation_case_id)
values(pg_temp.uid(2),'USER',pg_temp.uid(1),'PRIVACY','private_marker',pg_temp.uid(80));

select ok(not has_function_privilege('authenticated','command.admin_retry_outbox(jsonb)','EXECUTE')
  and has_function_privilege('edge_command','command.admin_retry_outbox(jsonb)','EXECUTE'),
  'retry is restricted to the command boundary');
set local role authenticated;
select pg_temp.login(1,'aal1');
select is(public.admin_audit_search(),'[]'::jsonb,'AAL1 Owner has no audit access');
select ok(not exists(select from public.v_admin_health_overview)
  and not exists(select from public.v_admin_health_cron) and not exists(select from public.v_admin_health_dead_letters)
  and not exists(select from public.v_admin_safety_weekly) and not exists(select from public.v_admin_safety_monthly),
  'AAL1 hides all operations dashboards');
select pg_temp.login(3);
select is(jsonb_array_length(public.admin_audit_search(p_action=>'test.health')),2,'Trust Safety can search with AUDIT_READ');
select is((select count(*) from public.v_admin_health_overview),1::bigint,'Trust Safety sees health aggregates');
select is((select count(*) from public.v_admin_health_dead_letters),0::bigint,'Trust Safety cannot list individual dead letters');
select throws_ok('select * from public.audit_events','42501',null,'Trust Safety cannot read raw audit rows');

select pg_temp.login(1);
select throws_ok('select * from public.audit_events','42501',null,'even Owner cannot read raw audit rows');
select ok(not has_table_privilege('authenticated','public.audit_events','UPDATE,DELETE,TRUNCATE'),
  'audit search grants no mutation privileges');
select is(public.admin_audit_search(pg_temp.uid(1),'test.health',pg_temp.uid(2),now(),now()+interval '1 second',
  pg_temp.uid(60))#>>'{0,id}',pg_temp.uid(50)::text,'actor, action, target, inclusive start and request filters intersect');
select is(public.admin_audit_search(p_action=>'test.health',p_to=>now()),'[]'::jsonb,'end date is exclusive');
select is(public.admin_audit_search(p_action=>'test.health',p_actor=>pg_temp.uid(3)),'[]'::jsonb,'other actors excluded');
select is(public.admin_audit_search(p_action=>'test.health',p_target=>pg_temp.uid(1)),'[]'::jsonb,'other targets excluded');
select is(public.admin_audit_search(p_action=>'test.health',p_limit=>1)->0->>'id',pg_temp.uid(51)::text,
  'newest id wins timestamp ties');
select is(jsonb_array_length(public.admin_audit_search(p_action=>'test.health',p_limit=>1)),1,'page size enforced');
select is(public.admin_audit_search(p_action=>'test.health',p_before_at=>now(),p_before_id=>pg_temp.uid(51))->0->>'id',
  pg_temp.uid(50)::text,'exclusive cursor retains the next tied event');
select throws_ok('select public.admin_audit_search(p_before_at=>now())','P0001','INVALID_AUDIT_FILTER','partial cursor rejected');
select ok(a->'before'='{"state":"ACTIVE"}' and a->'after'='{"version":2}' and a->>'has_reason'='true'
  and not a ?| array['reason_text','reason_code'] and a::text not like '%private_marker%',
  'only approved snapshot fields survive and free text is hidden')
from (select public.admin_audit_search(p_request=>pg_temp.uid(60))->0 a) q;
select ok(a @> '{"before":{"enabled":true,"version":1},"after":{"key":"model_registration_enabled","enabled":false,"version":2}}'
  and a::text not like '%private_marker%', 'M9-11 real flag transition survives sanitization')
from (select public.admin_audit_search(p_action=>'admin.setFlag',p_actor=>pg_temp.uid(1))->0 a) q;
select ok(a @> '{"before":{"value":24,"version":1},"after":{"key":"booking_request_ttl_hours","value":48,"version":2}}'
  and a::text not like '%private_marker%', 'M9-11 real numeric config transition survives sanitization')
from (select public.admin_audit_search(p_action=>'admin.setConfig',p_actor=>pg_temp.uid(1))->0 a) q;

select is((select metrics->'otp_24h' from public.v_admin_health_overview),
  '{"sent":0,"failed":1,"rate_limited":0}'::jsonb,'OTP aggregates omit test, stale events and event identifiers');
select is((select metrics->>'booking_conflicts_24h' from public.v_admin_health_overview),
  '1','persisted slot conflicts contribute one count per command');
select is((select metrics->'cost_estimates_egp' from public.v_admin_health_overview),
  '{"otp_24h":null,"tracked_storage_month":null}'::jsonb,'cost remains unavailable without unit rates');
select ok((select metrics#>>'{thresholds,dead_letters}'='1' and (metrics#>>'{outbox,dead_count}')::int>=2
  and metrics::text not like '%private_marker%' and metrics::text not like '%'||repeat('a',64)||'%'
  from public.v_admin_health_overview),'configured thresholds and aggregate outbox counts expose no payloads or identifiers');
select is((select count(*) from public.v_admin_health_dead_letters d where d.id in (pg_temp.uid(70),pg_temp.uid(71))
  and to_jsonb(d)-array['id','event_type','attempts','occurred_at']='{}'),2::bigint,'Owner gets retry metadata without payload or error');
select is((select array_agg(job_name order by job_name) from public.v_admin_health_cron),
  array['beauty-expiration-sweep','beauty-outbox-dispatch'],'only approved jobs are listed');
select ok(not exists(select from public.v_admin_health_cron j where
  to_jsonb(j)-array['job_name','active','last_started_at','last_finished_at','status']<>'{}'),
  'cron projection omits commands, connection details and return messages');
select ok((select metrics#>>'{reports_opened_by_severity,HIGH}'='1' and metrics::text not like '%private_marker%'
    from public.v_admin_safety_weekly where (now() at time zone 'Africa/Cairo')::date >= period_start
      and (now() at time zone 'Africa/Cairo')::date < period_end),
  'current week counts the high severity report without its note');
select ok((select metrics#>>'{reports_opened_by_severity,HIGH}'='1' and metrics::text not like '%private_marker%'
    from public.v_admin_safety_monthly where (now() at time zone 'Africa/Cairo')::date >= period_start
      and (now() at time zone 'Africa/Cairo')::date < period_end),
  'current month counts the high severity report without its note');
reset role;

create temp table retry as select pg_temp.req('admin.retryOutbox',pg_temp.uid(70),null,
  '{"reason_text":"private_marker"}') req;
select pg_temp.ctx('admin.retryOutbox',3);
select throws_ok('select command.admin_retry_outbox(req) from retry','P0001','OWNER_REQUIRED','AUDIT_READ alone cannot retry');
select pg_temp.ctx('admin.retryOutbox',1,interval '6 minutes');
select throws_ok('select command.admin_retry_outbox(req) from retry','P0001','RECENT_MFA_REQUIRED','retry requires fresh MFA');
select pg_temp.ctx('admin.retryOutbox');
select throws_ok($$select command.admin_retry_outbox(jsonb_set(req,'{payload,reason_text}','"  "')) from retry$$,
  'P0001','INVALID_OUTBOX_RETRY','empty retry reason denied');
create temp table retried as select command.admin_retry_outbox(req) response from retry;
select is((select command.admin_retry_outbox(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from retry),
  (select response from retried),'replay returns the original receipt');
select throws_ok($$select command.admin_retry_outbox(jsonb_set(req,'{aggregate_id}',to_jsonb(pg_temp.uid(71)))) from retry$$,
  'P0001','IDEMPOTENCY_KEY_REUSED','a replay cannot retarget another letter');
select throws_ok($$select command.admin_retry_outbox(jsonb_set(req,'{idempotency_key}',to_jsonb(gen_random_uuid()))) from retry$$,
  'P0001','OUTBOX_EVENT_NOT_DEAD','a second independent attempt cannot reset pending work');
select ok((select status='PENDING' and attempts=0 and last_error is null and payload->>'phone'='private_marker'
  from private.outbox_events where id=pg_temp.uid(70)) and
  (select status='DEAD' and attempts=7 from private.outbox_events where id=pg_temp.uid(71)),
  'only the selected event resets and the original payload is preserved');
select is((select count(*) from public.audit_events where action_code='admin.retryOutbox' and target_id=pg_temp.uid(70)
  and actor_user_id=pg_temp.uid(1) and reason_text='private_marker' and before->>'status'='DEAD' and after->>'status'='PENDING'),
  1::bigint,'one retry creates one reasoned audit row');
select throws_ok($$update public.audit_events set reason_text=null where target_id=pg_temp.uid(70)$$,
  'P0001','AUDIT_APPEND_ONLY','even privileged updates cannot rewrite the audit trail');
select throws_ok($$delete from public.audit_events where target_id=pg_temp.uid(70)$$,
  'P0001','AUDIT_APPEND_ONLY','even privileged deletes cannot erase the audit trail');

update public.admin_permission_grants set revoked_at=now() where user_id=pg_temp.uid(3) and permission='AUDIT_READ';
set local role authenticated;
select pg_temp.login(3);
select is(public.admin_audit_search(),'[]'::jsonb,'moderator loses search immediately after revocation');
select ok(not exists(select from public.v_admin_health_overview) and not exists(select from public.v_admin_health_cron)
  and not exists(select from public.v_admin_health_dead_letters) and not exists(select from public.v_admin_health_outbox)
  and not exists(select from public.v_admin_safety_weekly) and not exists(select from public.v_admin_safety_monthly),
  'moderation alone grants no dashboard access');
reset role;
select * from finish();
rollback;
