create table public.areas (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid,
  level text not null check (level in ('GOVERNORATE', 'CITY', 'DISTRICT')),
  parent_level text generated always as (
    case level when 'CITY' then 'GOVERNORATE' when 'DISTRICT' then 'CITY' end
  ) stored,
  name_ar text not null,
  name_norm text generated always as (public.ar_normalize(name_ar)) stored,
  is_active boolean not null default true,
  sort integer not null default 0,
  created_at timestamptz not null default now(),
  version integer not null default 1 check (version > 0),
  constraint areas_parent_level_check check ((parent_id is null) = (level = 'GOVERNORATE')),
  constraint areas_name_not_empty check (name_norm <> ''),
  constraint areas_name_within_parent unique nulls not distinct (parent_id, name_norm),
  constraint areas_id_level_key unique (id, level),
  constraint areas_parent_hierarchy foreign key (parent_id, parent_level) references public.areas (id, level)
);

create table public.service_categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name_ar text not null check (btrim(name_ar) <> ''),
  icon_key text not null check (btrim(icon_key) <> ''),
  sort integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  version integer not null default 1 check (version > 0)
);

create type public.legal_doc_type as enum (
  'TERMS', 'PRIVACY', 'CONTENT_POLICY', 'COLLABORATION_TERMS', 'HOME_VISIT_SAFETY', 'RIGHTS_DECLARATION'
);

create table public.legal_documents (
  id uuid primary key default gen_random_uuid(),
  doc_type public.legal_doc_type not null,
  version integer not null check (version > 0),
  locale text not null check (btrim(locale) <> ''),
  body_md text not null check (btrim(body_md) <> ''),
  status text not null default 'DRAFT' check (status in ('DRAFT', 'PUBLISHED', 'RETIRED')),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  unique (doc_type, locale, version),
  check (status <> 'PUBLISHED' or published_at is not null)
);

create table public.app_config (
  key text primary key check (btrim(key) <> ''),
  value jsonb not null,
  value_type text not null,
  description text not null,
  client_visible boolean not null default false,
  updated_by uuid,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  version integer not null default 1 check (version > 0),
  check (value_type = jsonb_typeof(value) and value_type <> 'null')
);

create table public.feature_flags (
  id uuid primary key default gen_random_uuid(),
  key text not null check (btrim(key) <> ''),
  environment text not null check (environment in ('dev', 'staging', 'prod')),
  enabled boolean not null default false,
  stage text not null check (stage in ('P0_CONFIG', 'P1', 'BILLING_GATED')),
  locked_reason text check (locked_reason is null or btrim(locked_reason) <> ''),
  client_visible boolean not null default false,
  updated_by uuid,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  version integer not null default 1 check (version > 0),
  unique (key, environment),
  constraint feature_flags_first_casting_lock check (
    key <> 'first_casting_review_required' or (enabled and locked_reason is not null)
  ),
  constraint feature_flags_v1_billing_gate check (
    key not in ('PAID_SUBSCRIPTIONS', 'MARKETPLACE_COMMISSION') or (stage = 'BILLING_GATED' and not enabled)
  )
);

create table public.eligibility_policies (
  version integer primary key check (version > 0),
  rules jsonb not null check (jsonb_typeof(rules) = 'object'),
  status text not null default 'DRAFT' check (status in ('DRAFT', 'APPROVED', 'RETIRED')),
  approved_by uuid,
  approved_at timestamptz,
  legal_ref text,
  created_at timestamptz not null default now()
);

alter table public.areas enable row level security;
alter table public.service_categories enable row level security;
alter table public.legal_documents enable row level security;
alter table public.app_config enable row level security;
alter table public.feature_flags enable row level security;
alter table public.eligibility_policies enable row level security;

revoke all on public.areas, public.service_categories, public.legal_documents, public.app_config,
  public.feature_flags, public.eligibility_policies from public, anon, authenticated, service_role;

