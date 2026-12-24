begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select plan(11);

create function pg_temp.export_request(payload jsonb default '{}'::jsonb)
returns jsonb language sql as $$
  select jsonb_build_object('command', 'account.requestDataExport',
    'request_id', gen_random_uuid(), 'idempotency_key', '80800000-0000-4000-8000-000000000003',
    'aggregate_id', null, 'expected_version', null, 'payload', payload);
$$;

insert into auth.users (id, raw_user_meta_data) values
  ('80800000-0000-4000-8000-000000000001', '{}'),
  ('80800000-0000-4000-8000-000000000002', '{}');

select has_function('command', 'account_request_data_export', array['jsonb']);
select ok(not has_function_privilege('anon', to_regprocedure('command.account_request_data_export(jsonb)'), 'execute')
  and not has_function_privilege('authenticated', to_regprocedure('command.account_request_data_export(jsonb)'), 'execute')
  and has_function_privilege('edge_command', to_regprocedure('command.account_request_data_export(jsonb)'), 'execute'),
  'only the Edge gateway gets client command execution privileges');
select throws_like($$select command.account_request_data_export(pg_temp.export_request())$$,
  '%COMMAND_CONTEXT%', 'AT-42 export requires a scoped command context');

select set_config('beauty.command_context', jsonb_build_object(
  'principal_kind', 'authenticated', 'actor_id', '80800000-0000-4000-8000-000000000001',
  'aal', 'aal1', 'scope', 'account.requestDataExport', 'transaction_id', pg_current_xact_id()::text)::text, true);

select throws_ok($$select command.account_request_data_export(pg_temp.export_request('{"user_id":"80800000-0000-4000-8000-000000000002"}'))$$,
  'P0001', 'INVALID_EXPORT_REQUEST', 'AT-42 clients cannot supply another account as the requester');
create temporary table export_response as
select command.account_request_data_export(pg_temp.export_request()) as response;
select is((select response->>'state' from export_response), 'REQUESTED', 'export returns the recorded state');
select is(command.account_request_data_export(pg_temp.export_request()), (select response from export_response),
  'AT-42 retry returns the same request, entity and audit IDs');
select is((select count(*) from private.account_data_export_requests where user_id = '80800000-0000-4000-8000-000000000001'),
  1::bigint, 'a retry persists a single private export request');
select is((select count(*) from public.audit_events where action_code = 'account.requestDataExport'
    and target_id = (select (response->>'entity_id')::uuid from export_response)),
  1::bigint, 'one audit event references the recorded export');
select ok(not has_table_privilege('anon', 'private.account_data_export_requests', 'select')
  and not has_table_privilege('authenticated', 'private.account_data_export_requests', 'select')
  and not has_table_privilege('edge_command', 'private.account_data_export_requests', 'select'),
  'AT-42 request records remain private');

update public.profiles set account_status = 'DELETION_PENDING' where user_id = '80800000-0000-4000-8000-000000000001';
select is(command.account_request_data_export(pg_temp.export_request()), (select response from export_response),
  'AT-42 a completed export replays after deletion is requested');
select throws_ok($$select command.account_request_data_export(pg_temp.export_request() || jsonb_build_object('idempotency_key', gen_random_uuid()))$$,
  'P0001', 'ACTOR_INACTIVE', 'inactive accounts cannot submit additional requests');

select * from finish();
rollback;
