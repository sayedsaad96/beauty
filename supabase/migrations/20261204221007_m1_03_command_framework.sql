create table private.command_idempotency (
  actor_id uuid not null,
  command text not null check (btrim(command) <> ''),
  idempotency_key uuid not null,
  request_fingerprint text not null check (btrim(request_fingerprint) <> ''),
  response jsonb check (jsonb_typeof(response) = 'object'),
  created_at timestamptz not null default now(),
  primary key (actor_id, command, idempotency_key)
);

create table private.outbox_events (
  id uuid primary key default gen_random_uuid(),
  event_type text not null check (btrim(event_type) <> ''),
  aggregate_type text not null check (btrim(aggregate_type) <> ''),
  aggregate_id uuid not null,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  occurred_at timestamptz not null default now(),
  available_at timestamptz not null default now(),
  attempts integer not null default 0 check (attempts >= 0),
  status text not null default 'PENDING' check (status in ('PENDING', 'PROCESSING', 'DONE', 'DEAD')),
  last_error text,
  created_at timestamptz not null default now()
);
create index outbox_pending_idx on private.outbox_events (available_at, id) where status = 'PENDING';

create table private.rate_limit_buckets (
  bucket_key text not null check (btrim(bucket_key) <> ''),
  window_start timestamptz not null,
  count integer not null check (count > 0),
  created_at timestamptz not null default now(),
  primary key (bucket_key, window_start)
);

-- The audit table is in public for the future staff RLS policy. It has no client grants.
create table public.audit_events (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null,
  actor_user_id uuid,
  actor_kind text not null check (actor_kind in ('USER', 'ADMIN', 'SYSTEM', 'PROVIDER')),
  action_code text not null check (btrim(action_code) <> ''),
  target_type text not null check (btrim(target_type) <> ''),
  target_id uuid not null,
  reason_code text,
  reason_text text,
  before jsonb check (jsonb_typeof(before) = 'object'),
  after jsonb check (jsonb_typeof(after) = 'object'),
  created_at timestamptz not null default now(),
  check ((actor_user_id is not null) = (actor_kind in ('USER', 'ADMIN')))
);
create index audit_events_request_idx on public.audit_events (request_id);

alter table private.command_idempotency enable row level security;
alter table private.outbox_events enable row level security;
alter table private.rate_limit_buckets enable row level security;
alter table public.audit_events enable row level security;
revoke all on private.command_idempotency, private.outbox_events, private.rate_limit_buckets,
  public.audit_events from public, anon, authenticated, service_role, edge_command;

create function private.reject_audit_event_change()
returns trigger language plpgsql set search_path = ''
as $$
begin
  perform public.raise_command_error('FORBIDDEN_SCOPE', 'AUDIT_APPEND_ONLY');
  return null;
end;
$$;
revoke all on function private.reject_audit_event_change() from public, anon, authenticated, service_role, edge_command;

create trigger audit_events_append_only before update or delete or truncate on public.audit_events
  for each statement execute function private.reject_audit_event_change();