-- These tables contain only the fields available to Data API clients.
create table public.public_areas (
  id uuid primary key,
  parent_id uuid,
  level text not null,
  name_ar text not null,
  name_norm text not null,
  is_active boolean not null check (is_active),
  sort integer not null
);
create index public_areas_parent_sort_idx on public.public_areas (parent_id, sort);

create table public.public_categories (
  id uuid primary key,
  slug text not null unique,
  name_ar text not null,
  icon_key text not null,
  sort integer not null,
  is_active boolean not null check (is_active)
);

create table public.public_legal_documents (
  id uuid primary key,
  doc_type public.legal_doc_type not null,
  version integer not null,
  locale text not null,
  body_md text not null,
  status text not null check (status = 'PUBLISHED'),
  published_at timestamptz not null,
  unique (doc_type, locale, version)
);

create table public.public_config (
  key text primary key,
  value jsonb not null,
  value_type text not null
);

create table public.public_flags (
  key text not null,
  environment text not null,
  enabled boolean not null,
  stage text not null,
  primary key (key, environment)
);

alter table public.public_areas enable row level security;
alter table public.public_categories enable row level security;
alter table public.public_legal_documents enable row level security;
alter table public.public_config enable row level security;
alter table public.public_flags enable row level security;

create policy areas_public_read on public.public_areas for select to anon, authenticated using (true);
create policy categories_public_read on public.public_categories for select to anon, authenticated using (true);
create policy legal_documents_public_read on public.public_legal_documents for select to anon, authenticated using (true);
create policy app_config_public_read on public.public_config for select to anon, authenticated using (true);
create policy feature_flags_public_read on public.public_flags for select to anon, authenticated using (true);

create view public.v_public_areas with (security_invoker = true) as
  select id, parent_id, level, name_ar, name_norm, is_active, sort from public.public_areas;
create view public.v_public_categories with (security_invoker = true) as
  select id, slug, name_ar, icon_key, sort, is_active from public.public_categories;
create view public.v_public_legal_documents with (security_invoker = true) as
  select id, doc_type, version, locale, body_md, status, published_at from public.public_legal_documents;
create view public.v_public_config with (security_invoker = true) as
  select key, value, value_type from public.public_config;
create view public.v_public_flags with (security_invoker = true) as
  select key, environment, enabled, stage from public.public_flags;

revoke all on public.public_areas, public.public_categories, public.public_legal_documents,
  public.public_config, public.public_flags, public.v_public_areas, public.v_public_categories,
  public.v_public_legal_documents, public.v_public_config, public.v_public_flags
  from public, anon, authenticated, service_role;
grant select on public.public_areas, public.public_categories, public.public_legal_documents,
  public.public_config, public.public_flags, public.v_public_areas, public.v_public_categories,
  public.v_public_legal_documents, public.v_public_config, public.v_public_flags to anon, authenticated;

-- A write to this row serializes cross-level changes. Under repeatable read a
-- stale writer must retry rather than republish a child of a hidden ancestor.
create table private.area_projection_revision (
  singleton boolean primary key default true check (singleton),
  revision bigint not null default 0
);
insert into private.area_projection_revision default values;

create function private.lock_area_projection()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  update private.area_projection_revision set revision = revision + 1 where singleton;
  return null;
end;
$$;

create function private.sync_public_areas()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  merge into public.public_areas as target
  using (
    with recursive published as (
      select id, parent_id, level, name_ar, name_norm, is_active, sort
      from public.areas where parent_id is null and is_active
      union all
      select child.id, child.parent_id, child.level, child.name_ar, child.name_norm, child.is_active, child.sort
      from public.areas as child join published as parent on child.parent_id = parent.id
      where child.is_active
    )
    select id, parent_id, level, name_ar, name_norm, is_active, sort from published
  ) as source on target.id = source.id
  when matched and (target.parent_id, target.level, target.name_ar, target.name_norm, target.sort)
    is distinct from (source.parent_id, source.level, source.name_ar, source.name_norm, source.sort) then
    update set parent_id = source.parent_id, level = source.level, name_ar = source.name_ar,
      name_norm = source.name_norm, sort = source.sort
  when not matched by target then
    insert (id, parent_id, level, name_ar, name_norm, is_active, sort)
    values (source.id, source.parent_id, source.level, source.name_ar, source.name_norm, source.is_active, source.sort)
  when not matched by source then delete;
  return null;
