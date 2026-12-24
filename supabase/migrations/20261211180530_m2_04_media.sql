create type public.portfolio_publish_status as enum ('DRAFT','PUBLISHED','HIDDEN','REMOVED_BY_MODERATION');

create table public.media_assets (
  id uuid primary key default gen_random_uuid(),
  owner_type text not null check (owner_type in ('BRAND','MODEL','USER','PLATFORM')),
  owner_id uuid not null,
  bucket text not null check (bucket in ('private-media','model-media')),
  path_full text not null,
  path_thumb text not null,
  mime text not null check (mime in ('image/jpeg','image/webp')),
  bytes bigint not null check (bytes > 0),
  width integer check (width > 0 and width <= 2048),
  height integer check (height > 0 and height <= 2048),
  content_hash text,
  status text not null default 'UPLOADING' check (status in ('UPLOADING','READY','REJECTED')),
  uploaded_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  check ((owner_type = 'MODEL' and bucket = 'model-media') or (owner_type <> 'MODEL' and bucket = 'private-media')),
  check (status <> 'READY' or (width is not null and height is not null)),
  unique (bucket, path_full), unique (bucket, path_thumb)
);
create table public.portfolio_items (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id) on delete cascade,
  media_asset_id uuid not null references public.media_assets(id),
  title text, caption text,
  category_id uuid references public.service_categories(id),
  publish_status public.portfolio_publish_status not null default 'DRAFT',
  source text not null default 'SELF_OWNED' check (source in ('SELF_OWNED','COLLABORATION')),
  source_agreement_id uuid,
  rights_evidence_id uuid,
  public_path text unique check (public_path is null or public_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'),
  sort integer not null default 0,
  published_at timestamptz,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now()
);
create table public.rights_evidence (
  id uuid primary key default gen_random_uuid(),
  portfolio_item_id uuid not null references public.portfolio_items(id) on delete cascade,
  kind text not null check (kind in ('SELF_DECLARATION','AGREEMENT_RIGHTS')),
  declaration_doc_version text,
  agreement_version_ids uuid[] not null default '{}',
  all_subjects_consented boolean not null default false,
  photographer_rights_declared boolean not null default false,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  unique (portfolio_item_id, id)
);
alter table public.portfolio_items add constraint portfolio_rights_same_item_fk
  foreign key (id, rights_evidence_id) references public.rights_evidence(portfolio_item_id, id) deferrable initially immediate;
create table public.portfolio_service_links (
  portfolio_item_id uuid not null references public.portfolio_items(id) on delete cascade,
  branch_service_id uuid not null references public.branch_services(id) on delete cascade,
  primary key (portfolio_item_id, branch_service_id)
);
create function private.validate_portfolio_link() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.portfolio_items p join public.branch_services bs on bs.id = new.branch_service_id and bs.brand_id = p.brand_id where p.id = new.portfolio_item_id) then
    raise exception 'portfolio service must belong to the same brand' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger validate_portfolio_link before insert or update on public.portfolio_service_links for each row execute function private.validate_portfolio_link();

alter table public.profiles add constraint profiles_avatar_media_fk foreign key (avatar_media_id) references public.media_assets(id);
create function private.validate_profile_avatar() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.avatar_media_id is not null and not exists (select 1 from public.media_assets a where a.id = new.avatar_media_id and a.owner_type = 'USER' and a.owner_id = new.user_id and a.status = 'READY' and a.bucket = 'private-media') then
    raise exception 'avatar must be a ready asset owned by the user' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger validate_profile_avatar before insert or update of avatar_media_id on public.profiles for each row execute function private.validate_profile_avatar();

alter table public.media_assets enable row level security;
alter table public.portfolio_items enable row level security;
alter table public.portfolio_service_links enable row level security;
alter table public.rights_evidence enable row level security;
revoke all on public.media_assets, public.portfolio_items, public.portfolio_service_links, public.rights_evidence from public, anon, authenticated, service_role, edge_command;
grant select on public.media_assets, public.portfolio_items, public.portfolio_service_links, public.rights_evidence to authenticated;
create policy media_owner_read on public.media_assets for select to authenticated using ((owner_type in ('USER','MODEL') and owner_id = (select auth.uid()) and (select authz.auth_is_active())) or (owner_type = 'BRAND' and authz.auth_brand_role(owner_id) is not null));
create policy portfolio_brand_read on public.portfolio_items for select to authenticated using (authz.auth_brand_role(brand_id) is not null);
create policy portfolio_links_brand_read on public.portfolio_service_links for select to authenticated using (exists (select 1 from public.portfolio_items p where p.id = portfolio_item_id and authz.auth_brand_role(p.brand_id) is not null));
create policy rights_brand_read on public.rights_evidence for select to authenticated using (exists (select 1 from public.portfolio_items p where p.id = portfolio_item_id and authz.auth_brand_role(p.brand_id) is not null));