create function command._idempotency_begin(p_actor uuid, p_command text, p_key uuid, p_fingerprint text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  stored private.command_idempotency%rowtype;
begin
  insert into private.command_idempotency (actor_id, command, idempotency_key, request_fingerprint)
  values (p_actor, p_command, p_key, p_fingerprint)
  on conflict (actor_id, command, idempotency_key) do nothing;

  if found then
    return null;
  end if;

  -- A separate statement sees the committed winner after waiting for its key.
  select * into stored from private.command_idempotency as i
  where i.actor_id = p_actor and i.command = p_command and i.idempotency_key = p_key
  for update;
  if not found then
    perform public.raise_command_error('CONFLICT_RETRY', 'IDEMPOTENCY_RESERVATION_LOST');
  end if;
  if stored.request_fingerprint is distinct from p_fingerprint then
    perform public.raise_command_error('VALIDATION_ERROR', 'IDEMPOTENCY_KEY_REUSED');
  end if;
  if stored.response is null then
    perform public.raise_command_error('CONFLICT_RETRY', 'IDEMPOTENCY_INCOMPLETE');
  end if;
  return stored.response;
end;
$$;

create function command._idempotency_end(p_actor uuid, p_command text, p_key uuid, p_response jsonb)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if jsonb_typeof(p_response) is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_IDEMPOTENCY_RESPONSE');
  end if;
  update private.command_idempotency as i set response = p_response
  where i.actor_id = p_actor and i.command = p_command and i.idempotency_key = p_key
    and i.response is null;
  if not found then
    perform public.raise_command_error('CONFLICT_RETRY', 'IDEMPOTENCY_RESERVATION_NOT_OPEN');
  end if;
end;
$$;

create function command._audit(
  p_request_id uuid, p_actor uuid, p_actor_kind text, p_action text, p_target_type text,
  p_target_id uuid, p_reason_code text, p_reason_text text, p_before jsonb, p_after jsonb
)
returns uuid language sql security definer set search_path = ''
as $$
  insert into public.audit_events (
    request_id, actor_user_id, actor_kind, action_code, target_type, target_id, reason_code, reason_text, before, after
  ) values (
    p_request_id, p_actor, p_actor_kind, p_action, p_target_type, p_target_id, p_reason_code, p_reason_text, p_before, p_after
  ) returning id;
$$;

create function command._outbox(
  p_event_type text, p_aggregate_type text, p_aggregate_id uuid, p_payload jsonb,
  p_available_at timestamptz default now()
)
returns uuid language sql security definer set search_path = ''
as $$
  insert into private.outbox_events (event_type, aggregate_type, aggregate_id, payload, available_at)
  values (p_event_type, p_aggregate_type, p_aggregate_id, p_payload, p_available_at)
  returning id;
$$;

create function command._rate_limit(p_bucket_key text, p_window_seconds integer, p_max integer)
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  consumed integer;
begin
  if p_bucket_key is null or btrim(p_bucket_key) = '' or p_window_seconds is null or p_window_seconds < 1
    or p_max is null or p_max < 1 then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RATE_LIMIT');
  end if;

  insert into private.rate_limit_buckets as bucket (bucket_key, window_start, count)
  values (p_bucket_key, date_bin(make_interval(secs => p_window_seconds), now(), 'epoch'::timestamptz), 1)
  on conflict (bucket_key, window_start) do update set count = bucket.count + 1
  where bucket.count < p_max
  returning count into consumed;
  if not found then
    perform public.raise_command_error('RATE_LIMITED', 'RATE_LIMIT_EXCEEDED');
  end if;
  return consumed;
end;
$$;

create function command._require_version(p_table regclass, p_id uuid, p_expected integer)
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  schema_name name;
  table_name name;
  key_name name;
  actual integer;
begin
  -- Internal commands pass a fixed relation, never a table name from the request.
  select n.nspname, c.relname, k.attname
  into schema_name, table_name, key_name
  from pg_namespace as n
  join pg_class as c on c.relnamespace = n.oid
  join pg_index as i on i.indrelid = c.oid and i.indisprimary and i.indisvalid and i.indnkeyatts = 1
  join pg_attribute as k on k.attrelid = c.oid and k.attnum = i.indkey[0] and k.atttypid = 'uuid'::regtype
  join pg_attribute as v on v.attrelid = c.oid and v.attname = 'version'
    and v.atttypid = 'integer'::regtype and v.attnotnull and not v.attisdropped
  where c.oid = p_table and n.nspname = 'public' and c.relkind in ('r', 'p');

  if not found then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_VERSIONED_AGGREGATE');
  end if;

  execute format('select version from %I.%I where %I = $1 for no key update', schema_name, table_name, key_name)
    into actual using p_id;
  if actual is null then
    perform public.raise_command_error('NOT_FOUND', 'AGGREGATE_NOT_FOUND');
  end if;
  if p_expected is not null and p_expected <> actual then
    perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
  end if;
  return actual;
end;
$$;

create function command._require_authenticated_actor(p_scope text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  ctx jsonb;
  actor_id uuid;
  mfa_time text;
begin
  -- The trusted Edge connection assigns the transaction ID before setting this
  -- GUC locally. A context left on a pooled session cannot authorize a later transaction.
  ctx := nullif(current_setting('beauty.command_context', true), '')::jsonb;
  if jsonb_typeof(ctx) is distinct from 'object' then
    perform public.raise_command_error('UNAUTHENTICATED', 'COMMAND_CONTEXT_REQUIRED');
  end if;
  if ctx->>'principal_kind' is distinct from 'authenticated'
    or ctx->>'scope' is distinct from p_scope
    or coalesce(ctx->>'aal', '') not in ('aal1', 'aal2')
    or jsonb_typeof(ctx->'transaction_id') is distinct from 'string'
    or ctx->>'transaction_id' is distinct from pg_current_xact_id_if_assigned()::text
    or jsonb_typeof(ctx->'actor_id') is distinct from 'string'
    or coalesce(jsonb_typeof(ctx->'verified_mfa_time'), 'null') not in ('null', 'string') then
    perform public.raise_command_error('UNAUTHENTICATED', 'INVALID_COMMAND_CONTEXT');
  end if;
  actor_id := (ctx->>'actor_id')::uuid;
  mfa_time := ctx->>'verified_mfa_time';
  if mfa_time is not null then
    if ctx->>'aal' <> 'aal2'
      or mfa_time !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$' then
      perform public.raise_command_error('UNAUTHENTICATED', 'INVALID_COMMAND_CONTEXT');
    end if;
    perform mfa_time::timestamptz;
  end if;
  return actor_id;
exception when data_exception then
  perform public.raise_command_error('UNAUTHENTICATED', 'INVALID_COMMAND_CONTEXT');
end;
$$;

create function command._assert_active_actor(p_actor uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  -- The framework can install after M0-07. User commands require M1-02 identity at runtime.
  if to_regclass('public.profiles') is null or to_regclass('public.account_restrictions') is null then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'ACTOR_INACTIVE');
  end if;
  if not exists (
    select 1 from public.profiles as p join auth.users as u on u.id = p.user_id
    where p.user_id = p_actor and p.account_status = 'ACTIVE' and u.deleted_at is null
  ) or exists (
    select 1 from public.account_restrictions as r
    where r.subject_type = 'USER' and r.subject_id = p_actor and r.scope = 'ACCOUNT'
      and r.starts_at <= now() and (r.ends_at is null or r.ends_at > now())
  ) then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'ACTOR_INACTIVE');
  end if;
end;
$$;

create function command.system_ping(p_request jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := command._require_authenticated_actor('system.ping');
  fields constant text[] := array['command', 'request_id', 'idempotency_key', 'aggregate_id', 'expected_version', 'payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  request_id uuid;
  idem_key uuid;
  aggregate_id uuid;
  expected_number numeric;
  expected_version integer;
  actual_version integer;
  fingerprint text;
  audit_id uuid;
  result jsonb;
begin
  perform command._assert_active_actor(actor);

  if jsonb_typeof(p_request) is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMAND_ENVELOPE');
  end if;
  if not (p_request ?& fields) or p_request - fields <> '{}'::jsonb
    or p_request->>'command' is distinct from 'system.ping'
    or coalesce(p_request->>'request_id', '') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key', '') !~* uuid_pattern
    or jsonb_typeof(p_request->'payload') is distinct from 'object'
    or jsonb_typeof(p_request->'expected_version') not in ('null', 'number')
    or (jsonb_typeof(p_request->'aggregate_id') <> 'null' and p_request->>'aggregate_id' !~* uuid_pattern) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMAND_ENVELOPE');
  end if;

  request_id := (p_request->>'request_id')::uuid;
  idem_key := (p_request->>'idempotency_key')::uuid;
  aggregate_id := (p_request->>'aggregate_id')::uuid;
  if aggregate_id is not null and aggregate_id <> actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'PING_ACTOR_MISMATCH');
  end if;
  expected_number := (p_request->>'expected_version')::numeric;
  if expected_number < 1 or expected_number > 2147483647 or expected_number <> trunc(expected_number) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPECTED_VERSION');
  end if;
  expected_version := expected_number::integer;

  -- The key and request ID identify the submission, not its business inputs.
  fingerprint := encode(sha256(convert_to(jsonb_build_object(
    'command', 'system.ping', 'aggregate_id', aggregate_id,
    'expected_version', expected_version, 'payload', p_request->'payload'
  )::text, 'UTF8')), 'hex');
  result := command._idempotency_begin(actor, 'system.ping', idem_key, fingerprint);
  if result is not null then
    return result;
  end if;

  actual_version := command._require_version('public.profiles'::regclass, actor, expected_version);
  perform command._assert_active_actor(actor);
  perform command._rate_limit('system.ping:' || actor::text, 60, 60);
  audit_id := command._audit(request_id, actor, 'USER', 'system.ping', 'profile', actor,
    null, null, null, jsonb_build_object('state', 'OK', 'version', actual_version));
  perform command._outbox('SYSTEM_PING', 'profile', actor, jsonb_build_object('audit_event_id', audit_id));

  result := jsonb_build_object(
    'request_id', request_id, 'entity_id', actor, 'state', 'OK', 'version', actual_version,
    'next_action', null, 'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, 'system.ping', idem_key, result);
  return result;
end;
$$;

revoke all on function command._idempotency_begin(uuid, text, uuid, text),
  command._idempotency_end(uuid, text, uuid, jsonb),
  command._audit(uuid, uuid, text, text, text, uuid, text, text, jsonb, jsonb),
  command._outbox(text, text, uuid, jsonb, timestamptz), command._rate_limit(text, integer, integer),
  command._require_version(regclass, uuid, integer), command._require_authenticated_actor(text),
  command._assert_active_actor(uuid), command.system_ping(jsonb)
  from public, anon, authenticated, service_role, edge_command;
grant execute on function command.system_ping(jsonb) to edge_command;

comment on function command._idempotency_begin(uuid, text, uuid, text) is
  'Reserves an actor, command and key in the calling transaction, or returns its matching completed response.';
comment on function command._idempotency_end(uuid, text, uuid, jsonb) is
  'Finalizes the open reservation before commit. An already recorded response is immutable.';
comment on function command._audit(uuid, uuid, text, text, text, uuid, text, text, jsonb, jsonb) is
  'Appends a minimized audit snapshot supplied by a trusted command. Pass only the fields needed for review.';
comment on function command._outbox(text, text, uuid, jsonb, timestamptz) is
  'Enqueues an event in the same transaction as the command that produced it.';
comment on function command._rate_limit(text, integer, integer) is
  'Atomically consumes one request in a UTC-aligned fixed window. Use a stable window per bucket key.';
comment on function command._require_version(regclass, uuid, integer) is
  'Locks one public aggregate by its single UUID primary key and returns its version. Null expected version reads the locked current version.';
comment on function command._require_authenticated_actor(text) is
  'Reads beauty.command_context set locally by the Edge gateway after verification. Requires principal_kind authenticated, actor_id, aal, scope and transaction_id as the string from pg_current_xact_id() on the current connection. Verified MFA time is optional and requires aal2.';
comment on function command._assert_active_actor(uuid) is
  'Checks the M1-02 identity record and current account restrictions for a verified actor.';
comment on function command.system_ping(jsonb) is
  'Executes the diagnostic user command with the M1-02 profile, audit, outbox and idempotency in one transaction.';
