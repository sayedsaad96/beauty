create table private.cms_portfolio_licenses (
  id uuid primary key default gen_random_uuid(),
  portfolio_item_id uuid not null references public.portfolio_items(id) on delete cascade,
  public_path text not null,
  granted_by uuid references auth.users(id) on delete set null,
  granted_at timestamptz not null default clock_timestamp(),
  revoked_at timestamptz
);
create unique index cms_active_portfolio_license_idx on private.cms_portfolio_licenses(portfolio_item_id)
  where revoked_at is null;
alter table private.cms_portfolio_licenses enable row level security;
revoke all on private.cms_portfolio_licenses from public,anon,authenticated,service_role,edge_command;

alter table public.editorial_collections
  add column sort integer not null default 0,
  add column visible boolean not null default true,
  add column cover_portfolio_item_id uuid,
  add column cover_license_id uuid,
  add check (num_nonnulls(cover_media_id,cover_portfolio_item_id)<=1);
alter table public.editorial_items add column portfolio_license_id uuid;
alter table public.public_home_projection
  add column sort integer not null default 0,
  add column cover_portfolio_item_id uuid,
  add column cover_license_id uuid;
alter table public.public_home_item_projection add column portfolio_license_id uuid;

create function private.cms_licensed_portfolio_path(p_item uuid,p_license uuid)
returns text language sql stable security definer set search_path='' as $$
  select p.public_path || '/full'
  from private.cms_portfolio_licenses l
  join public.public_portfolio_projection p on p.id=l.portfolio_item_id and p.public_path=l.public_path
  where l.id=p_license and l.portfolio_item_id=p_item and l.revoked_at is null
    and authz.portfolio_publication_rights_current(p.id);
