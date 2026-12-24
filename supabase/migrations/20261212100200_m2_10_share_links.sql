-- Link tokens are capability URLs; only the currently public path is projected.
create table private.share_links (
 id uuid primary key default gen_random_uuid(), token text not null unique check (token ~ '^[0-9a-f]{48}$'),
 target_type text not null check (target_type in ('BRAND','PORTFOLIO_ITEM','MODEL_PROFILE','CASTING')),
 target_id uuid not null, brand_id uuid, publication_key text, created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(), revoked_at timestamptz
);
create unique index share_links_one_active on private.share_links(target_type,target_id) where revoked_at is null;
create index share_links_active_generation on private.share_links(publication_key)
where target_type='PORTFOLIO_ITEM' and revoked_at is null;
revoke all on private.share_links from public,anon,authenticated,service_role,edge_command;

alter table public.public_brand_projection add column share_path text;
alter table public.public_portfolio_projection add column share_path text;
create or replace view public.v_public_brands with (security_invoker=true) as select * from public.public_brand_projection;
create or replace view public.v_public_portfolio with (security_invoker=true) as select * from public.public_portfolio_projection;

create function private.public_share_path(p_type text,p_id uuid,p_brand uuid,p_key text) returns text
language plpgsql security definer set search_path='' as $$
declare t text;
begin
 -- All source projection changes and explicit rotations use the catalog lock.
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if p_type='PORTFOLIO_ITEM' then
  update private.share_links set revoked_at=now() where target_type=p_type and target_id=p_id and revoked_at is null and publication_key is distinct from p_key;
 end if;
 select token into t from private.share_links where target_type=p_type and target_id=p_id and revoked_at is null;
 if t is null then
  insert into private.share_links(token,target_type,target_id,brand_id,publication_key)
  values (encode(extensions.gen_random_bytes(24),'hex'),p_type,p_id,p_brand,p_key) returning token into t;
 end if;
 return case p_type when 'BRAND' then '/b/' else '/l/' end || t;
end $$;
create function private.set_public_share_path() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='public_brand_projection' then
  new.share_path:=private.public_share_path('BRAND',new.id,new.id,null);
 else
  new.share_path:=private.public_share_path('PORTFOLIO_ITEM',new.id,new.brand_id,new.public_path);
 end if;
 return new;
end $$;
create trigger share_path before insert or update on public.public_brand_projection for each row execute function private.set_public_share_path();
create trigger share_path before insert or update on public.public_portfolio_projection for each row execute function private.set_public_share_path();
create function private.retire_withdrawn_share() returns trigger language plpgsql security definer set search_path='' as $$
begin
 update private.share_links set revoked_at=now() where target_type='PORTFOLIO_ITEM' and publication_key=new.public_path and revoked_at is null;
 return new;
end $$;
create trigger retire_withdrawn_share after insert on private.portfolio_publication_cleanup for each row execute function private.retire_withdrawn_share();
-- Backfill after the triggers exist; no source-table rebuild is required.
update public.public_brand_projection set share_path=null;
update public.public_portfolio_projection set share_path=null;
revoke all on function private.public_share_path(text,uuid,uuid,text), private.set_public_share_path(), private.retire_withdrawn_share() from public,anon,authenticated,service_role,edge_command;

-- Guest context must be transaction-bound just like the authenticated context.
create function command._require_share_principal(p_scope text) returns uuid language plpgsql security definer set search_path='' as $$
declare ctx jsonb; actor uuid;
begin
 ctx:=nullif(current_setting('beauty.command_context',true),'')::jsonb;
 if jsonb_typeof(ctx) is distinct from 'object' or ctx->>'scope' is distinct from p_scope
  or jsonb_typeof(ctx->'transaction_id') is distinct from 'string' or ctx->>'transaction_id' is distinct from pg_current_xact_id_if_assigned()::text then
  perform public.raise_command_error('UNAUTHENTICATED','INVALID_COMMAND_CONTEXT');
 end if;
 if ctx->>'principal_kind'='anonymous' then
  if coalesce(jsonb_typeof(ctx->'actor_id'),'null')<>'null' or coalesce(jsonb_typeof(ctx->'aal'),'null')<>'null' or coalesce(jsonb_typeof(ctx->'verified_mfa_time'),'null')<>'null' then perform public.raise_command_error('UNAUTHENTICATED','INVALID_COMMAND_CONTEXT'); end if;
  return null;
 end if;
 actor:=command._require_authenticated_actor(p_scope);
 perform command._assert_active_actor(actor);
 return actor;
