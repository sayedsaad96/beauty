create type public.account_status as enum ('ACTIVE', 'RESTRICTED', 'SUSPENDED', 'DELETION_PENDING');
create type public.consent_type as enum (
  'TERMS', 'PRIVACY', 'ADULT_DECLARATION', 'MARKETING', 'ANALYTICS', 'RIGHTS_DECLARATION'
);
create type public.restriction_scope as enum (
  'ACCOUNT', 'BOOKING_CREATE', 'MODEL_DIRECTORY', 'CASTING_PUBLISH', 'CONTENT_PUBLISH', 'COLLAB_CONFIRM'
);

create table public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  display_name text check (display_name = btrim(display_name) and char_length(display_name) between 2 and 60),
  phone_e164 text check (phone_e164 ~ '^\+[1-9][0-9]{1,14}$'),
  avatar_media_id uuid,
  account_status public.account_status not null default 'ACTIVE',
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now()
);

create table public.user_roles (
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('CLIENT', 'BRAND_MEMBER', 'MODEL')),
  granted_at timestamptz not null default now(),
  source text not null check (btrim(source) <> ''),
  created_at timestamptz not null default now(),
  primary key (user_id, role)
);

create table public.user_consents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  consent_type public.consent_type not null,
  legal_document_id uuid references public.legal_documents (id),
  granted boolean not null,
  granted_at timestamptz,
  revoked_at timestamptz,
  source text not null check (btrim(source) <> ''),
  created_at timestamptz not null default now(),
  check (revoked_at is null or granted_at is null or revoked_at >= granted_at)
);
create index user_consents_user_type_idx on public.user_consents (user_id, consent_type);
create index user_consents_legal_document_idx on public.user_consents (legal_document_id)
  where legal_document_id is not null;

create table public.account_restrictions (
  id uuid primary key default gen_random_uuid(),
  subject_type text not null check (subject_type in ('USER', 'BRAND')),
  subject_id uuid not null,
  scope public.restriction_scope not null,
  reason_code text not null check (btrim(reason_code) <> ''),
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  moderation_case_id uuid,
  created_by uuid,
  created_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);
create index account_restrictions_subject_scope_idx on public.account_restrictions (
  subject_type, subject_id, scope, starts_at
);

create table public.user_blocks (
  blocker_user_id uuid not null references auth.users (id) on delete cascade,
  blocked_user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_user_id, blocked_user_id),
  check (blocker_user_id <> blocked_user_id)
);
create index user_blocks_blocked_user_idx on public.user_blocks (blocked_user_id);

create table public.engagement_preferences (
  user_id uuid primary key references auth.users (id) on delete cascade,
  booking_transactional boolean not null default true check (booking_transactional),
  safety_alerts boolean not null default true check (safety_alerts),
  collaboration_operational boolean not null default true,
  marketing_opt_in boolean not null default false,
  rebook_reminders_opt_in boolean not null default false,
  quiet_hours_start time,
  quiet_hours_end time,
  weekly_marketing_cap integer check (weekly_marketing_cap >= 0),
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  version integer not null default 1 check (version > 0),
  check ((quiet_hours_start is null) = (quiet_hours_end is null)),
  check (quiet_hours_start <> quiet_hours_end)
);

create table private.push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  token_ciphertext bytea not null check (octet_length(token_ciphertext) > 0),
  token_fingerprint text not null unique check (btrim(token_fingerprint) <> ''),
  platform text not null check (btrim(platform) <> ''),
  app_version text,
  last_seen_at timestamptz not null default now(),
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
create index push_devices_user_idx on private.push_devices (user_id);

alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.user_consents enable row level security;
alter table public.account_restrictions enable row level security;
alter table public.user_blocks enable row level security;
alter table public.engagement_preferences enable row level security;
alter table private.push_devices enable row level security;

revoke all on public.profiles, public.user_roles, public.user_consents, public.account_restrictions,
  public.user_blocks, public.engagement_preferences, private.push_devices
  from public, anon, authenticated, service_role, edge_command;

create function authz.auth_uid()
returns uuid language sql stable security definer set search_path = ''
as $$
  select auth.uid();
$$;

