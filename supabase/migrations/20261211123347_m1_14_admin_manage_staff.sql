create function authz._staff_mfa_reset_pending(uuid) returns boolean language sql stable security definer set search_path = '' as '
  select false
';
revoke all on function authz._staff_mfa_reset_pending(uuid) from public, anon, authenticated, service_role, edge_command;

create function authz._staff_mfa_reset_in_progress(p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$ select false; $$;
revoke all on function authz._staff_mfa_reset_in_progress(uuid) from public, anon, authenticated, service_role, edge_command;

-- All command-mediated staff mutations serialize before taking authorization or
-- target row locks. This also makes the effective-owner check atomic.
create function command.admin_manage_staff(p_request jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.manageStaff';
  fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  actor uuid;
  request_id uuid;
  idem_key uuid;
  target uuid;
  expected_number numeric;
  expected integer;
  payload jsonb;
  action text;
  reason text;
  permission_name text;
  new_role text;
  fingerprint text;
  result jsonb;
  audit_id uuid;
  staff public.admin_staff_memberships%rowtype;
  before_state jsonb;
  changed boolean := false;
begin
  -- Validate the trusted, transaction-bound actor before waiting on the lock.
  actor := command._require_authenticated_actor(scope);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(scope, 0));
  actor := command._require_admin(scope, 'STAFF_MANAGE', true);
  if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields)
    or p_request - fields <> '{}'::jsonb or p_request->>'command' is distinct from scope
    or coalesce(p_request->>'request_id', '') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key', '') !~* uuid_pattern
    or coalesce(p_request->>'aggregate_id', '') !~* uuid_pattern
    or jsonb_typeof(p_request->'expected_version') not in ('number', 'null')
    or jsonb_typeof(p_request->'payload') is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMAND_ENVELOPE');
  end if;
  request_id := (p_request->>'request_id')::uuid;
  idem_key := (p_request->>'idempotency_key')::uuid;
  target := (p_request->>'aggregate_id')::uuid;
  expected_number := (p_request->>'expected_version')::numeric;
  if expected_number < 1 or expected_number > 2147483647 or expected_number <> trunc(expected_number) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPECTED_VERSION');
  end if;
  expected := expected_number::integer;
  payload := p_request->'payload';
  action := payload->>'action';
  reason := payload->>'reason_code';
  if jsonb_typeof(payload->'action') is distinct from 'string'
    or jsonb_typeof(payload->'reason_code') is distinct from 'string'
    or coalesce(reason, '') !~ '^[A-Z][A-Z0-9_]{0,63}$' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_STAFF_ACTION');
  end if;
  if action = 'setRole' then
    new_role := payload->>'staff_role';
    if payload - array['action','reason_code','staff_role'] <> '{}'::jsonb
      or jsonb_typeof(payload->'staff_role') is distinct from 'string'
      or new_role not in ('OWNER_SUPERADMIN','TRUST_SAFETY') then
      perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_STAFF_ACTION');
    end if;
  elsif action in ('grantPermission','revokePermission') then
    permission_name := payload->>'permission';
    if payload - array['action','reason_code','permission'] <> '{}'::jsonb
      or jsonb_typeof(payload->'permission') is distinct from 'string'
      or permission_name not in ('MODERATION_DECIDE','CASTING_REVIEW','ACCOUNT_RESTRICT','AUDIT_READ','RECOVERY_REVIEW','SENSITIVE_REVEAL') then
      perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_STAFF_PERMISSION');
    end if;
  elsif action = 'suspend' then
    if payload - array['action','reason_code'] <> '{}'::jsonb then
      perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_STAFF_ACTION');
    end if;
  else
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_STAFF_ACTION');
  end if;
  fingerprint := encode(sha256(convert_to(jsonb_build_object('aggregate_id', target,
    'expected_version', expected, 'payload', payload)::text, 'UTF8')), 'hex');
  result := command._idempotency_begin(actor, scope, idem_key, fingerprint);
  if result is not null then return result; end if;
  if authz._staff_mfa_reset_in_progress(target) then
    perform public.raise_command_error('CONFLICT_RETRY', 'STAFF_AUTH_IN_PROGRESS');
  end if;
  select * into staff from public.admin_staff_memberships where user_id = target for update;
  if not found then perform public.raise_command_error('NOT_FOUND', 'STAFF_NOT_FOUND'); end if;
  if staff.status = 'REVOKED' then perform public.raise_command_error('FORBIDDEN_SCOPE', 'STAFF_REVOKED'); end if;
  if expected is not null and staff.version <> expected then
    perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
  end if;
  if staff.staff_role = 'OWNER_SUPERADMIN' and staff.status = 'ACTIVE'
    and (action = 'suspend' or (action = 'setRole' and new_role = 'TRUST_SAFETY'))
    and not exists (
      select 1 from public.admin_staff_memberships owner
      join public.profiles p on p.user_id = owner.user_id and p.account_status = 'ACTIVE'
      join auth.users u on u.id = owner.user_id and u.deleted_at is null
      where owner.user_id <> target and owner.staff_role = 'OWNER_SUPERADMIN' and owner.status = 'ACTIVE'
        and not authz._staff_mfa_reset_pending(owner.user_id)
        and not exists (select 1 from public.account_restrictions r
          where r.subject_type = 'USER' and r.subject_id = owner.user_id and r.scope = 'ACCOUNT'
            and r.starts_at <= now() and (r.ends_at is null or r.ends_at > now()))
    ) then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'LAST_OWNER_REQUIRED');
  end if;
  before_state := jsonb_build_object('role',staff.staff_role,'status',staff.status,'version',staff.version);
  if action = 'setRole' and staff.staff_role::text is distinct from new_role then
    update public.admin_staff_memberships set staff_role = new_role::public.admin_staff_role, version = version + 1
      where user_id = target returning * into staff;
    changed := true;
  elsif action = 'suspend' and staff.status <> 'SUSPENDED' then
    update public.admin_staff_memberships set status = 'SUSPENDED', version = version + 1
      where user_id = target returning * into staff;
    changed := true;
  elsif action in ('grantPermission','revokePermission') then
    if staff.staff_role <> 'TRUST_SAFETY' then
      perform public.raise_command_error('VALIDATION_ERROR', 'TRUST_SAFETY_REQUIRED');
    end if;
    if action = 'grantPermission' then
      insert into public.admin_permission_grants(user_id,permission,granted_by)
        values (target,permission_name::public.admin_permission,actor)
        on conflict (user_id,permission) where revoked_at is null do nothing;
      changed := found;
    else
      update public.admin_permission_grants set revoked_at = now(), version = version + 1
        where user_id = target and permission::text = permission_name and revoked_at is null;
      changed := found;
    end if;
    if changed then
      update public.admin_staff_memberships set version = version + 1 where user_id = target returning * into staff;
    end if;
  end if;
  audit_id := command._audit(request_id, actor, 'ADMIN', scope, 'admin_staff', target, reason, null,
    before_state, jsonb_build_object('role',staff.staff_role,'status',staff.status,'version',staff.version,
      'action', action, 'permission',permission_name,'changed',changed));
  result := jsonb_build_object('request_id',request_id,'entity_id',target,'state',staff.status,
    'version',staff.version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor, scope, idem_key, result);
  return result;
end;
$$;
revoke all on function command.admin_manage_staff(jsonb) from public, anon, authenticated, service_role, edge_command;
grant execute on function command.admin_manage_staff(jsonb) to edge_command;



