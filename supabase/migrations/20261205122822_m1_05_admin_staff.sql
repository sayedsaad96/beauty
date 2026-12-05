create type public.admin_staff_role as enum ('OWNER_SUPERADMIN', 'TRUST_SAFETY');

create type public.admin_permission as enum (
  'MODERATION_DECIDE', 'CASTING_REVIEW', 'ACCOUNT_RESTRICT', 'CMS_PUBLISH',
  'GRANTS_MANAGE', 'INVITES_MANAGE', 'FLAGS_MANAGE', 'AUDIT_READ',
  'SENSITIVE_REVEAL', 'RECOVERY_REVIEW', 'STAFF_MANAGE'
);

create table public.admin_staff_memberships (
  user_id uuid primary key references auth.users(id) on delete cascade,
  staff_role public.admin_staff_role not null,
  status text not null default 'ACTIVE' check (status in ('ACTIVE', 'SUSPENDED', 'REVOKED')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  version integer not null default 1 check (version > 0)
);

create table public.admin_permission_grants (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.admin_staff_memberships(user_id) on delete cascade,
  permission public.admin_permission not null,
  granted_by uuid references auth.users(id) on delete set null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  version integer not null default 1 check (version > 0)
);
create unique index admin_permission_grants_active_idx
  on public.admin_permission_grants (user_id, permission) where revoked_at is null;
create index admin_permission_grants_user_idx on public.admin_permission_grants (user_id);

alter table public.admin_staff_memberships enable row level security;
alter table public.admin_permission_grants enable row level security;
revoke all on public.admin_staff_memberships, public.admin_permission_grants
  from public, anon, authenticated, service_role, edge_command;

create function authz.seed_trust_safety_defaults()
returns trigger language plpgsql set search_path = ''
as $$
begin
  insert into public.admin_permission_grants (user_id, permission, granted_by)
  select new.user_id, defaults.permission, new.created_by
  from (values
    ('MODERATION_DECIDE'::public.admin_permission), ('CASTING_REVIEW'), ('ACCOUNT_RESTRICT'),
    ('AUDIT_READ'), ('RECOVERY_REVIEW')
  ) as defaults(permission)
  -- An earlier revocation survives a return to the Trust & Safety role.
  where not exists (
    select 1 from public.admin_permission_grants as grant_history
    where grant_history.user_id = new.user_id and grant_history.permission = defaults.permission
  )
  on conflict (user_id, permission) where revoked_at is null do nothing;
  return new;
end;
$$;

create trigger seed_new_trust_safety_defaults
  after insert on public.admin_staff_memberships
  for each row when (new.staff_role = 'TRUST_SAFETY')
  execute function authz.seed_trust_safety_defaults();

create trigger seed_changed_trust_safety_defaults
  after update of staff_role on public.admin_staff_memberships
  for each row when (old.staff_role is distinct from new.staff_role and new.staff_role = 'TRUST_SAFETY')
  execute function authz.seed_trust_safety_defaults();

create function authz._admin_access(p_actor uuid)
returns table (role public.admin_staff_role, permissions text[])
language sql stable set search_path = ''
as $$
  select staff.staff_role,
    case when staff.staff_role = 'OWNER_SUPERADMIN' then enum_range(null::public.admin_permission)::text[]
    else array(
      select active.permission::text
      from public.admin_permission_grants as active
      where active.user_id = staff.user_id and active.revoked_at is null
        and active.permission in ('MODERATION_DECIDE', 'CASTING_REVIEW', 'ACCOUNT_RESTRICT',
          'AUDIT_READ', 'RECOVERY_REVIEW', 'SENSITIVE_REVEAL')
      order by active.permission
    ) end
  from public.admin_staff_memberships as staff
  join auth.users as account on account.id = staff.user_id and account.deleted_at is null
  where staff.user_id = p_actor and staff.status = 'ACTIVE';
$$;

create function authz._current_admin_access()
returns table (role public.admin_staff_role, permissions text[], aal text)
language sql stable security definer set search_path = ''
as $$
  select access.role, access.permissions, 'aal2'::text
  from authz._admin_access(auth.uid()) as access
  where auth.jwt()->>'role' = 'authenticated'
    and auth.jwt()->>'aal' = 'aal2'
    and coalesce(auth.jwt()->>'is_anonymous', 'false') = 'false';
$$;

create function authz.auth_admin_can(p_permission text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from authz._current_admin_access() as access
    where p_permission = any(access.permissions)
  );
$$;

create view public.v_admin_me with (security_invoker = true) as
  select role, permissions, aal from authz._current_admin_access();

revoke all on function authz.seed_trust_safety_defaults(), authz._admin_access(uuid),
  authz._current_admin_access(), authz.auth_admin_can(text)
  from public, anon, authenticated, service_role, edge_command;
revoke all on public.v_admin_me from public, anon, authenticated, service_role, edge_command;
grant usage on schema authz to authenticated;
grant execute on function authz._current_admin_access(), authz.auth_admin_can(text) to authenticated;
grant select on public.v_admin_me, public.audit_events to authenticated;

create policy audit_events_admin_read on public.audit_events
  for select to authenticated using ((select authz.auth_admin_can('AUDIT_READ')));

create function command._require_admin(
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
revoke all on function command._require_admin(text, text, boolean)
  from public, anon, authenticated, service_role, edge_command;

comment on function authz.auth_admin_can(text) is
  'Checks the current Supabase user with aal2 against live staff membership and effective permissions.';
comment on function command._require_admin(text, text, boolean) is
  'Verifies the scoped Edge actor, aal2 and the live admin permission. Sensitive commands pass true for the five-minute verified MFA check.';
