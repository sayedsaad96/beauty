-- M6-01: model records are command-managed; only the owner may read model data.
create type public.model_eligibility_state as enum ('PENDING_REVIEW','ADDITIONAL_EVIDENCE_REQUIRED','ELIGIBLE','INELIGIBLE');
create type public.verification_result as enum ('PENDING','PASSED','FAILED','EXPIRED','CANCELLED');
create type public.verification_method as enum ('LIVENESS_FACE_MATCH','APPROVED_ALTERNATIVE');

create table public.model_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (display_name = btrim(display_name) and char_length(display_name) between 2 and 60),
  area_id uuid references public.areas(id),
  bio text,
  profile_photo_media_id uuid references public.media_assets(id),
  work_types text[] not null default '{}',
  compensation_preference text check (compensation_preference in ('PAID','TFP','NEGOTIABLE')),
  eligibility_state public.model_eligibility_state not null default 'PENDING_REVIEW',
  directory_visible boolean not null default false,
  status text not null default 'ACTIVE' check (status in ('ACTIVE','RESTRICTED','SUSPENDED')),
  adult_declared_at timestamptz,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now()
);
create table private.model_birthdates (
  user_id uuid primary key references public.model_profiles(user_id) on delete cascade,
  date_of_birth date not null check (isfinite(date_of_birth)),
  additional_evidence_required boolean not null default false
);
create table public.model_portfolio_items (
  id uuid primary key default gen_random_uuid(),
  model_user_id uuid not null references public.model_profiles(user_id) on delete cascade,
  media_asset_id uuid not null references public.media_assets(id),
  caption text,
  work_type text,
  sort integer not null default 0,
  is_hidden boolean not null default false,
  source text not null default 'SELF' check (source in ('SELF','COLLABORATION')),
  created_at timestamptz not null default now(),
  unique (model_user_id, media_asset_id)
);
create table public.model_open_calls (
  model_user_id uuid primary key references public.model_profiles(user_id) on delete cascade,
  project_types text[] not null default '{}',
  area_ids uuid[] not null default '{}',
  availability_note text,
  compensation_type text check (compensation_type in ('PAID','TFP','NEGOTIABLE')),
  bio text,
  is_active boolean not null default false,
  updated_at timestamptz not null default now()
);
create table public.verification_checks (
  id uuid primary key default gen_random_uuid(),
  subject_user_id uuid not null references public.model_profiles(user_id) on delete cascade,
  purpose text not null check (purpose in ('FIRST_AGREEMENT','RECHECK','OPTIONAL_EARLY')),
  method public.verification_method not null,
  provider text not null check (btrim(provider) <> ''),
  assurance_level text,
  result public.verification_result not null default 'PENDING',
  reference_media_version integer not null check (reference_media_version > 0),
  provider_session_id text not null unique check (btrim(provider_session_id) <> ''),
  checked_at timestamptz,
  expires_at timestamptz,
  evidence_ref text,
  created_at timestamptz not null default now(),
  check (expires_at is null or checked_at is null or expires_at > checked_at),
  check (result <> 'PASSED' or (checked_at is not null and expires_at is not null))
);
create index verification_checks_subject_created_idx on public.verification_checks(subject_user_id, created_at desc, id desc);
create table private.webhook_inbox (
  id uuid primary key default gen_random_uuid(),
  provider text not null check (btrim(provider) <> ''),
  external_event_id text not null unique check (btrim(external_event_id) <> ''),
  signature_valid boolean not null,
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  payload_hash text not null check (btrim(payload_hash) <> '')
);

-- Model references must point to private, ready assets owned by that model.
create function private.validate_model_media() returns trigger language plpgsql security definer set search_path = '' as $$
declare asset_id uuid; model_id uuid;
begin
  if tg_table_name = 'model_profiles' then
    asset_id := new.profile_photo_media_id; model_id := new.user_id;
  else
    asset_id := new.media_asset_id; model_id := new.model_user_id;
  end if;
  if asset_id is not null then
    perform 1 from public.media_assets a where a.id = asset_id and a.owner_type = 'MODEL'
      and a.owner_id = model_id and a.bucket = 'model-media' and a.status = 'READY' for share;
    if not found then
      raise exception 'model media must be a ready asset owned by the model' using errcode = '23514';
    end if;
  end if;
  return new;
end $$;
create trigger model_profile_media_valid before insert or update of profile_photo_media_id, user_id on public.model_profiles for each row execute function private.validate_model_media();
create trigger model_portfolio_media_valid before insert or update of media_asset_id, model_user_id on public.model_portfolio_items for each row execute function private.validate_model_media();