end;
$$;

create trigger areas_lock_projection before insert or update or delete or truncate on public.areas
  for each statement execute function private.lock_area_projection();
create trigger areas_sync_projection after insert or update or delete or truncate on public.areas
  for each statement execute function private.sync_public_areas();

create function private.sync_public_categories()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op <> 'INSERT' then
    delete from public.public_categories where id = old.id;
  end if;
  if tg_op <> 'DELETE' and new.is_active then
    insert into public.public_categories (id, slug, name_ar, icon_key, sort, is_active)
    values (new.id, new.slug, new.name_ar, new.icon_key, new.sort, new.is_active);
  end if;
  return null;
end;
$$;

create function private.sync_public_legal_documents()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op <> 'INSERT' then
    delete from public.public_legal_documents where id = old.id;
  end if;
  if tg_op <> 'DELETE' and new.status = 'PUBLISHED' then
    insert into public.public_legal_documents (id, doc_type, version, locale, body_md, status, published_at)
    values (new.id, new.doc_type, new.version, new.locale, new.body_md, new.status, new.published_at);
  end if;
  return null;
end;
$$;

create function private.sync_public_config()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op <> 'INSERT' then
    delete from public.public_config where key = old.key;
  end if;
  if tg_op <> 'DELETE' and new.client_visible then
    insert into public.public_config (key, value, value_type) values (new.key, new.value, new.value_type);
  end if;
  return null;
end;
$$;

create function private.sync_public_flags()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op <> 'INSERT' then
    delete from public.public_flags where key = old.key and environment = old.environment;
  end if;
  if tg_op <> 'DELETE' and new.client_visible then
    insert into public.public_flags (key, environment, enabled, stage)
    values (new.key, new.environment, new.enabled, new.stage);
  end if;
  return null;
end;
$$;

create trigger service_categories_sync_projection after insert or update or delete on public.service_categories
  for each row execute function private.sync_public_categories();
create trigger legal_documents_sync_projection after insert or update or delete on public.legal_documents
  for each row execute function private.sync_public_legal_documents();
create trigger app_config_sync_projection after insert or update or delete on public.app_config
  for each row execute function private.sync_public_config();
create trigger feature_flags_sync_projection after insert or update or delete on public.feature_flags
  for each row execute function private.sync_public_flags();

create function private.clear_reference_projection()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  case tg_table_name
    when 'service_categories' then truncate table public.public_categories;
    when 'legal_documents' then truncate table public.public_legal_documents;
    when 'app_config' then truncate table public.public_config;
    when 'feature_flags' then truncate table public.public_flags;
    else raise exception 'Unsupported reference projection source';
  end case;
  return null;
end;
$$;

create trigger service_categories_clear_projection after truncate on public.service_categories
  for each statement execute function private.clear_reference_projection();
create trigger legal_documents_clear_projection after truncate on public.legal_documents
  for each statement execute function private.clear_reference_projection();
create trigger app_config_clear_projection after truncate on public.app_config
  for each statement execute function private.clear_reference_projection();
create trigger feature_flags_clear_projection after truncate on public.feature_flags
  for each statement execute function private.clear_reference_projection();

revoke all on function private.lock_area_projection(), private.sync_public_areas(), private.sync_public_categories(),
  private.sync_public_legal_documents(), private.sync_public_config(), private.sync_public_flags(),
  private.clear_reference_projection() from public, anon, authenticated, service_role, edge_command;
