-- Preserve completed invites created before target_user_id was recorded.
update private.staff_auth_operations
set target_user_id = (response->>'entity_id')::uuid
where action = 'invite' and target_user_id is null and response->>'state' = 'INVITED';

create index staff_completed_invite_target_idx on private.staff_auth_operations(target_user_id)
where action = 'invite' and response is not null;

create function authz._staff_directory()
returns table (
  user_id uuid,
  email text,
  staff_role public.admin_staff_role,
  status text,
  version integer,
  permissions text[],
  has_verified_totp boolean,
  last_sign_in_at timestamptz,
  email_confirmed boolean
)
language sql stable security definer set search_path = '' as $$
  select staff.user_id, account.email::text, staff.staff_role, staff.status, staff.version,
    coalesce(access.permissions, '{}'::text[]),
    exists (select 1 from auth.mfa_factors factor where factor.user_id = staff.user_id
      and factor.factor_type::text = 'totp' and factor.status::text = 'verified'),
    account.last_sign_in_at, account.email_confirmed_at is not null
  from public.admin_staff_memberships staff
  join auth.users account on account.id = staff.user_id and account.deleted_at is null
  left join lateral authz._admin_access(staff.user_id) access on true
  where (select authz.auth_admin_can('STAFF_MANAGE'));
$$;

-- The invitation is checked after GoTrue verifies the one-time invite token,
-- while the invitee still has only a first-factor session.
create function authz._my_staff_invitation()
returns table (user_id uuid)
language sql stable security definer set search_path = '' as $$
  select staff.user_id
  from public.admin_staff_memberships staff
  where staff.user_id = (select auth.uid()) and staff.status = 'ACTIVE'
    and (select authz.auth_is_active())
    and auth.jwt()->>'role' = 'authenticated' and auth.jwt()->>'aal' = 'aal1'
    and coalesce(auth.jwt()->>'is_anonymous', 'false') = 'false'
    and exists (select 1 from private.staff_auth_operations invite
      where invite.target_user_id = staff.user_id and invite.action = 'invite' and invite.response is not null);
$$;

revoke all on function authz._staff_directory(), authz._my_staff_invitation()
  from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._staff_directory(), authz._my_staff_invitation() to authenticated;

create view public.v_admin_staff with (security_invoker = true) as select * from authz._staff_directory();
create view public.v_my_staff_invitation with (security_invoker = true) as select * from authz._my_staff_invitation();
revoke all on public.v_admin_staff, public.v_my_staff_invitation from public, anon, authenticated, service_role, edge_command;
grant select on public.v_admin_staff, public.v_my_staff_invitation to authenticated;