create table public.public_portfolio_projection (
  id uuid primary key references public.portfolio_items(id) on delete cascade,
  brand_id uuid not null,
  title text, caption text, category_id uuid,
  public_path text not null,
  sort integer not null,
  published_at timestamptz,
  linked_services jsonb not null,
  bookable_now boolean not null
);
alter table public.public_portfolio_projection enable row level security;
revoke all on public.public_portfolio_projection from public, anon, authenticated, service_role, edge_command;
grant select on public.public_portfolio_projection to anon, authenticated;
create policy public_portfolio_read on public.public_portfolio_projection for select to anon, authenticated using (true);
create view public.v_public_portfolio with (security_invoker = true) as select * from public.public_portfolio_projection;
grant select on public.v_public_portfolio to anon, authenticated;

create function private.refresh_portfolio_projection() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- Rebuild in the source transaction, including eligibility changes in related rows.
  delete from public.public_portfolio_projection;
  insert into public.public_portfolio_projection (id, brand_id, title, caption, category_id, public_path, sort, published_at, linked_services, bookable_now)
  select p.id, p.brand_id, p.title, p.caption, p.category_id, p.public_path, p.sort, p.published_at,
    connected.services, connected.services <> '[]'::jsonb
  from public.portfolio_items p join public.brands br on br.id = p.brand_id
  join public.media_assets a on a.id = p.media_asset_id and a.owner_type = 'BRAND' and a.owner_id = p.brand_id and a.status = 'READY'
  join public.rights_evidence r on r.id = p.rights_evidence_id and r.portfolio_item_id = p.id
  cross join lateral (
    select coalesce(jsonb_agg(jsonb_build_object('id', s.service_id, 'name', s.name, 'branch_ids', s.branch_ids)
      order by s.service_id), '[]'::jsonb) as services
    from (
      select bs.service_id, bs.name, jsonb_agg(distinct bs.branch_id order by bs.branch_id) as branch_ids
      from public.portfolio_service_links link
      join public.public_service_projection bs on bs.id = link.branch_service_id and bs.brand_id = p.brand_id
      where link.portfolio_item_id = p.id
      group by bs.service_id, bs.name
    ) s
  ) connected
  where p.publish_status = 'PUBLISHED' and br.brand_status = 'PUBLISHED' and p.public_path is not null
    and p.source = 'SELF_OWNED' and r.kind = 'SELF_DECLARATION' and r.declaration_doc_version is not null
    and r.all_subjects_consented and r.photographer_rights_declared;
  return null;
