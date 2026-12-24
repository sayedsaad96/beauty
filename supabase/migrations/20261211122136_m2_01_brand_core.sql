create type public.brand_type as enum ('MAKEUP_ARTIST', 'BEAUTY_CENTER');
create type public.brand_status as enum ('DRAFT', 'PUBLISHED', 'PAUSED', 'RESTRICTED');
create type public.brand_trust_status as enum ('NOT_REQUESTED', 'AUTO_CHECKS_PENDING', 'PENDING_REVIEW', 'ACTIVE', 'RESTRICTED', 'REVOKED');
create type public.member_role as enum ('OWNER', 'MANAGER');
create type public.membership_status as enum ('INVITED', 'ACTIVE', 'REVOKED');
create type public.brand_permission as enum (
  'BOOKINGS_VIEW', 'BOOKINGS_MANAGE', 'MANUAL_BOOKING_CREATE', 'DEPOSITS_VERIFY',
  'SERVICES_MANAGE', 'PRICING_MANAGE', 'RESOURCES_MANAGE', 'MEDIA_MANAGE', 'CRM_VIEW',
  'CRM_CONTACT_VIEW', 'REVIEWS_REPLY', 'COLLAB_DIRECTORY_VIEW', 'COLLAB_CASTING_WRITE',
  'SIGN_COLLABORATION', 'COLLAB_FINANCE_ACK', 'COLLAB_CONTACT_VIEW'
);
create table public.brands (
  id uuid primary key default gen_random_uuid(),
  brand_type public.brand_type not null,
  name text not null check (btrim(name) <> ''),
  slug text not null unique check (slug ~ '^[a-z0-9-]{3,40}$'),
  description text,
  logo_media_id uuid,
  cover_media_id uuid,
  whatsapp_e164 text check (whatsapp_e164 ~ '^\+[1-9][0-9]{1,14}$'),
  primary_area_id uuid references public.areas(id),
  brand_status public.brand_status not null default 'DRAFT',
  trust_status public.brand_trust_status not null default 'NOT_REQUESTED',
  published_at timestamptz,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now()
);
create table public.brand_memberships (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id) on delete cascade,
  user_id uuid not null references auth.users(id),
  member_role public.member_role not null,
  status public.membership_status not null default 'INVITED',
  invited_by uuid references auth.users(id) on delete set null,
  invite_token_hash text,
  invite_expires_at timestamptz,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  unique (brand_id, user_id)
);
create unique index brand_one_active_owner on public.brand_memberships(brand_id) where member_role = 'OWNER' and status = 'ACTIVE';
create unique index user_one_active_owned_brand on public.brand_memberships(user_id) where member_role = 'OWNER' and status = 'ACTIVE';
create table public.branch_permissions (
  id uuid primary key default gen_random_uuid(),
  membership_id uuid not null references public.brand_memberships(id) on delete cascade,
  branch_id uuid,
  permission public.brand_permission not null,
  unique nulls not distinct (membership_id, branch_id, permission)
);
create table public.brand_trust_checks (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id) on delete cascade,
  check_type text not null check (check_type in ('PHONE_VERIFIED','PROFILE_COMPLETE','SERVICE_PUBLISHED','LOCATION_SET','PORTFOLIO_MIN','RISK_SIGNALS','ADMIN_REVIEW')),
  result text not null check (result in ('PASS','FAIL','PENDING')),
  evidence jsonb not null default '{}'::jsonb,
  checked_at timestamptz not null default now(),
  checked_by uuid references auth.users(id) on delete set null
);
create table public.brand_ownership_recovery_requests (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id),
  requester_user_id uuid not null references auth.users(id),
  claimed_new_phone text not null check (claimed_new_phone ~ '^\+[1-9][0-9]{1,14}$'),
  evidence_refs jsonb not null default '[]'::jsonb,
  status text not null default 'SUBMITTED' check (status in ('SUBMITTED','IN_REVIEW','PENDING_SECOND_REVIEW','APPROVED','REJECTED')),
  first_reviewer_id uuid references auth.users(id),
  second_reviewer_id uuid references auth.users(id),
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  check (second_reviewer_id is null or (second_reviewer_id is distinct from first_reviewer_id and second_reviewer_id <> requester_user_id))
);
create index brand_memberships_user_idx on public.brand_memberships(user_id);
create index brand_trust_checks_brand_idx on public.brand_trust_checks(brand_id);

create function authz.auth_brand_role(p_brand_id uuid)
returns public.member_role language sql stable security definer set search_path = '' as $$
  select m.member_role from public.brand_memberships m
  where m.brand_id = p_brand_id and m.user_id = (select auth.uid()) and m.status = 'ACTIVE'
    and (select authz.auth_is_active());
$$;
create function authz.auth_brand_can(p_brand_id uuid, p_branch_id uuid, p_permission text)
returns boolean language sql stable security definer set search_path = '' as $$
  select p_permission = any(enum_range(null::public.brand_permission)::text[]) and exists (
    select 1 from public.brand_memberships m
    where m.brand_id = p_brand_id and m.user_id = (select auth.uid()) and m.status = 'ACTIVE'
      and (select authz.auth_is_active())
      and (m.member_role = 'OWNER' or exists (
        select 1 from public.branch_permissions bp where bp.membership_id = m.id
          and bp.permission::text = p_permission and (bp.branch_id is null or bp.branch_id = p_branch_id)
      ))
  );
