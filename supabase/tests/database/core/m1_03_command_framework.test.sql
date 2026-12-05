begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
-- On hosted PostgreSQL the role creator can have ADMIN without SET.
do $$
begin
  if not pg_has_role(current_user, 'edge_command', 'SET') then
    grant edge_command to current_user with set true;
  end if;
end;
$$;
select no_plan();

-- Switch roles only inside the probe so pgTAP itself retains its privileges.
create function pg_temp.command_probe(client_role name, statement text,
  out result_state text, out result_value text, out result_message text, out result_detail text)
returns record language plpgsql as $$
declare original_role name := current_user;
begin
  execute format('set local role %I', client_role);
  begin
    execute statement into result_value;
    result_state := '00000';
  exception when others then
    get stacked diagnostics result_state = returned_sqlstate,
      result_message = message_text, result_detail = pg_exception_detail;
  end;
  execute format('set local role %I', original_role);
end;
$$;

insert into auth.users (id, phone, raw_user_meta_data)
values ('10300000-0000-4000-8000-000000000001', null, '{}');

create function pg_temp.ping_request(request_id uuid, key_id uuid,
  expected integer default null, body jsonb default '{}'::jsonb)
returns jsonb language sql immutable as $$
  select jsonb_build_object('command', 'system.ping', 'request_id', request_id,
    'idempotency_key', key_id, 'aggregate_id', null,
    'expected_version', expected, 'payload', body)
$$;
create function pg_temp.set_context(context jsonb) returns text language sql as $$
  select set_config('beauty.command_context', context::text, true)
$$;
create function pg_temp.good_context() returns jsonb language sql as $$
  select jsonb_build_object('principal_kind', 'authenticated',
    'actor_id', '10300000-0000-4000-8000-000000000001', 'aal', 'aal1',
    'scope', 'system.ping', 'transaction_id', pg_current_xact_id()::text)
$$;
select pg_temp.set_context(pg_temp.good_context());

select ok(has_function_privilege('edge_command', 'command.system_ping(jsonb)', 'execute'), 'edge can execute ping');
select ok(not has_function_privilege('authenticated', 'command.system_ping(jsonb)', 'execute'), 'authenticated cannot directly execute ping');
select is((select result_state from pg_temp.command_probe('authenticated', $$select command.system_ping('{}'::jsonb)$$)), '42501', 'authenticated direct call is denied');
select ok(not exists(select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'command' and p.proname like '\_%' escape '\'
    and (has_function_privilege('authenticated', p.oid, 'execute') or has_function_privilege('edge_command', p.oid, 'execute'))),
  'internal command helpers are not executable by clients or edge');

-- Context is supplied by the trusted harness, never by a client.
select set_config('beauty.command_context', '', true);
select is((select result_detail from pg_temp.command_probe('edge_command', $$select command.system_ping('{}'::jsonb)$$)), 'UNAUTHENTICATED', 'missing context is rejected');
select set_config('beauty.command_context', '{bad', true);
select is((select result_detail from pg_temp.command_probe('edge_command', $$select command.system_ping('{}'::jsonb)$$)), 'UNAUTHENTICATED', 'malformed context is rejected');
select pg_temp.set_context(pg_temp.good_context() || '{"transaction_id":"0"}'::jsonb);
select is((select result_detail from pg_temp.command_probe('edge_command', $$select command.system_ping('{}'::jsonb)$$)), 'UNAUTHENTICATED', 'stale transaction context is rejected');
select pg_temp.set_context(pg_temp.good_context() || jsonb_build_object('transaction_id', pg_current_xact_id()::text::numeric));
select is((select result_detail from pg_temp.command_probe('edge_command', $$select command.system_ping('{}'::jsonb)$$)), 'UNAUTHENTICATED', 'transaction ID must be a string');
select pg_temp.set_context(pg_temp.good_context() || '{"aal":"aal2","verified_mfa_time":"now"}'::jsonb);
select is((select result_detail from pg_temp.command_probe('edge_command', $$select command.system_ping('{}'::jsonb)$$)), 'UNAUTHENTICATED', 'MFA evidence must be a verified timestamp');
select pg_temp.set_context(pg_temp.good_context() || '{"principal_kind":"anonymous"}'::jsonb);
select is((select result_detail from pg_temp.command_probe('edge_command', $$select command.system_ping('{}'::jsonb)$$)), 'UNAUTHENTICATED', 'anonymous context is rejected');
select pg_temp.set_context(pg_temp.good_context() || '{"scope":"other"}'::jsonb);
select is((select result_detail from pg_temp.command_probe('edge_command', $$select command.system_ping('{}'::jsonb)$$)), 'UNAUTHENTICATED', 'wrong scope is rejected');
select pg_temp.set_context(pg_temp.good_context());

create temporary table ping_results (response jsonb);
insert into ping_results select result_value::jsonb from pg_temp.command_probe('edge_command',
  $$select command.system_ping('{"command":"system.ping","request_id":"10300000-0000-4000-8000-000000000101","idempotency_key":"10300000-0000-4000-8000-000000000201","aggregate_id":null,"expected_version":1,"payload":{"x":1}}'::jsonb)$$);
