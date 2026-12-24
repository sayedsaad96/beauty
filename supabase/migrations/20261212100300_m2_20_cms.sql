create type public.cms_status as enum ('DRAFT','PUBLISHED','ARCHIVED');
create table public.editorial_collections (
 id uuid primary key default gen_random_uuid(), title text not null check (btrim(title) <> ''), subtitle text,
 cover_media_id uuid references public.media_assets(id), placement text not null check (placement in ('HOME_HERO','HOME_BANNER','COLLECTION')),
 area_scope uuid[] not null default '{}', status public.cms_status not null default 'DRAFT', rights_verified boolean not null default false,
 publish_reason text, published_by uuid references auth.users(id), published_at timestamptz,
 version integer not null default 1 check (version > 0), created_at timestamptz not null default now()
);
create table public.editorial_items (
 id uuid primary key default gen_random_uuid(), collection_id uuid not null references public.editorial_collections(id) on delete cascade,
 item_type text not null check (item_type in ('PORTFOLIO_ITEM','BRAND','CATEGORY','PLATFORM_MEDIA')),
 item_id uuid not null, sort integer not null default 0, unique (collection_id,item_type,item_id)
);
alter table public.editorial_collections enable row level security;
alter table public.editorial_items enable row level security;
revoke all on public.editorial_collections, public.editorial_items from public, anon, authenticated, service_role, edge_command;

-- Resolve only the public CMS copy. Private Storage keys never enter the projection.
create function private.cms_public_media_path(p_media_id uuid) returns text
language sql stable security definer set search_path = '' as $$
  select 'cms/' || a.content_hash || '.webp' from public.media_assets a
  where a.id=p_media_id and a.owner_type='PLATFORM' and a.status='READY'
    and a.mime='image/webp' and a.content_hash ~ '^[0-9a-f]{64}$'
    and exists (
      select 1 from storage.objects o join storage.buckets b on b.id=o.bucket_id
      where o.bucket_id='public-platform' and b.public and o.name='cms/' || a.content_hash || '.webp'
    );
$$;
revoke all on function private.cms_public_media_path(uuid) from public, anon, authenticated, service_role, edge_command;
-- Referenced by OID inside the invoker view and policy. Client roles have no schema usage.
grant execute on function private.cms_public_media_path(uuid) to anon, authenticated;

create table public.public_home_projection (
 id uuid primary key references public.editorial_collections(id) on delete cascade,
 title text not null, subtitle text, placement text not null, area_scope uuid[] not null,
 published_at timestamptz, public_cover_media_id uuid
);
create table public.public_home_item_projection (
 id uuid primary key references public.editorial_items(id) on delete cascade,
 collection_id uuid not null references public.public_home_projection(id) on delete cascade,
 item_type text not null, item_id uuid not null, sort integer not null
);
alter table public.public_home_projection enable row level security;
alter table public.public_home_item_projection enable row level security;
revoke all on public.public_home_projection, public.public_home_item_projection from public, anon, authenticated, service_role, edge_command;
grant select on public.public_home_projection, public.public_home_item_projection to anon, authenticated;
create function private.home_collections_enabled() returns boolean language sql stable security definer set search_path = ''
 as $$ select command._flag_enabled('editorial_collections_rail') $$;
revoke all on function private.home_collections_enabled() from public, anon, authenticated, service_role, edge_command;
grant execute on function private.home_collections_enabled() to anon, authenticated;
create policy home_read on public.public_home_projection for select to anon, authenticated
 using (placement <> 'COLLECTION' or private.home_collections_enabled());