end $$;
create trigger portfolio_projection_item after insert or update or delete or truncate on public.portfolio_items for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_rights after insert or update or delete or truncate on public.rights_evidence for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_assets after insert or update or delete or truncate on public.media_assets for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_links after insert or update or delete or truncate on public.portfolio_service_links for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_brands after insert or update or delete or truncate on public.brands for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_services after insert or update or delete or truncate on public.services for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_branches after insert or update or delete or truncate on public.branches for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_branch_services after insert or update or delete or truncate on public.branch_services for each statement execute function private.refresh_portfolio_projection();
create trigger portfolio_projection_categories after insert or update or delete on public.service_categories for each statement execute function private.refresh_portfolio_projection();
revoke all on function private.validate_portfolio_link(), private.validate_profile_avatar(), private.refresh_portfolio_projection() from public, anon, authenticated, service_role, edge_command;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
select bucket.id, bucket.id, bucket.is_public,
  coalesce((select (value #>> '{}')::bigint from public.app_config where key = 'max_image_bytes' and value_type = 'number'), 3145728),
  array['image/jpeg','image/webp']::text[]
from (values ('public-portfolio', true), ('public-platform', true), ('private-media', false), ('model-media', false)) as bucket(id, is_public)
on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;
create policy public_media_read on storage.objects for select to anon, authenticated using (
  bucket_id = 'public-platform' or (bucket_id = 'public-portfolio' and exists (
    select 1 from public.public_portfolio_projection p where p.public_path = split_part(name, '/', 1)
  ))
);
-- Direct client writes and private object listings have no policy. Signed uploads are issued by trusted Edge code.
-- Match the catalog projection lock so source mutations across both projections serialize.
create function private.lock_portfolio_projection() returns trigger language plpgsql security definer set search_path = '' as $$
begin perform pg_catalog.pg_advisory_xact_lock(73024002); return null; end $$;
do $$ declare t text; begin
  foreach t in array array['portfolio_items','rights_evidence','media_assets','portfolio_service_links','brands','services','branches','branch_services'] loop
    execute format('create trigger portfolio_lock before insert or update or delete or truncate on public.%I for each statement execute function private.lock_portfolio_projection()', t);
  end loop;
end $$;
revoke all on function private.lock_portfolio_projection() from public, anon, authenticated, service_role, edge_command;
create function private.prevent_portfolio_brand_mismatch() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.brand_id is distinct from old.brand_id and exists (
    select 1 from public.portfolio_service_links l
    join public.portfolio_items p on p.id = l.portfolio_item_id
    join public.branch_services bs on bs.id = l.branch_service_id
    where ((tg_table_name = 'portfolio_items' and p.id = old.id and bs.brand_id <> new.brand_id)
       or (tg_table_name = 'branch_services' and bs.id = old.id and p.brand_id <> new.brand_id))
  ) then raise exception 'portfolio service must belong to the same brand' using errcode = '23514'; end if;
  return new;
end $$;
create trigger portfolio_brand_guard before update of brand_id on public.portfolio_items for each row execute function private.prevent_portfolio_brand_mismatch();
create trigger portfolio_brand_guard before update of brand_id on public.branch_services for each row execute function private.prevent_portfolio_brand_mismatch();
revoke all on function private.prevent_portfolio_brand_mismatch() from public, anon, authenticated, service_role, edge_command;
-- Preserve the exact withdrawn generation for a retryable trusted cleanup worker.
create table private.portfolio_publication_cleanup (
  public_path text primary key,
  enqueued_at timestamptz not null default now(),
  completed_at timestamptz
);
revoke all on private.portfolio_publication_cleanup from public, anon, authenticated, service_role, edge_command;
create function private.capture_portfolio_withdrawal() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if old.public_path is not null and (tg_op = 'DELETE' or new.public_path is distinct from old.public_path or new.publish_status <> 'PUBLISHED' or new.rights_evidence_id is distinct from old.rights_evidence_id or new.media_asset_id is distinct from old.media_asset_id or new.brand_id is distinct from old.brand_id) then
    insert into private.portfolio_publication_cleanup(public_path) values (old.public_path) on conflict do nothing;
    if tg_op <> 'DELETE' and new.publish_status <> 'PUBLISHED' then
      new.public_path := null;
    elsif tg_op <> 'DELETE' and new.public_path = old.public_path then
      new.public_path := null;
      new.publish_status := 'HIDDEN';
    end if;
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $$;
create trigger portfolio_capture_withdrawal before update or delete on public.portfolio_items for each row execute function private.capture_portfolio_withdrawal();
create function private.withdraw_invalid_rights() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.kind <> 'SELF_DECLARATION' or new.declaration_doc_version is null or not new.all_subjects_consented or not new.photographer_rights_declared then
    update public.portfolio_items set publish_status = 'HIDDEN' where rights_evidence_id = new.id and publish_status = 'PUBLISHED';
  end if;
  return new;
end $$;
create trigger portfolio_rights_withdrawal after update on public.rights_evidence for each row execute function private.withdraw_invalid_rights();
revoke all on function private.capture_portfolio_withdrawal(), private.withdraw_invalid_rights() from public, anon, authenticated, service_role, edge_command;
create function private.protect_profile_avatar_asset() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.profiles p where p.avatar_media_id = old.id and
    (new.owner_type <> 'USER' or new.owner_id <> p.user_id or new.bucket <> 'private-media' or new.status <> 'READY')) then
    raise exception 'asset is in use as a profile avatar' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger protect_profile_avatar_asset before update of owner_type, owner_id, bucket, status on public.media_assets for each row execute function private.protect_profile_avatar_asset();
revoke all on function private.protect_profile_avatar_asset() from public, anon, authenticated, service_role, edge_command;
create function private.prevent_reused_publication_key() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.public_path is not null and exists (select 1 from private.portfolio_publication_cleanup q where q.public_path = new.public_path) then
    raise exception 'withdrawn publication key cannot be reused' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger portfolio_publication_key_guard before insert or update of public_path on public.portfolio_items for each row execute function private.prevent_reused_publication_key();
revoke all on function private.prevent_reused_publication_key() from public, anon, authenticated, service_role, edge_command;