select is((select response->>'state' from ping_results), 'OK', 'ping succeeds');
select is((select response->>'entity_id' from ping_results), '10300000-0000-4000-8000-000000000001', 'ping identifies the authenticated profile');
select is((select (response->>'version')::integer from ping_results), (select version from public.profiles where user_id = '10300000-0000-4000-8000-000000000001'), 'ping returns current profile version');
select ok((select response ?& array['request_id','entity_id','state','version','next_action','audit_event_id'] and (select count(*) from jsonb_object_keys(response)) = 6 from ping_results), 'ping returns the six-field success envelope');
select is((select count(*) from private.command_idempotency), 1::bigint, 'AT-50 first command stores one idempotency record');
select is((select count(*) from private.outbox_events), 1::bigint, 'AT-50 first command emits one outbox event');
select is((select count(*) from public.audit_events), 1::bigint, 'AT-42 first command writes one audit event');
create temporary table initial_bucket as select to_jsonb(b) as row from private.rate_limit_buckets b;

-- A new transport request ID is not part of the semantic fingerprint.
update public.profiles set display_name = 'Version changed' where user_id = '10300000-0000-4000-8000-000000000001';
select is(command.system_ping(pg_temp.ping_request('10300000-0000-4000-8000-000000000102', '10300000-0000-4000-8000-000000000201', 1, '{"x":1}'::jsonb)),
  (select response from ping_results), 'AT-50 replay returns original response before version check');
select is((select count(*) from private.outbox_events), 1::bigint, 'AT-50 replay creates no second outbox event');
select is((select count(*) from public.audit_events), 1::bigint, 'AT-50 replay creates no second audit event');
select ok(not exists ((select to_jsonb(b) from private.rate_limit_buckets b except select row from initial_bucket)
  union all (select row from initial_bucket except select to_jsonb(b) from private.rate_limit_buckets b)), 'AT-50 replay consumes no rate limit');
select is((select result_state || '|' || result_message || '|' || result_detail from pg_temp.command_probe(current_user,
  $$select command.system_ping(pg_temp.ping_request('10300000-0000-4000-8000-000000000103','10300000-0000-4000-8000-000000000201',1,'{"x":2}'))$$)),
  'P0001|IDEMPOTENCY_KEY_REUSED|VALIDATION_ERROR', 'AT-50 changed payload rejects key reuse');
select is((select result_state || '|' || result_message || '|' || result_detail from pg_temp.command_probe(current_user,
  $$select command.system_ping(pg_temp.ping_request('10300000-0000-4000-8000-000000000103','10300000-0000-4000-8000-000000000201',2,'{"x":1}'))$$)),
  'P0001|IDEMPOTENCY_KEY_REUSED|VALIDATION_ERROR', 'AT-50 changed version rejects key reuse');

-- Authorization is rechecked even for a previously successful replay.
insert into public.account_restrictions (subject_type, subject_id, scope, reason_code, starts_at)
values ('USER', '10300000-0000-4000-8000-000000000001', 'ACCOUNT', 'm103-test', now() - interval '1 minute');
select isnt((select result_state from pg_temp.command_probe(current_user,
  $$select command.system_ping(pg_temp.ping_request('10300000-0000-4000-8000-000000000104','10300000-0000-4000-8000-000000000201',1,'{"x":1}'))$$)), '00000', 'current account restriction blocks replay');
update public.account_restrictions set ends_at = now() where reason_code = 'm103-test';
update public.profiles set account_status = 'SUSPENDED' where user_id = '10300000-0000-4000-8000-000000000001';
select isnt((select result_state from pg_temp.command_probe(current_user,
  $$select command.system_ping(pg_temp.ping_request('10300000-0000-4000-8000-000000000104','10300000-0000-4000-8000-000000000201',1,'{"x":1}'))$$)), '00000', 'inactive profile blocks replay');
update public.profiles set account_status = 'ACTIVE' where user_id = '10300000-0000-4000-8000-000000000001';

select lives_ok($$select command._require_version('public.profiles'::regclass, '10300000-0000-4000-8000-000000000001', (select version from public.profiles where user_id = '10300000-0000-4000-8000-000000000001'))$$, 'version helper supports profiles user_id primary key');
select throws_ok($$select command._require_version('public.profiles'::regclass, '10300000-0000-4000-8000-000000000001', 99999)$$, 'P0001', null, 'version helper rejects stale version');
select lives_ok($$select command._rate_limit('m103-probe', 60, 1)$$, 'AT-42 rate limit allows first request');
select throws_ok($$select command._rate_limit('m103-probe', 60, 1)$$, 'P0001', null, 'AT-42 rate limit rejects excess request');
select throws_ok($$update public.audit_events set action_code = action_code$$, 'P0001', null, 'AT-42 audit update is blocked for owner');
select throws_ok($$delete from public.audit_events$$, 'P0001', null, 'AT-42 audit delete is blocked for owner');
select throws_ok($$truncate public.audit_events$$, 'P0001', null, 'AT-42 audit truncate is blocked for owner');
select * from finish();
rollback;
