create table private.staff_auth_operations (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid not null references auth.users(id),
  idempotency_key uuid not null,
  fingerprint text not null,
  action text not null check (action in ('invite','resetMfa')),
  reason_code text not null,
  email text,
  target_user_id uuid references auth.users(id),
  factor_ids uuid[] not null default '{}',
  created_at timestamptz not null default clock_timestamp(),
  lease_id uuid not null default gen_random_uuid(),
  lease_until timestamptz not null default (clock_timestamp() + interval '30 seconds'),
  response jsonb,
  unique (actor_id, idempotency_key)
);
create unique index staff_auth_invite_email_unique on private.staff_auth_operations(email) where action = 'invite';
create unique index staff_auth_pending_reset_unique on private.staff_auth_operations(target_user_id) where action = 'resetMfa' and response is null;
alter table private.staff_auth_operations enable row level security;
revoke all on private.staff_auth_operations from public, anon, authenticated, service_role, edge_command;
create table private.staff_mfa_state (
  user_id uuid primary key references auth.users(id),
  pending boolean not null,
  cutoff timestamptz not null
);
alter table private.staff_mfa_state enable row level security;
revoke all on private.staff_mfa_state from public, anon, authenticated, service_role, edge_command;

create or replace function authz._staff_mfa_reset_pending(p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from private.staff_mfa_state s where s.user_id = p_user and (
    s.pending or not exists (select 1 from auth.mfa_factors f where f.user_id = p_user
      and f.factor_type::text = 'totp' and f.status::text = 'verified' and f.created_at > s.cutoff)));
$$;
create or replace function authz._staff_mfa_reset_in_progress(p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from private.staff_mfa_state s where s.user_id = p_user and s.pending);
$$;
create function authz._staff_mfa_allowed(p_user uuid, p_mfa timestamptz)
returns boolean language sql stable security definer set search_path = '' as $$
  select not exists (select 1 from private.staff_mfa_state s where s.user_id = p_user
    and (p_mfa is null or p_mfa <= s.cutoff or authz._staff_mfa_reset_pending(p_user)));
$$;
revoke all on function authz._staff_mfa_allowed(uuid,timestamptz) from public, anon, authenticated, service_role, edge_command;
create or replace function authz._current_admin_access()
returns table (role public.admin_staff_role, permissions text[], aal text)
language sql stable security definer set search_path = '' as $$
  select access.role, access.permissions, 'aal2'::text
  from authz._admin_access(auth.uid()) as access
  where auth.jwt()->>'role' = 'authenticated' and auth.jwt()->>'aal' = 'aal2'
    and coalesce(auth.jwt()->>'is_anonymous', 'false') = 'false'
    and authz._staff_mfa_allowed(auth.uid(), (
      select max(pg_catalog.to_timestamp((a.value->>'timestamp')::double precision))
      from pg_catalog.jsonb_array_elements(case when jsonb_typeof(auth.jwt()->'amr') = 'array'
        then auth.jwt()->'amr' else '[]'::jsonb end) a
      where a.value->>'method' = 'totp' and coalesce(a.value->>'timestamp','') ~ '^[0-9]{1,10}$'
    ));
$$;
create or replace function command._require_admin(
  p_scope text, p_permission text, p_recent_mfa boolean default false
)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid;
  staff_role public.admin_staff_role;
  ctx jsonb;
  mfa_time timestamptz;
  checked_at timestamptz;
begin
  if nullif(btrim(p_scope), '') is null then
    perform public.raise_command_error('UNAUTHENTICATED', 'INVALID_COMMAND_CONTEXT');
  end if;
  actor := command._require_authenticated_actor(p_scope);
  ctx := current_setting('beauty.command_context', true)::jsonb;
  if ctx->>'aal' <> 'aal2' then
    perform public.raise_command_error('MFA_REQUIRED', 'MFA_REQUIRED');
  end if;
  perform command._assert_active_actor(actor);

  -- Hold the membership and matching grant through the command transaction so
  -- a concurrent change to either row cannot silently race the authorization.
  select staff.staff_role into staff_role
  from public.admin_staff_memberships as staff
  where staff.user_id = actor and staff.status = 'ACTIVE'
  for share;
  if not found then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'ADMIN_PERMISSION_REQUIRED');
  end if;
  if staff_role = 'TRUST_SAFETY' then
    perform grant_row.id from public.admin_permission_grants as grant_row
    where grant_row.user_id = actor and grant_row.permission::text = p_permission
      and grant_row.revoked_at is null
    for share;
    if not found then
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'ADMIN_PERMISSION_REQUIRED');
    end if;
  end if;
  if not exists (
    select 1 from authz._admin_access(actor) as access
    where p_permission = any(access.permissions)
  ) then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'ADMIN_PERMISSION_REQUIRED');
  end if;
  if not authz._staff_mfa_allowed(actor, (ctx->>'verified_mfa_time')::timestamptz) then
    perform public.raise_command_error('MFA_REQUIRED', 'MFA_RESET_REQUIRED');
  end if;
  if p_recent_mfa is distinct from false then
    mfa_time := (ctx->>'verified_mfa_time')::timestamptz;
    checked_at := clock_timestamp();
    if mfa_time is null or mfa_time > checked_at or mfa_time < checked_at - interval '5 minutes' then
      perform public.raise_command_error('MFA_REQUIRED', 'RECENT_MFA_REQUIRED');
    end if;
  end if;
  return actor;
