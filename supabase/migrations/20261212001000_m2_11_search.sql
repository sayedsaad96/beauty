-- This table contains only already-public projection fields. Projection row triggers
-- make withdrawal immediate and do not rescan unrelated brands.
create table public.search_documents (
 kind text not null check (kind in ('BRAND','SERVICE','LOOK')),
 ref_id uuid not null, brand_id uuid not null, text_norm text not null,
 published_at timestamptz, published boolean not null default true,
 primary key(kind, ref_id)
);
create index search_documents_text_trgm on public.search_documents using gin (text_norm extensions.gin_trgm_ops);
create index search_documents_brand on public.search_documents(brand_id);
create index public_service_projection_service on public.public_service_projection(service_id,id);
grant usage on schema extensions to anon, authenticated;
grant execute on function public.ar_normalize(text), extensions.similarity(text,text), extensions.similarity_op(text,text) to anon, authenticated;
alter table public.search_documents enable row level security;
revoke all on public.search_documents from public, anon, authenticated, service_role, edge_command;
grant select on public.search_documents to anon, authenticated;
create policy search_documents_read on public.search_documents for select to anon, authenticated using (published);

create function private.refresh_search_brand(p_brand uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
 delete from public.search_documents where brand_id=p_brand;
 insert into public.search_documents(kind,ref_id,brand_id,text_norm,published_at)
 select 'BRAND', b.id,b.id,public.ar_normalize(concat_ws(' ',b.name,b.description)),b.published_at
 from public.public_brand_projection b where b.id=p_brand;
 insert into public.search_documents(kind,ref_id,brand_id,text_norm,published_at)
 select distinct on (s.service_id) 'SERVICE',s.service_id,s.brand_id,public.ar_normalize(concat_ws(' ',s.name,s.description,b.name)),b.published_at
 from public.public_service_projection s join public.public_brand_projection b on b.id=s.brand_id
 where s.brand_id=p_brand order by s.service_id,s.id;
 insert into public.search_documents(kind,ref_id,brand_id,text_norm,published_at)
 select 'LOOK',p.id,p.brand_id,public.ar_normalize(concat_ws(' ',p.title,p.caption,b.name)),p.published_at
 from public.public_portfolio_projection p join public.public_brand_projection b on b.id=p.brand_id where p.brand_id=p_brand;
end $$;
create function private.refresh_search_service(p_service uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
 delete from public.search_documents where kind='SERVICE' and ref_id=p_service;
 insert into public.search_documents(kind,ref_id,brand_id,text_norm,published_at)
 select 'SERVICE',s.service_id,s.brand_id,public.ar_normalize(concat_ws(' ',s.name,s.description,b.name)),b.published_at
 from public.public_service_projection s join public.public_brand_projection b on b.id=s.brand_id
 where s.service_id=p_service order by s.id limit 1;
end $$;
create function private.search_projection_changed() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='public_brand_projection' then
  if tg_op <> 'INSERT' then perform private.refresh_search_brand(old.id); end if;
  if tg_op <> 'DELETE' and (tg_op='INSERT' or new.id is distinct from old.id) then perform private.refresh_search_brand(new.id); end if;
 elsif tg_table_name='public_service_projection' then
  if tg_op <> 'INSERT' then perform private.refresh_search_service(old.service_id); end if;
  if tg_op <> 'DELETE' and (tg_op='INSERT' or new.service_id is distinct from old.service_id) then
   perform private.refresh_search_service(new.service_id);
  end if;
 else
  if tg_op <> 'INSERT' then delete from public.search_documents where kind='LOOK' and ref_id=old.id; end if;
  if tg_op <> 'DELETE' then
   insert into public.search_documents(kind,ref_id,brand_id,text_norm,published_at)
   select 'LOOK',p.id,p.brand_id,public.ar_normalize(concat_ws(' ',p.title,p.caption,b.name)),p.published_at
   from public.public_portfolio_projection p join public.public_brand_projection b on b.id=p.brand_id where p.id=new.id;
  end if;
 end if;
 return null;
end $$;
create trigger search_refresh after insert or update or delete on public.public_brand_projection for each row execute function private.search_projection_changed();
create trigger search_refresh after insert or update or delete on public.public_service_projection for each row execute function private.search_projection_changed();
create trigger search_refresh after insert or update or delete on public.public_portfolio_projection for each row execute function private.search_projection_changed();
revoke all on function private.refresh_search_brand(uuid), private.refresh_search_service(uuid), private.search_projection_changed() from public,anon,authenticated,service_role,edge_command;
do $$ declare b uuid; begin for b in select id from public.public_brand_projection loop perform private.refresh_search_brand(b); end loop; end $$;

-- The cursor is an opaque JSON tuple from next_cursor, ordered by the exact
-- same keys as the result. A changing catalog can naturally change later pages.
create function public.search_catalog(q text default null, kind text default null, area_id uuid default null,
 category_id uuid default null, location_mode public.location_mode default null,
 price_min numeric default null, price_max numeric default null, "limit" integer default 20, cursor jsonb default null)
returns table (result_kind text, ref_id uuid, brand_id uuid, name text, cover_public_path text,
 primary_area_id uuid, min_price numeric, max_price numeric, requires_deposit boolean,
 requires_approval boolean, verified_rating_average numeric, verified_rating_count bigint,
 published_at timestamptz, next_cursor jsonb, look_public_path text)
language sql stable security invoker set search_path='' as $$
 with params as (select nullif(public.ar_normalize(left(coalesce(q,''),128)),'') as term),
 candidates as (
 select d.*, b.name as brand_name,b.cover_public_path,b.primary_area_id,
 case when p.term is null then 0 when d.text_norm like replace(replace(replace(p.term,'\','\\'),'%','\%'),'_','\_') || '%' escape '\' then 1 else 0 end as prefix,
 case when p.term is null then 0::real else extensions.similarity(d.text_norm,p.term) end as similarity,
 coalesce(d.published_at,'-infinity'::timestamptz) as sort_date
 from public.search_documents d join public.v_public_brands b on b.id=d.brand_id cross join params p
 where d.published and ($2 is null or d.kind=upper($2))
 and (p.term is null or d.text_norm like replace(replace(replace(p.term,'\','\\'),'%','\%'),'_','\_') || '%' escape '\' or d.text_norm operator(extensions.%) p.term)
 and ($3 is null and $4 is null and $5 is null and $6 is null and $7 is null
 or (d.kind='LOOK' and $4 is not null and $3 is null and $5 is null and $6 is null and $7 is null and exists (
   select 1 from public.v_public_portfolio l where l.id=d.ref_id and l.category_id=$4
 )) or exists (
   select 1 from public.v_public_services s join public.v_public_branches br on br.id=s.branch_id
   where s.brand_id=d.brand_id and (d.kind='BRAND' or d.kind='SERVICE' and s.service_id=d.ref_id or d.kind='LOOK' and exists (
     select 1 from public.v_public_portfolio l cross join lateral jsonb_array_elements(l.linked_services) link
     where l.id=d.ref_id and (link->>'id')::uuid=s.service_id and link->'branch_ids' @> jsonb_build_array(s.branch_id)))
   and ($4 is null or s.category_id=$4)
   and ($6 is null or s.price_amount>=$6) and ($7 is null or s.price_amount<=$7)
   and ($5 is null or $5=any(s.location_modes))
   and ($3 is null or (($5 is null or $5='IN_BRANCH') and 'IN_BRANCH'=any(s.location_modes) and br.area_id=$3)
     or (($5 is null or $5='CLIENT_HOME') and 'CLIENT_HOME'=any(s.location_modes) and exists(select 1 from public.v_public_coverage c where c.branch_id=s.branch_id and c.area_id=$3)))
 ))
 ), ranked as (
 select c.*,look.title as look_title,look.public_path,offering.*
 from candidates c left join public.v_public_portfolio look on c.kind='LOOK' and look.id=c.ref_id
 cross join lateral (
  select min(s.price_amount) as low_price,max(s.price_amount) as high_price,
    bool_or(s.deposit_mode<>'NONE') as deposit,bool_or(s.requires_approval) as approval,
    min(s.name) as service_name
  from public.v_public_services s
  where s.brand_id=c.brand_id and (c.kind='BRAND' or c.kind='SERVICE' and s.service_id=c.ref_id or c.kind='LOOK' and exists (
    select 1 from jsonb_array_elements(look.linked_services) link
    where (link->>'id')::uuid=s.service_id and link->'branch_ids' @> jsonb_build_array(s.branch_id)
  ))
 ) offering
 )
 select r.kind,r.ref_id,r.brand_id,case r.kind when 'BRAND' then r.brand_name when 'SERVICE' then r.service_name else r.look_title end,
 r.cover_public_path,r.primary_area_id,r.low_price,r.high_price,r.deposit,r.approval,null::numeric,null::bigint,r.published_at,
 jsonb_build_array(r.prefix,r.similarity,r.sort_date,r.kind,r.ref_id),r.public_path
 from ranked r
 where cursor is null or (r.prefix,r.similarity,r.sort_date,r.kind,r.ref_id) < ((cursor->>0)::integer,(cursor->>1)::real,(cursor->>2)::timestamptz,cursor->>3,(cursor->>4)::uuid)
 order by r.prefix desc,r.similarity desc,r.sort_date desc,r.kind desc,r.ref_id desc
 limit greatest(0,least(coalesce("limit",20),30));
$$;
revoke all on function public.search_catalog(text,text,uuid,uuid,public.location_mode,numeric,numeric,integer,jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function public.search_catalog(text,text,uuid,uuid,public.location_mode,numeric,numeric,integer,jsonb) to anon,authenticated;