alter table public.model_profiles enable row level security;
alter table public.model_portfolio_items enable row level security;
alter table public.model_open_calls enable row level security;
alter table public.verification_checks enable row level security;
alter table private.model_birthdates enable row level security;
alter table private.webhook_inbox enable row level security;
revoke all on public.model_profiles, public.model_portfolio_items, public.model_open_calls, public.verification_checks, private.model_birthdates, private.webhook_inbox from public, anon, authenticated, service_role, edge_command;
grant select on public.model_profiles, public.model_portfolio_items, public.model_open_calls to authenticated;
create policy model_profiles_owner_read on public.model_profiles for select to authenticated using (user_id = (select auth.uid()) and (select authz.auth_is_active()));
create policy model_portfolio_owner_read on public.model_portfolio_items for select to authenticated using (model_user_id = (select auth.uid()) and (select authz.auth_is_active()));
create policy model_open_calls_owner_read on public.model_open_calls for select to authenticated using (model_user_id = (select auth.uid()) and (select authz.auth_is_active()));

create index model_profiles_photo_idx on public.model_profiles(profile_photo_media_id);
create index model_portfolio_items_asset_idx on public.model_portfolio_items(media_asset_id);
create function private.protect_model_media_asset() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.model_profiles p where p.profile_photo_media_id = old.id
      and (new.owner_type <> 'MODEL' or new.owner_id <> p.user_id or new.bucket <> 'model-media'))
    or exists (select 1 from public.model_portfolio_items p where p.media_asset_id = old.id
      and (new.owner_type <> 'MODEL' or new.owner_id <> p.model_user_id or new.bucket <> 'model-media')) then
    raise exception 'asset is in use by a model' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger protect_model_media_asset before update of owner_type, owner_id, bucket on public.media_assets for each row execute function private.protect_model_media_asset();
revoke all on function private.validate_model_media(), private.protect_model_media_asset() from public, anon, authenticated, service_role, edge_command;

create function command.recompute_model_eligibility(p_user_id uuid)
returns public.model_eligibility_state
language plpgsql
set search_path = ''
as $$
declare
  birthdate date;
  evidence_required boolean;
  adult_declared timestamptz;
  years_old integer;
  policy jsonb;
  registration_age integer;
  next_state public.model_eligibility_state := 'PENDING_REVIEW';
begin
  select m.adult_declared_at into adult_declared
  from public.model_profiles m where m.user_id = p_user_id for update;
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'MODEL_PROFILE_NOT_FOUND');
  end if;

  select b.date_of_birth, b.additional_evidence_required into birthdate, evidence_required
  from private.model_birthdates b where b.user_id = p_user_id for update;
  years_old := extract(year from age((statement_timestamp() at time zone 'Africa/Cairo')::date, birthdate))::integer;

  select p.rules into policy
  from public.eligibility_policies p
  where p.status = 'APPROVED'
  order by p.version desc limit 1;

  if jsonb_typeof(policy->'min_registration_age') = 'number'
     and policy->>'min_registration_age' ~ '^[0-9]{1,2}$' then
    registration_age := (policy->>'min_registration_age')::integer;
  end if;

  if years_old < 18 or (registration_age >= 18 and years_old < registration_age) then
    next_state := 'INELIGIBLE';
  elsif years_old is not null and adult_declared is not null then
    if evidence_required then
      next_state := 'ADDITIONAL_EVIDENCE_REQUIRED';
    elsif registration_age >= 18 and policy->>'contract_age_rule' = 'UNRESOLVED_18_20_BLOCKED'
          and years_old >= 21 then
      next_state := 'ELIGIBLE';
    end if;
  end if;

  update public.model_profiles set eligibility_state = next_state, version = version + 1
  where user_id = p_user_id and eligibility_state is distinct from next_state;
  return next_state;
end;
$$;

-- Future domain commands call this using their owner privileges. API roles cannot invoke it.
revoke all on function command.recompute_model_eligibility(uuid)
  from public, anon, authenticated, service_role, edge_command;

create function authz._my_model_verification_status()
returns public.verification_result
language sql stable security definer
set search_path = ''
as $$
  select case
    when v.result = 'PASSED' and v.expires_at <= statement_timestamp() then 'EXPIRED'
    else v.result
  end
  from public.verification_checks v
  where v.subject_user_id = (select auth.uid()) and (select authz.auth_is_active())
  order by v.created_at desc, v.id desc
  limit 1;
$$;

revoke all on function authz._my_model_verification_status()
  from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._my_model_verification_status() to authenticated;

create or replace view public.v_my_capabilities with (security_invoker = true) as
select (select authz.auth_is_active()) as is_client,
  (select authz._my_brand_memberships()) as brand_memberships,
  coalesce(m.status = 'ACTIVE', false) as is_model, false as is_admin,
  m.eligibility_state,
  case when m.user_id is not null then (select authz._my_model_verification_status()) end as verification_status
from public.profiles p
left join public.model_profiles m on m.user_id = p.user_id
where p.user_id = (select authz.auth_uid());