create function authz.auth_is_active()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles as p
    join auth.users as u on u.id = p.user_id
    where p.user_id = (select auth.uid())
      and p.account_status = 'ACTIVE'
      and u.deleted_at is null
  ) and not exists (
    select 1 from public.account_restrictions as r
    where r.subject_type = 'USER'
      and r.subject_id = (select auth.uid())
      and r.scope = 'ACCOUNT'
      and r.starts_at <= now()
      and (r.ends_at is null or r.ends_at > now())
  );
$$;

revoke all on function authz.auth_uid(), authz.auth_is_active()
  from public, anon, authenticated, service_role, edge_command;
grant usage on schema authz to authenticated;
grant execute on function authz.auth_uid(), authz.auth_is_active() to authenticated;

create policy profiles_read_own on public.profiles for select to authenticated
  using (user_id = (select authz.auth_uid()));
create policy profiles_update_own on public.profiles for update to authenticated
  using (user_id = (select authz.auth_uid()) and (select authz.auth_is_active()))
  with check (user_id = (select authz.auth_uid()) and (select authz.auth_is_active()));
create policy user_roles_read_own on public.user_roles for select to authenticated
  using (user_id = (select authz.auth_uid()));
create policy user_consents_read_own on public.user_consents for select to authenticated
  using (user_id = (select authz.auth_uid()));
create policy account_restrictions_read_own_active on public.account_restrictions for select to authenticated
  using (
    subject_type = 'USER' and subject_id = (select authz.auth_uid())
    and starts_at <= now() and (ends_at is null or ends_at > now())
  );
create policy user_blocks_read_own on public.user_blocks for select to authenticated
  using (blocker_user_id = (select authz.auth_uid()));
create policy engagement_preferences_read_own on public.engagement_preferences for select to authenticated
  using (user_id = (select authz.auth_uid()));

grant select on public.profiles, public.user_roles, public.user_consents, public.account_restrictions,
  public.user_blocks, public.engagement_preferences to authenticated;
grant update (display_name, avatar_media_id) on public.profiles to authenticated;

create view public.v_my_capabilities with (security_invoker = true) as
  select
    (select authz.auth_is_active()) as is_client,
    '[]'::jsonb as brand_memberships,
    false as is_model,
    false as is_admin
  from public.profiles as p
  where p.user_id = (select authz.auth_uid());
revoke all on public.v_my_capabilities from public, anon, authenticated, service_role, edge_command;
grant select on public.v_my_capabilities to authenticated;

create function private.profile_next_version()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.version := old.version + 1;
  return new;
end;
$$;

create trigger profiles_next_version before update on public.profiles
  for each row when (
    (old.display_name, old.avatar_media_id, old.phone_e164, old.account_status)
      is distinct from (new.display_name, new.avatar_media_id, new.phone_e164, new.account_status)
  ) execute function private.profile_next_version();

create function private.auth_phone_e164(phone text)
returns text language sql immutable strict set search_path = ''
as $$
  select case when phone ~ '^\+?[1-9][0-9]{1,14}$' then '+' || ltrim(phone, '+') end;
$$;

create function private.sync_auth_identity()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  synced_phone text := case when new.deleted_at is null then private.auth_phone_e164(new.phone) end;
begin
  if tg_op = 'INSERT' then
    insert into public.profiles (user_id, phone_e164) values (new.id, synced_phone);
    insert into public.engagement_preferences (user_id) values (new.id);
  else
    update public.profiles
    set phone_e164 = synced_phone
    where user_id = new.id and phone_e164 is distinct from synced_phone;
  end if;
  return null;
end;
$$;

revoke all on function private.profile_next_version(), private.auth_phone_e164(text), private.sync_auth_identity()
  from public, anon, authenticated, service_role, edge_command;

-- Installing the triggers takes a write-conflicting lock on auth.users until
-- commit, so an Auth write cannot slip between bootstrap and backfill.
create trigger beauty_auth_create_identity after insert on auth.users
  for each row when (new.deleted_at is null) execute function private.sync_auth_identity();
create trigger beauty_auth_sync_phone after update of phone, deleted_at on auth.users
  for each row when (old.phone is distinct from new.phone or old.deleted_at is distinct from new.deleted_at)
  execute function private.sync_auth_identity();

insert into public.profiles (user_id, phone_e164)
  select id, private.auth_phone_e164(phone) from auth.users where deleted_at is null
  on conflict (user_id) do nothing;
insert into public.engagement_preferences (user_id)
  select id from auth.users where deleted_at is null
  on conflict (user_id) do nothing;