exception when data_exception then perform public.raise_command_error('UNAUTHENTICATED','INVALID_COMMAND_CONTEXT');
end $$;

create function command._share_envelope(req jsonb, scope text) returns void language plpgsql security definer set search_path='' as $$
declare re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 if jsonb_typeof(req) is distinct from 'object' or not(req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
 or req-array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
 or req->>'command' is distinct from scope or coalesce(req->>'request_id','') !~* re or coalesce(req->>'idempotency_key','') !~* re
 or req->'aggregate_id' <> 'null'::jsonb or req->'expected_version' <> 'null'::jsonb or jsonb_typeof(req->'payload') is distinct from 'object' then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
 end if;
end $$;

create function command.share_create_link(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('share.createLink'); p jsonb:=req->'payload'; target uuid; brand uuid; rid uuid; idem uuid; result jsonb; path text; aid uuid; fp text;
 re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 perform command._share_envelope(req,'share.createLink');
 if not(p ?& array['target_type','target_id']) or p-array['target_type','target_id']<>'{}'::jsonb or coalesce(p->>'target_type','') not in ('BRAND','PORTFOLIO_ITEM') or coalesce(p->>'target_id','') !~* re then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SHARE_TARGET'); end if;
 target:=(p->>'target_id')::uuid; rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid;
 fp:=encode(sha256(convert_to(p::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,'share.createLink',idem,fp);
 perform 1 from public.profiles where user_id=actor for no key update;
 perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if p->>'target_type'='BRAND' then select id into brand from public.public_brand_projection where id=target;
 else select brand_id into brand from public.public_portfolio_projection where id=target; end if;
 if brand is null then perform public.raise_command_error('NOT_FOUND','SHARE_TARGET_NOT_FOUND'); end if;
 perform command._lock_media_authorization(actor,'BRAND',brand);
 if not command._media_authorized(actor,'BRAND',brand) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED'); end if;
 if result is not null then return result; end if;
 perform command._rate_limit('share.createLink:'||actor::text,60,60);
 update private.share_links set revoked_at=now() where target_type=p->>'target_type' and target_id=target and revoked_at is null;
 if p->>'target_type'='BRAND' then
  update public.public_brand_projection set share_path=null where id=target returning share_path into path;
 else
  update public.public_portfolio_projection set share_path=null where id=target returning share_path into path;
 end if;
 update private.share_links set created_by=actor where target_type=p->>'target_type' and target_id=target and revoked_at is null;
 aid:=command._audit(rid,actor,'USER','share.createLink','share_target',target,null,null,null,jsonb_build_object('target_type',p->>'target_type','brand_id',brand));
 result:=jsonb_build_object('request_id',rid,'entity_id',target,'state','ACTIVE','version',1,'next_action',path,'audit_event_id',aid);
 perform command._idempotency_end(actor,'share.createLink',idem,result); return result;
end $$;

create function command.share_resolve(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_share_principal('share.resolve'); p jsonb:=req->'payload'; link private.share_links%rowtype; details jsonb;
begin
 perform command._share_envelope(req,'share.resolve');
 if not(p ? 'token') or p-array['token']<>'{}'::jsonb or coalesce(p->>'token','') !~ '^[0-9a-f]{48}$' then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
 select * into link from private.share_links where token=p->>'token' and revoked_at is null;
 if not found then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
 if link.target_type='BRAND' and exists(select 1 from public.public_brand_projection b where b.id=link.target_id and b.share_path='/b/'||link.token) then
  details:=jsonb_build_object('target_type',link.target_type,'brand_id',link.target_id);
 elsif link.target_type='PORTFOLIO_ITEM' and exists(select 1 from public.public_portfolio_projection x join public.public_brand_projection b on b.id=x.brand_id where x.id=link.target_id and x.public_path=link.publication_key and x.share_path='/l/'||link.token) then
  details:=jsonb_build_object('target_type',link.target_type,'brand_id',link.brand_id);
 elsif link.target_type in ('MODEL_PROFILE','CASTING') then
  return jsonb_build_object('request_id',req->>'request_id','entity_id','','state',case when actor is null then 'SIGN_IN_REQUIRED' else 'NOT_ALLOWED' end,'version',1,'next_action',null,'audit_event_id','');
 else perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
 return jsonb_build_object('request_id',req->>'request_id','entity_id',link.target_id,'state','PUBLIC','version',1,'next_action',details::text,'audit_event_id','');
end $$;

create function command.attribution_touch(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_share_principal('attribution.touch'); p jsonb:=req->'payload'; link private.share_links%rowtype; b uuid; ttl numeric; issued timestamptz:=now(); facts jsonb; response jsonb;
 re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 perform command._share_envelope(req,'attribution.touch');
 if p->>'kind'='SHARE_LINK' and p ?& array['kind','token'] and p-array['kind','token','brand_id']='{}'::jsonb and coalesce(p->>'token','') ~ '^[0-9a-f]{48}$' and (not(p ? 'brand_id') or coalesce(p->>'brand_id','') ~* re) then
  select * into link from private.share_links where token=p->>'token' and revoked_at is null and target_type in ('BRAND','PORTFOLIO_ITEM');
  if not found or not exists(select 1 from public.public_brand_projection br where br.id=link.brand_id) or
   (link.target_type='BRAND' and not exists(select 1 from public.public_brand_projection br where br.id=link.target_id and br.share_path='/b/'||link.token)) or
   (link.target_type='PORTFOLIO_ITEM' and not exists(select 1 from public.public_portfolio_projection x where x.id=link.target_id and x.brand_id=link.brand_id and x.public_path=link.publication_key and x.share_path='/l/'||link.token)) then
    perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
  b:=link.brand_id;
  if p ? 'brand_id' and (p->>'brand_id')::uuid is distinct from b then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
 elsif p->>'kind'='DISCOVERY' and p ?& array['kind','brand_id'] and p-array['kind','brand_id']='{}'::jsonb and coalesce(p->>'brand_id','') ~* re then
  b:=(p->>'brand_id')::uuid;
  if not exists(select 1 from public.public_brand_projection where id=b) then perform public.raise_command_error('NOT_FOUND','BRAND_NOT_FOUND'); end if;
 else perform public.raise_command_error('VALIDATION_ERROR','INVALID_ATTRIBUTION'); end if;
 select (value #>> '{}')::numeric into ttl from public.app_config where key='attribution_ttl_days' and value_type='number';
 if ttl is null or ttl<=0 or ttl>365 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_ATTRIBUTION_TTL'); end if;
 facts:=jsonb_strip_nulls(jsonb_build_object('brand_id',b,'kind',p->>'kind','share_link_id',link.id,'issued_at',floor(extract(epoch from issued))::bigint,'expires_at',floor(extract(epoch from issued+ttl*interval '1 day'))::bigint));
 response:=jsonb_build_object('request_id',req->>'request_id','entity_id',b,'state','ISSUED','version',1,'next_action',null,'audit_event_id','');
 return jsonb_build_object('response',response,'attribution',facts);
end $$;
revoke all on function command._require_share_principal(text), command._share_envelope(jsonb,text),command.share_create_link(jsonb),command.share_resolve(jsonb),command.attribution_touch(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.share_create_link(jsonb),command.share_resolve(jsonb),command.attribution_touch(jsonb) to edge_command;