create policy home_item_read on public.public_home_item_projection for select to anon, authenticated using (
 exists (select 1 from public.public_home_projection c where c.id = collection_id)
 and ((item_type = 'BRAND' and exists (select 1 from public.public_brand_projection b where b.id = item_id))
   or (item_type = 'PORTFOLIO_ITEM' and exists (select 1 from public.public_portfolio_projection p where p.id = item_id))
   or (item_type = 'CATEGORY' and exists (select 1 from public.public_categories c where c.id = item_id))
   or (item_type = 'PLATFORM_MEDIA' and private.cms_public_media_path(item_id) is not null))
);
create view public.v_public_home_content with (security_invoker = true) as
 select c.id, c.title, c.subtitle, c.placement, c.area_scope, c.published_at,
   private.cms_public_media_path(c.public_cover_media_id) as cover_public_path,
   coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'type', i.item_type, 'sort', i.sort,
     'data', case i.item_type when 'BRAND' then to_jsonb(b) when 'PORTFOLIO_ITEM' then to_jsonb(p) when 'CATEGORY' then to_jsonb(cat)
       when 'PLATFORM_MEDIA' then jsonb_build_object('id',i.item_id,'public_path',private.cms_public_media_path(i.item_id)) end) order by i.sort, i.id)
     from public.public_home_item_projection i
     left join public.v_public_brands b on i.item_type = 'BRAND' and b.id = i.item_id
     left join public.v_public_portfolio p on i.item_type = 'PORTFOLIO_ITEM' and p.id = i.item_id
     left join public.v_public_categories cat on i.item_type = 'CATEGORY' and cat.id = i.item_id
     where i.collection_id = c.id), '[]'::jsonb) as items
 from public.public_home_projection c;
revoke all on public.v_public_home_content from public, anon, authenticated, service_role, edge_command;
grant select on public.v_public_home_content to anon, authenticated;
-- NULL represents no selected area and returns global content only.
create function public.public_home_content_for_area(p_area_id uuid) returns setof public.v_public_home_content
 language sql stable security invoker set search_path = '' as $$
 select * from public.v_public_home_content c where cardinality(c.area_scope) = 0 or p_area_id = any(c.area_scope)
 $$;
revoke all on function public.public_home_content_for_area(uuid) from public, anon, authenticated, service_role, edge_command;
grant execute on function public.public_home_content_for_area(uuid) to anon, authenticated;

create function private.sync_home_collection() returns trigger language plpgsql security definer set search_path = '' as $$
begin
 if tg_op = 'DELETE' then return old; end if;
 if new.status = 'PUBLISHED' and new.rights_verified then
   insert into public.public_home_projection(id,title,subtitle,placement,area_scope,published_at,public_cover_media_id)
    values(new.id,new.title,new.subtitle,new.placement,new.area_scope,new.published_at,
      case when private.cms_public_media_path(new.cover_media_id) is not null then new.cover_media_id end)
    on conflict(id) do update set title=excluded.title, subtitle=excluded.subtitle, placement=excluded.placement,
      area_scope=excluded.area_scope, published_at=excluded.published_at,public_cover_media_id=excluded.public_cover_media_id;
   insert into public.public_home_item_projection(id,collection_id,item_type,item_id,sort)
    select i.id,i.collection_id,i.item_type,i.item_id,i.sort from public.editorial_items i where i.collection_id=new.id
    on conflict(id) do update set collection_id=excluded.collection_id,item_type=excluded.item_type,item_id=excluded.item_id,sort=excluded.sort;
 else delete from public.public_home_projection where id=new.id; end if;
 return new;
end $$;
create function private.sync_home_item() returns trigger language plpgsql security definer set search_path = '' as $$
begin
 if tg_op = 'DELETE' then return old; end if;
 delete from public.public_home_item_projection where id=new.id;
 insert into public.public_home_item_projection(id,collection_id,item_type,item_id,sort)
  select new.id,new.collection_id,new.item_type,new.item_id,new.sort where exists(select 1 from public.public_home_projection c where c.id=new.collection_id);
 return new;
end $$;
create trigger editorial_collection_sync after insert or update on public.editorial_collections for each row execute function private.sync_home_collection();
create trigger editorial_item_sync after insert or update on public.editorial_items for each row execute function private.sync_home_item();
revoke all on function private.sync_home_collection(), private.sync_home_item() from public, anon, authenticated, service_role, edge_command;
-- Serialize cross-table maintenance, including concurrent item edits and withdrawal.
create table private.home_projection_revision(singleton boolean primary key default true check(singleton), revision bigint not null default 0);
insert into private.home_projection_revision default values;
create function private.lock_home_projection() returns trigger language plpgsql security definer set search_path='' as $$
begin
 update private.home_projection_revision set revision=revision+1 where singleton;
 return null;
end $$;
create trigger editorial_collection_lock before insert or update or delete on public.editorial_collections for each statement execute function private.lock_home_projection();
create trigger editorial_item_lock before insert or update or delete on public.editorial_items for each statement execute function private.lock_home_projection();
revoke all on function private.lock_home_projection() from public, anon, authenticated, service_role, edge_command;