$$;
create function authz.auth_brand_trusted(p_brand_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.brands b where b.id = p_brand_id and b.trust_status = 'ACTIVE'
    and not exists (select 1 from public.account_restrictions r where r.subject_type = 'BRAND'
      and r.subject_id = b.id and r.scope = 'MODEL_DIRECTORY' and r.starts_at <= now()
      and (r.ends_at is null or r.ends_at > now())));
$$;
revoke all on function authz.auth_brand_role(uuid), authz.auth_brand_can(uuid,uuid,text), authz.auth_brand_trusted(uuid) from public, anon, authenticated, service_role, edge_command;
grant execute on function authz.auth_brand_role(uuid) to authenticated;

alter table public.brands enable row level security;
alter table public.brand_memberships enable row level security;
alter table public.branch_permissions enable row level security;
alter table public.brand_trust_checks enable row level security;
alter table public.brand_ownership_recovery_requests enable row level security;
revoke all on public.brands, public.brand_memberships, public.branch_permissions, public.brand_trust_checks, public.brand_ownership_recovery_requests from public, anon, authenticated, service_role, edge_command;
grant select on public.brands, public.branch_permissions, public.brand_trust_checks, public.brand_ownership_recovery_requests to authenticated;
grant select (id, brand_id, user_id, member_role, status, invited_by, invite_expires_at, accepted_at, created_at) on public.brand_memberships to authenticated;
create policy brands_member_read on public.brands for select to authenticated using (authz.auth_brand_role(id) is not null);
create policy memberships_member_read on public.brand_memberships for select to authenticated using (
  authz.auth_brand_role(brand_id) = 'OWNER' or (user_id = (select auth.uid()) and status = 'ACTIVE' and authz.auth_brand_role(brand_id) is not null)
);
create policy branch_permissions_member_read on public.branch_permissions for select to authenticated using (
  exists (select 1 from public.brand_memberships m where m.id = membership_id and
    (authz.auth_brand_role(m.brand_id) = 'OWNER' or (m.user_id = (select auth.uid()) and m.status = 'ACTIVE' and authz.auth_brand_role(m.brand_id) is not null)))
);
create policy trust_checks_owner_read on public.brand_trust_checks for select to authenticated using (authz.auth_brand_role(brand_id) = 'OWNER');
create policy recovery_requester_read on public.brand_ownership_recovery_requests for select to authenticated using (requester_user_id = (select auth.uid()));

-- The backing table contains only fields safe for unauthenticated publication.
create table public.public_brand_projection (
  id uuid primary key references public.brands(id) on delete cascade,
  slug text not null,
  brand_type public.brand_type not null,
  name text not null,
  description text,
  logo_public_path text,
  cover_public_path text,
  primary_area_id uuid,
  whatsapp_e164 text,
  published_at timestamptz
);
alter table public.public_brand_projection enable row level security;
revoke all on public.public_brand_projection from public, anon, authenticated, service_role, edge_command;
grant select on public.public_brand_projection to anon, authenticated;
create policy public_brand_projection_read on public.public_brand_projection for select to anon, authenticated using (true);
create view public.v_public_brands with (security_invoker = true) as select * from public.public_brand_projection;
revoke all on public.v_public_brands from public, anon, authenticated, service_role, edge_command;
grant select on public.v_public_brands to anon, authenticated;
create function private.sync_public_brand() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.brand_status = 'PUBLISHED' then
    insert into public.public_brand_projection (id, slug, brand_type, name, description, primary_area_id, whatsapp_e164, published_at)
    values (new.id, new.slug, new.brand_type, new.name, new.description, new.primary_area_id, new.whatsapp_e164, new.published_at)
    on conflict (id) do update set slug = excluded.slug, brand_type = excluded.brand_type,
      name = excluded.name, description = excluded.description, primary_area_id = excluded.primary_area_id,
      whatsapp_e164 = excluded.whatsapp_e164, published_at = excluded.published_at,
      logo_public_path = case when old.logo_media_id is distinct from new.logo_media_id then null else public.public_brand_projection.logo_public_path end,
      cover_public_path = case when old.cover_media_id is distinct from new.cover_media_id then null else public.public_brand_projection.cover_public_path end;
  else
    delete from public.public_brand_projection where id = new.id;
  end if;
  return new;
end;
$$;
revoke all on function private.sync_public_brand() from public, anon, authenticated, service_role, edge_command;
create trigger sync_public_brand after insert or update on public.brands for each row execute function private.sync_public_brand();

create function authz._my_brand_memberships() returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('brand_id', b.id, 'brand_name', b.name,
    'brand_type', b.brand_type, 'member_role', m.member_role,
    'branch_ids', coalesce((select jsonb_agg(distinct bp.branch_id) from public.branch_permissions bp
      where bp.membership_id = m.id and bp.branch_id is not null), '[]'::jsonb)) order by b.id), '[]'::jsonb)
  from public.brand_memberships m join public.brands b on b.id = m.brand_id
  where m.user_id = (select auth.uid()) and m.status = 'ACTIVE' and (select authz.auth_is_active());
$$;
revoke all on function authz._my_brand_memberships() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._my_brand_memberships() to authenticated;
create or replace view public.v_my_capabilities with (security_invoker = true) as
  select (select authz.auth_is_active()) as is_client,
    (select authz._my_brand_memberships()) as brand_memberships, false as is_model, false as is_admin
  from public.profiles p where p.user_id = (select authz.auth_uid());

