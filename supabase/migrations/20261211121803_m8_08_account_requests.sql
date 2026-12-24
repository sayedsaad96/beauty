create table private.account_data_export_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  requested_at timestamptz not null default now(),
  fulfilled_at timestamptz check (fulfilled_at >= requested_at)
);

create index account_data_export_requests_user_idx on private.account_data_export_requests(user_id);
alter table private.account_data_export_requests enable row level security;
revoke all on private.account_data_export_requests from public, anon, authenticated, service_role, edge_command;

create function command.account_request_data_export(p_request jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  scope constant text := 'account.requestDataExport';
  actor uuid := command._require_authenticated_actor(scope);
  fields constant text[] := array['command', 'request_id', 'idempotency_key', 'aggregate_id', 'expected_version', 'payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  request_id uuid;
  idem_key uuid;
  export_id uuid;
  audit_id uuid;
  result jsonb;
begin
  if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields)
    or p_request - fields <> '{}'::jsonb or p_request->>'command' is distinct from scope
    or coalesce(p_request->>'request_id', '') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key', '') !~* uuid_pattern
    or p_request->'aggregate_id' is distinct from 'null'::jsonb
    or p_request->'expected_version' is distinct from 'null'::jsonb
    or p_request->'payload' is distinct from '{}'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPORT_REQUEST');
  end if;

  request_id := (p_request->>'request_id')::uuid;
  idem_key := (p_request->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor, scope, idem_key,
    encode(sha256(convert_to('{}', 'UTF8')), 'hex'));
  if result is not null then return result; end if;

  -- Share the profile lock used by deletion and other account mutations.
  perform 1 from public.profiles where user_id = actor for no key update;
  perform command._assert_active_actor(actor);
  perform command._rate_limit(scope || ':' || actor::text, 60, 60);

  insert into private.account_data_export_requests (user_id) values (actor) returning id into export_id;
  audit_id := command._audit(request_id, actor, 'USER', scope, 'account_data_export_request', export_id,
    null, null, null, jsonb_build_object('state', 'REQUESTED', 'version', 1));
  result := jsonb_build_object('request_id', request_id, 'entity_id', export_id, 'state', 'REQUESTED',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id);
  perform command._idempotency_end(actor, scope, idem_key, result);
  return result;
end;
$$;

revoke all on function command.account_request_data_export(jsonb) from public, anon, authenticated, service_role, edge_command;
grant execute on function command.account_request_data_export(jsonb) to edge_command;