$$;
revoke all on function private.cms_licensed_portfolio_path(uuid,uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function private.cms_licensed_portfolio_path(uuid,uuid) to anon,authenticated;

alter policy home_read on public.public_home_projection using (
  (placement<>'COLLECTION' or private.home_collections_enabled())
  and (cover_portfolio_item_id is null or private.cms_licensed_portfolio_path(cover_portfolio_item_id,cover_license_id) is not null)
);
alter policy home_item_read on public.public_home_item_projection using (
  exists(select 1 from public.public_home_projection c where c.id=collection_id)
  and (
    (item_type='BRAND' and exists(select 1 from public.public_brand_projection b where b.id=item_id))
    or (item_type='PORTFOLIO_ITEM' and private.cms_licensed_portfolio_path(item_id,portfolio_license_id) is not null)
    or (item_type='CATEGORY' and exists(select 1 from public.public_categories c where c.id=item_id))
    or (item_type='PLATFORM_MEDIA' and private.cms_public_media_path(item_id) is not null)
  )
);

create or replace view public.v_public_home_content with (security_invoker=true) as
select c.id,c.title,c.subtitle,c.placement,c.area_scope,c.published_at,
  coalesce(private.cms_licensed_portfolio_path(c.cover_portfolio_item_id,c.cover_license_id),
    private.cms_public_media_path(c.public_cover_media_id)) as cover_public_path,
  coalesce((select jsonb_agg(jsonb_build_object('id',i.id,'type',i.item_type,'sort',i.sort,
    'data',case i.item_type when 'BRAND' then to_jsonb(b) when 'PORTFOLIO_ITEM' then to_jsonb(p)
      when 'CATEGORY' then to_jsonb(cat) when 'PLATFORM_MEDIA' then jsonb_build_object(
        'id',i.item_id,'public_path',private.cms_public_media_path(i.item_id)) end) order by i.sort,i.id)
    from public.public_home_item_projection i
    left join public.v_public_brands b on i.item_type='BRAND' and b.id=i.item_id
    left join public.v_public_portfolio p on i.item_type='PORTFOLIO_ITEM' and p.id=i.item_id
    left join public.v_public_categories cat on i.item_type='CATEGORY' and cat.id=i.item_id
    where i.collection_id=c.id),'[]'::jsonb) as items,
  c.sort,
  case when c.cover_portfolio_item_id is not null then 'public-portfolio'
    when private.cms_public_media_path(c.public_cover_media_id) is not null then 'public-platform' end as cover_public_bucket
from public.public_home_projection c;

create or replace function public.public_home_content_for_area(p_area_id uuid)
returns setof public.v_public_home_content language sql stable security invoker set search_path='' as $$
  select c.* from public.v_public_home_content c
  where cardinality(c.area_scope)=0 or (p_area_id=any(c.area_scope)
    and exists(select 1 from public.public_areas a where a.id=p_area_id))
  order by c.placement,c.sort,c.published_at desc nulls last,c.id;
$$;

create or replace function private.sync_home_collection() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if new.status='PUBLISHED' and new.rights_verified and new.visible then
    insert into public.public_home_projection(id,title,subtitle,placement,area_scope,published_at,public_cover_media_id,
      sort,cover_portfolio_item_id,cover_license_id)
    values (new.id,new.title,new.subtitle,new.placement,new.area_scope,new.published_at,
      case when private.cms_public_media_path(new.cover_media_id) is not null then new.cover_media_id end,
      new.sort,new.cover_portfolio_item_id,new.cover_license_id)
    on conflict(id) do update set title=excluded.title,subtitle=excluded.subtitle,placement=excluded.placement,
      area_scope=excluded.area_scope,published_at=excluded.published_at,public_cover_media_id=excluded.public_cover_media_id,
      sort=excluded.sort,cover_portfolio_item_id=excluded.cover_portfolio_item_id,cover_license_id=excluded.cover_license_id;
    insert into public.public_home_item_projection(id,collection_id,item_type,item_id,sort,portfolio_license_id)
    select i.id,i.collection_id,i.item_type,i.item_id,i.sort,i.portfolio_license_id
    from public.editorial_items i where i.collection_id=new.id
    on conflict(id) do update set collection_id=excluded.collection_id,item_type=excluded.item_type,
      item_id=excluded.item_id,sort=excluded.sort,portfolio_license_id=excluded.portfolio_license_id;
  else
    delete from public.public_home_projection where id=new.id;
  end if;
  return new;
end;
$$;
create or replace function private.sync_home_item() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  delete from public.public_home_item_projection where id=new.id;
  insert into public.public_home_item_projection(id,collection_id,item_type,item_id,sort,portfolio_license_id)
  select new.id,new.collection_id,new.item_type,new.item_id,new.sort,new.portfolio_license_id
  where exists(select 1 from public.public_home_projection c where c.id=new.collection_id);
  return new;
end;
$$;

create function authz._admin_editorial()
returns table(id uuid,title text,subtitle text,placement text,area_scope uuid[],status public.cms_status,sort integer,visible boolean,
  rights_verified boolean,cover_media_id uuid,cover_portfolio_item_id uuid,published_at timestamptz,version integer,items jsonb)
language sql stable security definer set search_path='' as $$
  select c.id,c.title,c.subtitle,c.placement,c.area_scope,c.status,c.sort,c.visible,c.rights_verified,c.cover_media_id,
    c.cover_portfolio_item_id,c.published_at,c.version,
    coalesce((select jsonb_agg(jsonb_build_object('item_type',i.item_type,'item_id',i.item_id,'sort',i.sort) order by i.sort,i.id)
      from public.editorial_items i where i.collection_id=c.id),'[]')
  from public.editorial_collections c where (select authz.auth_admin_can('CMS_PUBLISH') and authz.auth_is_active());
$$;
create function authz._admin_cms_areas() returns setof public.areas
language sql stable security definer set search_path='' as $$
  select a.* from public.areas a where (select authz.auth_admin_can('CMS_PUBLISH') and authz.auth_is_active());
$$;
create function authz._admin_cms_categories() returns setof public.service_categories
language sql stable security definer set search_path='' as $$
  select c.* from public.service_categories c where (select authz.auth_admin_can('CMS_PUBLISH') and authz.auth_is_active());
$$;
create view public.v_admin_editorial with (security_invoker=true) as select * from authz._admin_editorial();
create view public.v_admin_cms_areas with (security_invoker=true) as select * from authz._admin_cms_areas();
create view public.v_admin_cms_categories with (security_invoker=true) as select * from authz._admin_cms_categories();
revoke all on function authz._admin_editorial(),authz._admin_cms_areas(),authz._admin_cms_categories()
  from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_editorial(),authz._admin_cms_areas(),authz._admin_cms_categories() to authenticated;
revoke all on public.v_admin_editorial,public.v_admin_cms_areas,public.v_admin_cms_categories
  from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_editorial,public.v_admin_cms_areas,public.v_admin_cms_categories to authenticated;

create function private.cms_portfolio_license(p_item uuid) returns uuid language sql stable set search_path='' as $$
  select l.id from private.cms_portfolio_licenses l
  where l.portfolio_item_id=p_item and l.revoked_at is null and private.cms_licensed_portfolio_path(p_item,l.id) is not null;
$$;
revoke all on function private.cms_portfolio_license(uuid) from public,anon,authenticated,service_role,edge_command;

create function private.cms_check_editorial_rights(p_collection public.editorial_collections)
returns uuid language plpgsql set search_path='' as $$
declare
  cover_license uuid;
begin
  if p_collection.cover_portfolio_item_id is not null then
    cover_license := private.cms_portfolio_license(p_collection.cover_portfolio_item_id);
    if cover_license is null then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','CONTENT_RIGHTS_DENIED');
    end if;
  elsif p_collection.cover_media_id is not null then
    if private.cms_verified_platform_path(p_collection.cover_media_id) is null then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','CONTENT_RIGHTS_DENIED');
    end if;
  elsif p_collection.placement in ('HOME_HERO','HOME_BANNER') then
    perform public.raise_command_error('CONTENT_RIGHTS_DENIED','CONTENT_RIGHTS_DENIED');
  end if;

  if exists (
    select 1 from public.editorial_items i where i.collection_id=p_collection.id and not (
      (i.item_type='PORTFOLIO_ITEM' and private.cms_portfolio_license(i.item_id) is not null)
      or (i.item_type='PLATFORM_MEDIA' and private.cms_verified_platform_path(i.item_id) is not null)
      or (i.item_type='BRAND' and exists(select 1 from public.public_brand_projection b where b.id=i.item_id))
      or (i.item_type='CATEGORY' and exists(select 1 from public.public_categories c where c.id=i.item_id))
    )
  ) then perform public.raise_command_error('CONTENT_RIGHTS_DENIED','CONTENT_RIGHTS_DENIED'); end if;
  return cover_license;
end;
$$;

create function private.cms_edit_editorial(p_scope text,p jsonb,p_target uuid,p_expected integer,p_actor uuid)
returns public.editorial_collections language plpgsql set search_path='' as $$
declare
  c public.editorial_collections%rowtype;
  scope_ids uuid[];
  cover_media uuid;
  cover_portfolio uuid;
  license uuid;
  title_value text := btrim(p->>'title');
  order_value integer := coalesce((p->>'sort')::integer,0);
  item_list jsonb := coalesce(p->'items','[]');
begin
  if p_target is not null then
    select * into c from public.editorial_collections e where e.id=p_target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','EDITORIAL_NOT_FOUND'); end if;
    if c.version<>p_expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  end if;
  if p_scope='admin.upsertEditorial' then
    if c.status='PUBLISHED' and p ? 'reason_text' then
      if p-array['sort','visible','reason_text']<>'{}' or not(p ?| array['sort','visible'])
        or (p ? 'sort' and (jsonb_typeof(p->'sort') is distinct from 'number'
          or p->>'sort' !~ '^[0-9]{1,7}$' or order_value not between 0 and 1000000))
        or (p ? 'visible' and jsonb_typeof(p->'visible') is distinct from 'boolean') then
        perform public.raise_command_error('VALIDATION_ERROR','INVALID_EDITORIAL_PLACEMENT');
      end if;
      update public.editorial_collections e set sort=coalesce((p->>'sort')::integer,e.sort),
        visible=coalesce((p->>'visible')::boolean,e.visible),version=e.version+1 where e.id=c.id returning * into c;
      return c;
    end if;
    if p-array['title','subtitle','placement','cover_media_id','cover_portfolio_item_id','area_scope','items','sort']<>'{}'
      or jsonb_typeof(p->'title') is distinct from 'string' or char_length(title_value) not between 1 and 160
      or (p ? 'subtitle' and (jsonb_typeof(p->'subtitle') not in ('string','null') or char_length(p->>'subtitle')>400))
      or coalesce(p->>'placement','') not in ('HOME_HERO','HOME_BANNER','COLLECTION')
      or (p ? 'sort' and (jsonb_typeof(p->'sort') is distinct from 'number' or p->>'sort' !~ '^[0-9]{1,7}$'))
      or order_value not between 0 and 1000000
      or jsonb_typeof(coalesce(p->'area_scope','[]'))<>'array'
      or jsonb_typeof(item_list)<>'array' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_EDITORIAL_DRAFT');
    end if;
    cover_media := (p->>'cover_media_id')::uuid;
    cover_portfolio := (p->>'cover_portfolio_item_id')::uuid;
    scope_ids := array(select distinct value::uuid from jsonb_array_elements_text(coalesce(p->'area_scope','[]')));
    if num_nonnulls(cover_media,cover_portfolio)>1 or cardinality(scope_ids)>50
      or array_position(scope_ids,null) is not null or jsonb_array_length(item_list)>40
      or exists (
        select 1 from jsonb_array_elements(item_list) i(value) where jsonb_typeof(i.value)<>'object'
          or i.value-array['item_type','item_id','sort']<>'{}'
          or coalesce(i.value->>'item_type','') not in ('PORTFOLIO_ITEM','BRAND','CATEGORY','PLATFORM_MEDIA')
          or jsonb_typeof(i.value->'item_id') is distinct from 'string'
          or (i.value ? 'sort' and (jsonb_typeof(i.value->'sort') is distinct from 'number'
            or coalesce(i.value->>'sort','') !~ '^[0-9]{1,7}$' or (i.value->>'sort')::integer>1000000))
      ) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EDITORIAL_DRAFT'); end if;
    if exists(select 1 from unnest(scope_ids) s(id) where not exists(select 1 from public.public_areas a where a.id=s.id)) then
      perform public.raise_command_error('VALIDATION_ERROR','EDITORIAL_AREA_NOT_ACTIVE');
    end if;
    if p_target is null then
      insert into public.editorial_collections(title,subtitle,placement,area_scope,cover_media_id,cover_portfolio_item_id,sort)
      values (title_value,nullif(btrim(p->>'subtitle'),''),p->>'placement',scope_ids,cover_media,cover_portfolio,order_value)
      returning * into c;
    else
      if c.status<>'DRAFT' then perform public.raise_command_error('ILLEGAL_TRANSITION','EDITORIAL_DRAFT_REQUIRED'); end if;
      update public.editorial_collections e set title=title_value,subtitle=nullif(btrim(p->>'subtitle'),''),
        placement=p->>'placement',area_scope=scope_ids,cover_media_id=cover_media,cover_portfolio_item_id=cover_portfolio,
        sort=order_value,version=e.version+1
      where e.id=p_target returning * into c;
    end if;
    delete from public.editorial_items i where i.collection_id=c.id;
    insert into public.editorial_items(collection_id,item_type,item_id,sort)
    select c.id,i.value->>'item_type',(i.value->>'item_id')::uuid,coalesce((i.value->>'sort')::integer,i.ordinality::integer-1)
    from jsonb_array_elements(item_list) with ordinality i(value,ordinality);
  elsif p_scope='admin.publishEditorial' then
    if c.status<>'DRAFT' then perform public.raise_command_error('ILLEGAL_TRANSITION','EDITORIAL_DRAFT_REQUIRED'); end if;
    if p->'rights_verified' is distinct from 'true'::jsonb then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','CONTENT_RIGHTS_DENIED');
    end if;
    if exists(select 1 from unnest(c.area_scope) s(id) where not exists(select 1 from public.public_areas a where a.id=s.id)) then
      perform public.raise_command_error('VALIDATION_ERROR','EDITORIAL_AREA_NOT_ACTIVE');
    end if;
    license := private.cms_check_editorial_rights(c);
    update public.editorial_items i set portfolio_license_id=private.cms_portfolio_license(i.item_id)
    where i.collection_id=c.id and i.item_type='PORTFOLIO_ITEM';
    update public.editorial_collections e set status='PUBLISHED',rights_verified=true,cover_license_id=license,
      publish_reason=btrim(p->>'reason_text'),published_by=p_actor,published_at=clock_timestamp(),version=e.version+1
    where e.id=c.id returning * into c;
  else
    if c.status='ARCHIVED' then perform public.raise_command_error('ILLEGAL_TRANSITION','EDITORIAL_ALREADY_ARCHIVED'); end if;
    update public.editorial_collections e set status='ARCHIVED',version=e.version+1 where e.id=c.id returning * into c;
  end if;
  return c;
end;
$$;

create function private.cms_edit_reference(p_scope text,p jsonb,p_target uuid,p_expected integer)
returns table(id uuid,version integer,state text) language plpgsql set search_path='' as $$
declare
  name_value text := btrim(p->>'name_ar');
  order_value integer := coalesce((p->>'sort')::integer,0);
  active boolean := coalesce((p->>'is_active')::boolean,true);
  area public.areas%rowtype;
  category public.service_categories%rowtype;
  parent uuid := (p->>'parent_id')::uuid;
  area_level text := p->>'level';
begin
  if jsonb_typeof(p->'name_ar') is distinct from 'string' or char_length(name_value) not between 1 and 120
    or (p ? 'sort' and (jsonb_typeof(p->'sort') is distinct from 'number' or p->>'sort' !~ '^[0-9]{1,7}$'))
    or order_value not between 0 and 1000000
    or (p ? 'is_active' and jsonb_typeof(p->'is_active') is distinct from 'boolean') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_REFERENCE');
  end if;
  if p_scope='admin.manageCategories' then
    if p-array['slug','name_ar','icon_key','sort','is_active','reason_text']<>'{}'
      or coalesce(p->>'slug','') !~ '^[a-z0-9]+(-[a-z0-9]+)*$' or char_length(p->>'slug')>80
      or coalesce(p->>'icon_key','') !~ '^[a-zA-Z0-9_.-]{1,80}$' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_CATEGORY');
    end if;
    if p_target is null then
      insert into public.service_categories(slug,name_ar,icon_key,sort,is_active)
      values (p->>'slug',name_value,p->>'icon_key',order_value,active) returning * into category;
    else
      update public.service_categories c set slug=p->>'slug',name_ar=name_value,icon_key=p->>'icon_key',
        sort=order_value,is_active=active,version=c.version+1 where c.id=p_target and c.version=p_expected returning * into category;
      if not found then
        if not exists(select 1 from public.service_categories c where c.id=p_target) then
          perform public.raise_command_error('NOT_FOUND','CMS_CATEGORY_NOT_FOUND');
        end if;
        perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
      end if;
    end if;
    id := category.id;
    version := category.version;
  else
    if p-array['parent_id','level','name_ar','sort','is_active','reason_text']<>'{}'
      or coalesce(area_level,'') not in ('GOVERNORATE','CITY','DISTRICT')
      or ((parent is null) is distinct from (area_level='GOVERNORATE')) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_AREA');
    end if;
    if p_target is null then
      insert into public.areas(parent_id,level,name_ar,sort,is_active)
      values (parent,area_level,name_value,order_value,active) returning * into area;
    else
      select * into area from public.areas a where a.id=p_target;
      if not found then perform public.raise_command_error('NOT_FOUND','CMS_AREA_NOT_FOUND'); end if;
      if area.version<>p_expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
      if parent is distinct from area.parent_id or area_level<>area.level then
        perform public.raise_command_error('VALIDATION_ERROR','CMS_AREA_HIERARCHY_IMMUTABLE');
      end if;
      update public.areas a set name_ar=name_value,sort=order_value,is_active=active,version=a.version+1
      where a.id=p_target and a.version=p_expected returning * into area;
      if not found then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
    end if;
    id := area.id;
    version := area.version;
  end if;
  state := case when active then 'ACTIVE' else 'INACTIVE' end;
  return next;
end;
$$;

create function command._admin_cms_command(req jsonb,p_scope text)
returns jsonb language plpgsql set search_path='' as $$
declare
  actor uuid := command._require_admin(p_scope,'CMS_PUBLISH',true);
  p jsonb := req->'payload';
  reason text := btrim(p->>'reason_text');
  target uuid;
  expected integer;
  rid uuid;
  idem uuid;
  item record;
  editorial public.editorial_collections%rowtype;
  kind text;
  item_id uuid;
  state text;
  item_version integer;
  result jsonb;
  audit_id uuid;
begin
  if req->>'command' is distinct from p_scope or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or (req->'aggregate_id' is distinct from 'null'::jsonb and jsonb_typeof(req->'aggregate_id') is distinct from 'string') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_REQUEST');
  end if;
  target := (req->>'aggregate_id')::uuid;
  if target is null then
    if p_scope in ('admin.publishEditorial','admin.archiveEditorial') or req->'expected_version' is distinct from 'null'::jsonb then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_REQUEST');
    end if;
  elsif jsonb_typeof(req->'expected_version') is distinct from 'number' or req->>'expected_version' !~ '^[1-9][0-9]{0,9}$' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_REQUEST');
  end if;
  if (p_scope<>'admin.upsertEditorial' or p ? 'reason_text') and (
    jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(reason) not between 1 and 500
  ) then perform public.raise_command_error('VALIDATION_ERROR','CMS_REASON_REQUIRED'); end if;
  if (p_scope='admin.publishEditorial' and p-array['reason_text','rights_verified']<>'{}')
    or (p_scope='admin.archiveEditorial' and p-'reason_text'<>'{}') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_REQUEST');
  end if;
  expected := (req->>'expected_version')::integer;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,p_scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  -- Match the portfolio lock before reading a generation or writing its projection.
  perform pg_advisory_xact_lock(73024002);
  if p_scope in ('admin.manageAreas','admin.manageCategories') then
    select * into strict item from private.cms_edit_reference(p_scope,p,target,expected);
    kind := case when p_scope='admin.manageAreas' then 'area' else 'service_category' end;
    item_id := item.id;
    state := item.state;
    item_version := item.version;
  else
    editorial := private.cms_edit_editorial(p_scope,p,target,expected,actor);
    kind := 'editorial';
    item_id := editorial.id;
    state := editorial.status::text;
    item_version := editorial.version;
  end if;
  audit_id := command._audit(rid,actor,'ADMIN',p_scope,kind,item_id,null,reason,
    jsonb_build_object('version',expected),jsonb_strip_nulls(jsonb_build_object('state',state,'version',item_version,
      'sort',case when kind='editorial' then editorial.sort else (p->>'sort')::integer end,
      'visible',editorial.visible,'cover_media_id',editorial.cover_media_id,'cover_license_id',editorial.cover_license_id)));
  result := jsonb_build_object('request_id',rid,'entity_id',item_id,'state',state,'version',item_version,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,p_scope,idem,result);
  return result;
exception
  when unique_violation then
    perform public.raise_command_error('ILLEGAL_TRANSITION','CMS_DUPLICATE_ENTRY');
    return null;
  when data_exception or foreign_key_violation or check_violation then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CMS_REQUEST');
    return null;
end;
$$;
create function command.admin_upsert_editorial(jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._admin_cms_command($1,'admin.upsertEditorial') $$;
create function command.admin_publish_editorial(jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._admin_cms_command($1,'admin.publishEditorial') $$;
create function command.admin_archive_editorial(jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._admin_cms_command($1,'admin.archiveEditorial') $$;
create function command.admin_manage_categories(jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._admin_cms_command($1,'admin.manageCategories') $$;
create function command.admin_manage_areas(jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._admin_cms_command($1,'admin.manageAreas') $$;
revoke all on function private.cms_check_editorial_rights(public.editorial_collections),
  private.cms_edit_editorial(text,jsonb,uuid,integer,uuid),private.cms_edit_reference(text,jsonb,uuid,integer),
  command._admin_cms_command(jsonb,text),command.admin_upsert_editorial(jsonb),command.admin_publish_editorial(jsonb),
  command.admin_archive_editorial(jsonb),command.admin_manage_categories(jsonb),command.admin_manage_areas(jsonb)
  from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_upsert_editorial(jsonb),command.admin_publish_editorial(jsonb),
  command.admin_archive_editorial(jsonb),command.admin_manage_categories(jsonb),command.admin_manage_areas(jsonb) to edge_command;

create function command.brand_set_editorial_license(req jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'brand.setEditorialLicense';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  action text := p->>'action';
  reason text := btrim(p->>'reason_text');
  target uuid;
  expected integer;
  rid uuid;
  idem uuid;
  item public.portfolio_items%rowtype;
  license private.cms_portfolio_licenses%rowtype;
  state text;
  result jsonb;
  audit_id uuid;
begin
  if req->>'command' is distinct from scope or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or jsonb_typeof(req->'expected_version') is distinct from 'number'
    or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,9}$'
    or p-array['action','rights_verified','reason_text']<>'{}'
    or coalesce(action,'') not in ('GRANT','REVOKE')
    or (action='REVOKE' and p ? 'rights_verified')
    or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(reason) not between 1 and 500 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_EDITORIAL_LICENSE');
  end if;
  target := (req->>'aggregate_id')::uuid;
  expected := (req->>'expected_version')::integer;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);
  perform pg_advisory_xact_lock(73024002);
  select * into item from public.portfolio_items q where q.id=target for update;
  if not found then perform public.raise_command_error('NOT_FOUND','PORTFOLIO_NOT_FOUND'); end if;
  perform command._lock_media_authorization(actor,'BRAND',item.brand_id);
  if not exists (select 1 from public.brand_memberships m where m.brand_id=item.brand_id and m.user_id=actor
    and m.member_role='OWNER' and m.status='ACTIVE') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','BRAND_OWNER_REQUIRED');
  end if;
  if result is not null then return result; end if;
  if item.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  select * into license from private.cms_portfolio_licenses l where l.portfolio_item_id=item.id and l.revoked_at is null;
  if action='GRANT' then
    -- A model's portfolio permission does not grant the platform editorial rights.
    if p->'rights_verified' is distinct from 'true'::jsonb or item.source<>'SELF_OWNED'
      or command._account_scope_restricted(actor,'CONTENT_PUBLISH',clock_timestamp())
      or not exists(select 1 from public.public_portfolio_projection q where q.id=item.id and q.public_path=item.public_path)
      or not authz.portfolio_publication_rights_current(item.id) then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','CONTENT_RIGHTS_DENIED');
    end if;
    if license.public_path=item.public_path then
      perform public.raise_command_error('ILLEGAL_TRANSITION','EDITORIAL_LICENSE_ALREADY_ACTIVE');
    end if;
    update private.cms_portfolio_licenses l set revoked_at=clock_timestamp() where l.id=license.id;
    insert into private.cms_portfolio_licenses(portfolio_item_id,public_path,granted_by)
    values (item.id,item.public_path,actor) returning * into license;
    state := 'GRANTED';
  else
    if license.id is null then perform public.raise_command_error('ILLEGAL_TRANSITION','EDITORIAL_LICENSE_NOT_ACTIVE'); end if;
    update private.cms_portfolio_licenses l set revoked_at=clock_timestamp() where l.id=license.id;
    state := 'REVOKED';
  end if;
  update public.portfolio_items q set version=q.version+1 where q.id=item.id returning * into item;
  audit_id := command._audit(rid,actor,'USER',scope,'portfolio_item',item.id,null,reason,null,
    jsonb_build_object('state',state,'license_id',license.id,'version',item.version));
  result := jsonb_build_object('request_id',rid,'entity_id',item.id,'state',state,'version',item.version,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_EDITORIAL_LICENSE');
  return null;
end;
$$;
revoke all on function command.brand_set_editorial_license(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.brand_set_editorial_license(jsonb) to edge_command;

create function authz._admin_cms_licensed_portfolio()
returns table(id uuid,brand_id uuid,title text,cover_public_path text)
language sql stable security definer set search_path='' as $$
  select q.id,q.brand_id,q.title,private.cms_licensed_portfolio_path(q.id,l.id)
  from private.cms_portfolio_licenses l join public.public_portfolio_projection q
    on q.id=l.portfolio_item_id and q.public_path=l.public_path
  where l.revoked_at is null and authz.portfolio_publication_rights_current(q.id)
    and (select authz.auth_admin_can('CMS_PUBLISH') and authz.auth_is_active());
$$;
create view public.v_admin_cms_licensed_portfolio with (security_invoker=true) as
select * from authz._admin_cms_licensed_portfolio();
revoke all on function authz._admin_cms_licensed_portfolio() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_cms_licensed_portfolio() to authenticated;
revoke all on public.v_admin_cms_licensed_portfolio from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_cms_licensed_portfolio to authenticated;