end;
$$;

create function command.staff_auth_begin(p_request jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.manageStaff';
  fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  actor uuid; payload jsonb; action text; email_value text; target uuid; key_id uuid;
  expected_num numeric; expected integer; fingerprint text; op private.staff_auth_operations%rowtype;
  staff public.admin_staff_memberships%rowtype; invite_user uuid; audit_id uuid; first_attempt boolean := false;
begin
  actor := command._require_authenticated_actor(scope);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(scope, 0));
  actor := command._require_admin(scope,'STAFF_MANAGE',true);
  if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields)
    or p_request - fields <> '{}'::jsonb or p_request->>'command' is distinct from scope
    or coalesce(p_request->>'request_id','') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key','') !~* uuid_pattern
    or jsonb_typeof(p_request->'expected_version') not in ('number','null')
    or jsonb_typeof(p_request->'payload') is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
  end if;
  payload := p_request->'payload'; action := payload->>'action';
  if coalesce(payload->>'reason_code','') !~ '^[A-Z][A-Z0-9_]{0,63}$' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_STAFF_ACTION');
  end if;
  expected_num := (p_request->>'expected_version')::numeric;
  if expected_num < 1 or expected_num > 2147483647 or expected_num <> trunc(expected_num) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION');
  end if;
  expected := expected_num::integer; key_id := (p_request->>'idempotency_key')::uuid;
  if action = 'invite' then
    email_value := lower(btrim(payload->>'email'));
    if payload - array['action','reason_code','email','staff_role'] <> '{}'::jsonb
      or coalesce(payload->>'staff_role','') <> 'TRUST_SAFETY'
      or coalesce(email_value,'') !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
      or length(email_value) > 254 or jsonb_typeof(p_request->'aggregate_id') <> 'null'
      or expected is not null then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_STAFF_ACTION');
    end if;
  elsif action = 'resetMfa' then
    if payload - array['action','reason_code'] <> '{}'::jsonb
      or coalesce(p_request->>'aggregate_id','') !~* uuid_pattern or expected is null then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_STAFF_ACTION');
    end if;
    target := (p_request->>'aggregate_id')::uuid;
    if target = actor then perform public.raise_command_error('FORBIDDEN_SCOPE','SELF_MFA_RESET_FORBIDDEN'); end if;
  else perform public.raise_command_error('VALIDATION_ERROR','INVALID_STAFF_ACTION'); end if;
  fingerprint := encode(sha256(convert_to(jsonb_build_object('aggregate_id', target,'expected_version',expected,
    'payload',case when action = 'invite' then jsonb_set(payload,'{email}',to_jsonb(email_value)) else payload end)::text,'UTF8')),'hex');
  select * into op from private.staff_auth_operations where actor_id=actor and idempotency_key=key_id for update;
  if found then
    if op.fingerprint <> fingerprint then perform public.raise_command_error('VALIDATION_ERROR','IDEMPOTENCY_KEY_REUSED'); end if;
    if op.response is not null then return jsonb_build_object('state','COMPLETED','response',op.response); end if;
    if op.lease_until > clock_timestamp() then perform public.raise_command_error('CONFLICT_RETRY','STAFF_AUTH_IN_PROGRESS'); end if;
    if action = 'invite' then
      select u.id into invite_user from auth.users u where lower(btrim(u.email)) = op.email
        and u.invited_at >= op.created_at and u.created_at >= op.created_at and u.deleted_at is null
        and u.raw_user_meta_data->>'beauty_staff_invite_operation' = op.id::text
        and not exists (select 1 from public.admin_staff_memberships m where m.user_id=u.id);
      if invite_user is null then perform public.raise_command_error('CONFLICT_RETRY','STAFF_INVITE_RECONCILIATION_REQUIRED'); end if;
    end if;
    update private.staff_auth_operations set lease_id=gen_random_uuid(),lease_until=clock_timestamp()+interval '30 seconds',
      factor_ids = case when op.action = 'resetMfa' then array(
        select f.id from auth.mfa_factors f where f.user_id=op.target_user_id and f.factor_type::text='totp' order by f.id
      ) else op.factor_ids end
      where id=op.id returning * into op;
  else
    -- Use the same idempotency namespace as other staff mutations.
    perform command._idempotency_begin(actor,scope,key_id,fingerprint);
    perform command._rate_limit('staff_auth:' || actor::text,3600,20);
    if action='invite' then
      if exists(select 1 from auth.users u where lower(btrim(u.email))=email_value)
        or exists(select 1 from private.staff_auth_operations existing where existing.email=email_value and existing.action='invite') then
        perform public.raise_command_error('FORBIDDEN_SCOPE','STAFF_INVITE_EMAIL_UNAVAILABLE');
      end if;
    else
      select * into staff from public.admin_staff_memberships where user_id=target for update;
      if not found or staff.status <> 'ACTIVE' then perform public.raise_command_error('NOT_FOUND','STAFF_NOT_FOUND'); end if;
      if staff.version <> expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
      if staff.staff_role='OWNER_SUPERADMIN' and not exists (
        select 1 from public.admin_staff_memberships owner join public.profiles p on p.user_id=owner.user_id and p.account_status='ACTIVE'
        join auth.users u on u.id=owner.user_id and u.deleted_at is null
        where owner.user_id<>target and owner.staff_role='OWNER_SUPERADMIN' and owner.status='ACTIVE'
          and not authz._staff_mfa_reset_pending(owner.user_id)
          and not exists(select 1 from public.account_restrictions r where r.subject_type='USER' and r.subject_id=owner.user_id
            and r.scope='ACCOUNT' and r.starts_at<=now() and (r.ends_at is null or r.ends_at>now()))
      ) then perform public.raise_command_error('FORBIDDEN_SCOPE','LAST_OWNER_REQUIRED'); end if;
      if exists(select 1 from private.staff_auth_operations pending where pending.target_user_id=target and pending.action='resetMfa' and pending.response is null) then
        perform public.raise_command_error('CONFLICT_RETRY','STAFF_AUTH_IN_PROGRESS');
      end if;
    end if;
    insert into private.staff_auth_operations(actor_id,idempotency_key,fingerprint,action,reason_code,email,target_user_id,factor_ids)
    values(actor,key_id,fingerprint,action,payload->>'reason_code',email_value,target,
      case when action='resetMfa' then array(select f.id from auth.mfa_factors f where f.user_id=target and f.factor_type::text='totp' order by f.id) else '{}'::uuid[] end)
    returning * into op;
    if action='resetMfa' then
      insert into private.staff_mfa_state(user_id,pending,cutoff) values(target,true,clock_timestamp())
      on conflict(user_id) do update set pending=true,cutoff=excluded.cutoff;
    end if;
    audit_id := command._audit((p_request->>'request_id')::uuid,actor,'ADMIN','admin.manageStaff.intent','admin_staff_auth',op.id,payload->>'reason_code',null,null,jsonb_build_object('action',action,'target_user_id',target));
    perform command._outbox('STAFF_AUTH_INTENT','admin_staff_auth',op.id,jsonb_build_object('audit_event_id',audit_id,'action',action));
    first_attempt := true;
  end if;
  return jsonb_build_object('state','IN_PROGRESS','operation_id',op.id,'lease_id',op.lease_id,'action',action,
    'target_user_id',op.target_user_id,'invited_user_id',invite_user,'send_invite',action='invite' and first_attempt,'factor_ids',op.factor_ids);
end;
$$;
create function command.staff_auth_finish(p_request jsonb, p_lease uuid, p_provider_user uuid, p_factor_ids uuid[])
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.manageStaff';
  actor uuid; op private.staff_auth_operations%rowtype; payload jsonb; fingerprint text;
  target uuid; staff public.admin_staff_memberships%rowtype; audit_id uuid; result jsonb; state_value text;
begin
  actor := command._require_authenticated_actor(scope);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(scope,0));
  actor := command._require_admin(scope,'STAFF_MANAGE',true);
  select * into op from private.staff_auth_operations
    where actor_id=actor and idempotency_key=(p_request->>'idempotency_key')::uuid for update;
  if not found then perform public.raise_command_error('NOT_FOUND','STAFF_AUTH_NOT_FOUND'); end if;
  payload := p_request->'payload';
  if op.action='invite' then payload := jsonb_set(payload,'{email}',to_jsonb(lower(btrim(payload->>'email')))); end if;
  fingerprint := encode(sha256(convert_to(jsonb_build_object('aggregate_id',(p_request->>'aggregate_id')::uuid,
    'expected_version',(p_request->>'expected_version')::integer,'payload',payload)::text,'UTF8')),'hex');
  if fingerprint is distinct from op.fingerprint or p_request->>'command' is distinct from scope then
    perform public.raise_command_error('VALIDATION_ERROR','IDEMPOTENCY_KEY_REUSED');
  end if;
  if op.response is not null then return op.response; end if;
  if op.lease_id is distinct from p_lease or op.lease_until <= clock_timestamp() then
    perform public.raise_command_error('CONFLICT_RETRY','STAFF_AUTH_LEASE_EXPIRED');
  end if;
  if op.action='invite' then
    if p_provider_user is null or coalesce(array_length(p_factor_ids,1),0) <> 0 or not exists (
      select 1 from auth.users u where u.id=p_provider_user and lower(btrim(u.email))=op.email
        and u.invited_at >= op.created_at and u.created_at >= op.created_at and u.deleted_at is null
        and u.raw_user_meta_data->>'beauty_staff_invite_operation'=op.id::text
        and not exists (select 1 from public.admin_staff_memberships m where m.user_id=u.id)
    ) then perform public.raise_command_error('FORBIDDEN_SCOPE','STAFF_INVITE_UNVERIFIED'); end if;
    target := p_provider_user;
    insert into public.admin_staff_memberships(user_id,staff_role,status,created_by)
      values(target,'TRUST_SAFETY','ACTIVE',actor) returning * into staff;
    state_value := 'INVITED';
  else
    target := op.target_user_id;
    if p_provider_user is not null or p_factor_ids is null
      or (select array_agg(x order by x) from unnest(p_factor_ids) x) is distinct from
         (select array_agg(x order by x) from unnest(op.factor_ids) x)
      or exists(select 1 from auth.mfa_factors f where f.user_id=target and f.factor_type::text='totp') then
      perform public.raise_command_error('CONFLICT_RETRY','STAFF_MFA_RESET_UNVERIFIED');
    end if;
    select * into staff from public.admin_staff_memberships where user_id=target for update;
    if not found or staff.status <> 'ACTIVE' then perform public.raise_command_error('FORBIDDEN_SCOPE','STAFF_NOT_ACTIVE'); end if;
    if staff.version <> (p_request->>'expected_version')::integer then
      perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
    end if;
    update private.staff_mfa_state set pending=false,cutoff=clock_timestamp() where user_id=target;
    update public.admin_staff_memberships set version=version+1 where user_id=target returning * into staff;
    state_value := 'MFA_RESET';
  end if;
  audit_id := command._audit((p_request->>'request_id')::uuid,actor,'ADMIN','admin.manageStaff.complete','admin_staff',target,
    op.reason_code,null,null,jsonb_build_object('action',op.action,'state',state_value,'version',staff.version));
  perform command._outbox('STAFF_AUTH_COMPLETED','admin_staff',target,jsonb_build_object('audit_event_id',audit_id,'action',op.action));
  result := jsonb_build_object('request_id',(p_request->>'request_id')::uuid,'entity_id',target,'state',state_value,
    'version',staff.version,'next_action',null,'audit_event_id',audit_id);
  update private.staff_auth_operations set response=result,email=null,target_user_id=target where id=op.id;
  perform command._idempotency_end(actor,scope,op.idempotency_key,result);
  return result;
exception when invalid_text_representation or numeric_value_out_of_range then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
  return null;
end;
$$;
revoke all on function command.staff_auth_begin(jsonb), command.staff_auth_finish(jsonb,uuid,uuid,uuid[]) from public, anon, authenticated, service_role, edge_command;
grant execute on function command.staff_auth_begin(jsonb), command.staff_auth_finish(jsonb,uuid,uuid,uuid[]) to edge_command;

