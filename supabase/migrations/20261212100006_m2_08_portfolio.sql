create function command._portfolio_rights_accepted(p_actor uuid, p_document uuid) returns boolean language sql stable security definer set search_path='' as $$
 select coalesce((select granted and revoked_at is null from public.user_consents where user_id=p_actor and consent_type='RIGHTS_DECLARATION' and legal_document_id=p_document order by created_at desc,id desc limit 1),false)
$$;
revoke all on function command._portfolio_rights_accepted(uuid,uuid) from public,anon,authenticated,service_role,edge_command;
-- Portfolio editing is intentionally separate from publication. Publication requires
-- a durable two-phase lease and is not enabled by this migration.
create function command._portfolio_edit(req jsonb, scope text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 actor uuid := command._require_authenticated_actor(scope);
 p jsonb := req->'payload'; item public.portfolio_items%rowtype;
 brand uuid; rid uuid; idem uuid; target uuid; aid uuid; result jsonb; link text; old_path text;
 re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 perform 1 from public.profiles where user_id=actor for no key update;
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if jsonb_typeof(req) is distinct from 'object' or not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
  or req - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
  or req->>'command' is distinct from scope or coalesce(req->>'request_id','') !~* re
  or coalesce(req->>'idempotency_key','') !~* re or jsonb_typeof(p) is distinct from 'object' then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 if scope='portfolio.upsertItem' then
  if not (p ?& array['brand_id','media_asset_id','title','caption','category_id','sort']) or p - array['brand_id','media_asset_id','title','caption','category_id','sort'] <> '{}'::jsonb
   or coalesce(p->>'brand_id','') !~* re or coalesce(p->>'media_asset_id','') !~* re
   or coalesce(jsonb_typeof(p->'title'),'') not in ('string','null') or coalesce(jsonb_typeof(p->'caption'),'') not in ('string','null')
   or (jsonb_typeof(p->'category_id') <> 'null' and coalesce(p->>'category_id','') !~* re)
   or jsonb_typeof(p->'sort') <> 'number' or (p->>'sort') !~ '^-?[0-9]{1,8}$' then
   perform public.raise_command_error('VALIDATION_ERROR','INVALID_PORTFOLIO_ITEM'); end if;
  brand:=(p->>'brand_id')::uuid;
 elsif scope in ('portfolio.setServiceLinks','portfolio.hide') then
  if coalesce(req->>'aggregate_id','') !~* re or (scope='portfolio.hide' and p <> '{}'::jsonb)
   or (scope='portfolio.setServiceLinks' and (not (p ? 'branch_service_ids') or p - array['branch_service_ids'] <> '{}'::jsonb or jsonb_typeof(p->'branch_service_ids') is distinct from 'array')) then
   perform public.raise_command_error('VALIDATION_ERROR','INVALID_PORTFOLIO_ITEM'); end if;
  select * into item from public.portfolio_items where id=(req->>'aggregate_id')::uuid;
  if not found then perform public.raise_command_error('NOT_FOUND','PORTFOLIO_NOT_FOUND'); end if;
  brand:=item.brand_id;
 else perform public.raise_command_error('FORBIDDEN_SCOPE','PORTFOLIO_COMMAND_NOT_ALLOWED'); end if;
 if coalesce(jsonb_typeof(req->'aggregate_id'),'') not in ('null','string') or (jsonb_typeof(req->'aggregate_id')='string' and req->>'aggregate_id' !~* re)
  or coalesce(jsonb_typeof(req->'expected_version'),'') not in ('number','null')
  or (jsonb_typeof(req->'expected_version')='number' and (req->>'expected_version') !~ '^[1-9][0-9]{0,8}$') then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid;
 result:=command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(jsonb_build_object('aggregate_id',req->'aggregate_id','expected_version',req->'expected_version','payload',p)::text,'UTF8')),'hex'));
 perform command._assert_active_actor(actor);
 if not command._media_authorized(actor,'BRAND',brand) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED'); end if;
 if result is not null then return result; end if;
 perform command._rate_limit(scope||':'||actor::text,60,60);
 if scope='portfolio.upsertItem' and jsonb_typeof(req->'aggregate_id')='null' then
  if jsonb_typeof(req->'expected_version') <> 'null' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_VERSION'); end if;
  target:=gen_random_uuid();
  perform 1 from public.media_assets where id=(p->>'media_asset_id')::uuid and owner_type='BRAND' and owner_id=brand and bucket='private-media' and status='READY' for share;
  if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_ASSET'); end if;
  insert into public.portfolio_items(id,brand_id,media_asset_id,title,caption,category_id,sort)
  values(target,brand,(p->>'media_asset_id')::uuid,p->>'title',p->>'caption',(p->>'category_id')::uuid,(p->>'sort')::integer) returning * into item;
 else
  if jsonb_typeof(req->'aggregate_id')<>'string' or jsonb_typeof(req->'expected_version')<>'number' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_VERSION'); end if;
  select * into item from public.portfolio_items where id=(req->>'aggregate_id')::uuid and brand_id=brand for update;
  if not found then perform public.raise_command_error('NOT_FOUND','PORTFOLIO_NOT_FOUND'); end if;
  if item.version<>(req->>'expected_version')::integer then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if scope='portfolio.upsertItem' then
   if item.publish_status not in ('DRAFT','HIDDEN') then perform public.raise_command_error('ILLEGAL_TRANSITION','PORTFOLIO_NOT_DRAFT'); end if;
   perform 1 from public.media_assets where id=(p->>'media_asset_id')::uuid and owner_type='BRAND' and owner_id=brand and bucket='private-media' and status='READY' for share;
   if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_ASSET'); end if;
   update public.portfolio_items set rights_evidence_id=case when media_asset_id is distinct from (p->>'media_asset_id')::uuid then null else rights_evidence_id end,media_asset_id=(p->>'media_asset_id')::uuid,title=p->>'title',caption=p->>'caption',category_id=(p->>'category_id')::uuid,sort=(p->>'sort')::integer,version=version+1 where id=item.id returning * into item;
  elsif scope='portfolio.setServiceLinks' then
   if exists(select 1 from jsonb_array_elements(p->'branch_service_ids') x where jsonb_typeof(x)<>'string' or x#>>'{}' !~* re)
    or (select count(*)<>count(distinct x) from jsonb_array_elements_text(p->'branch_service_ids') x) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_LINKS'); end if;
   if exists(select 1 from jsonb_array_elements_text(p->'branch_service_ids') x where not exists(select 1 from public.branch_services bs where bs.id=x::uuid and bs.brand_id=brand)) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_LINKS'); end if;
   delete from public.portfolio_service_links where portfolio_item_id=item.id;
   for link in select jsonb_array_elements_text(p->'branch_service_ids') loop insert into public.portfolio_service_links values(item.id,link::uuid); end loop;
   update public.portfolio_items set version=version+1 where id=item.id returning * into item;
  else
   if item.publish_status <> 'PUBLISHED' then perform public.raise_command_error('ILLEGAL_TRANSITION','PORTFOLIO_NOT_PUBLISHED'); end if;
   old_path:=item.public_path;
   update public.portfolio_items set publish_status='HIDDEN',version=version+1 where id=item.id returning * into item;
  end if;
 end if;
 aid:=command._audit(rid,actor,'USER',scope,'portfolio_item',item.id,null,null,null,jsonb_build_object('brand_id',brand,'state',item.publish_status,'version',item.version));
 result:=jsonb_build_object('request_id',rid,'entity_id',item.id,'state',item.publish_status,'version',item.version,'next_action',null,'audit_event_id',aid);
 if scope='portfolio.hide' then result:=result||jsonb_build_object('cleanup_generation',old_path); end if;
 perform command._idempotency_end(actor,scope,idem,result); return result;
end $$;
create function command.portfolio_upsert_item(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._portfolio_edit($1,'portfolio.upsertItem') $$;
create function command.portfolio_set_service_links(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._portfolio_edit($1,'portfolio.setServiceLinks') $$;
create function command.portfolio_hide(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._portfolio_edit($1,'portfolio.hide') $$;
revoke all on function command._portfolio_edit(jsonb,text),command.portfolio_upsert_item(jsonb),command.portfolio_set_service_links(jsonb),command.portfolio_hide(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.portfolio_upsert_item(jsonb),command.portfolio_set_service_links(jsonb),command.portfolio_hide(jsonb) to edge_command;

create function command._require_portfolio_cleanup_job() returns void language plpgsql set search_path='' as $$
declare ctx jsonb;
begin
 ctx:=nullif(current_setting('beauty.command_context',true),'')::jsonb;
 if jsonb_typeof(ctx) is distinct from 'object' or ctx->>'principal_kind' is distinct from 'system_job'
  or ctx->>'job' is distinct from 'portfolio.cleanup' or ctx->>'scope' is distinct from 'portfolio.cleanup'
  or jsonb_typeof(ctx->'transaction_id') is distinct from 'string'
  or ctx->>'transaction_id' is distinct from pg_current_xact_id_if_assigned()::text then
  perform public.raise_command_error('FORBIDDEN_SCOPE','PORTFOLIO_CLEANUP_JOB_REQUIRED');
 end if;
end $$;
create function command.portfolio_cleanup_pending(p_limit integer) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 perform command._require_portfolio_cleanup_job();
 if p_limit is null or p_limit<1 or p_limit>100 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CLEANUP_LIMIT'); end if;
 with abandoned as (update private.portfolio_publish_operations set state='ABANDONED' where state='COPYING' and expires_at < now() returning generation) insert into private.portfolio_publication_cleanup(public_path) select generation::text from abandoned on conflict do nothing;
 select coalesce(jsonb_agg(public_path order by enqueued_at,public_path),'[]'::jsonb) into result from (
  select public_path,enqueued_at from private.portfolio_publication_cleanup where completed_at is null order by enqueued_at,public_path limit p_limit
 ) q;
 return result;
end $$;
create function command.portfolio_cleanup_complete(p_key uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 perform command._require_portfolio_cleanup_job();
 update private.portfolio_publication_cleanup set completed_at=coalesce(completed_at,now()) where public_path=p_key::text;
 if not found then perform public.raise_command_error('NOT_FOUND','CLEANUP_GENERATION_NOT_FOUND'); end if;
end $$;
revoke all on function command._require_portfolio_cleanup_job(),command.portfolio_cleanup_pending(integer),command.portfolio_cleanup_complete(uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.portfolio_cleanup_pending(integer),command.portfolio_cleanup_complete(uuid) to edge_command;


create table private.portfolio_publish_operations (
 id uuid primary key default gen_random_uuid(), actor_id uuid not null, idempotency_key uuid not null,
 fingerprint text not null, request_id uuid not null, item_id uuid not null references public.portfolio_items(id), expected_version integer not null, asset_id uuid not null, asset_hash text, asset_full text not null, asset_thumb text not null, asset_mime text not null,
 evidence_id uuid not null references public.rights_evidence(id), legal_id uuid not null references public.legal_documents(id),
 generation uuid not null unique default gen_random_uuid(), state text not null default 'COPYING' check(state in ('COPYING','COMMITTED','ABANDONED')),
 expires_at timestamptz not null default (now()+interval '10 minutes'), response jsonb
);
create unique index portfolio_publish_active_idempotency on private.portfolio_publish_operations(actor_id,idempotency_key) where state <> 'ABANDONED';
revoke all on private.portfolio_publish_operations from public,anon,authenticated,service_role,edge_command;
create function command.portfolio_publish_prepare(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('portfolio.publish'); p jsonb:=req->'payload'; item public.portfolio_items%rowtype; asset public.media_assets%rowtype; op private.portfolio_publish_operations%rowtype; doc public.legal_documents%rowtype; evidence uuid; idem uuid; fp text; max_bytes bigint;
re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 perform 1 from public.profiles where user_id=actor for no key update;
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if jsonb_typeof(req) is distinct from 'object' or not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']) or req-array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']<>'{}'::jsonb or req->>'command' is distinct from 'portfolio.publish' or coalesce(req->>'request_id','') !~* re or coalesce(req->>'idempotency_key','') !~* re or coalesce(req->>'aggregate_id','') !~* re or jsonb_typeof(req->'expected_version') is distinct from 'number' or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,8}$' or jsonb_typeof(p) is distinct from 'object' or not (p ?& array['legal_document_id','all_subjects_consented','photographer_rights_declared']) or p-array['legal_document_id','all_subjects_consented','photographer_rights_declared']<>'{}'::jsonb or coalesce(p->>'legal_document_id','') !~* re or p->'all_subjects_consented' is distinct from 'true'::jsonb or p->'photographer_rights_declared' is distinct from 'true'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PUBLICATION'); end if;
 perform command._assert_active_actor(actor); idem:=(req->>'idempotency_key')::uuid;
 fp:=encode(sha256(convert_to(jsonb_build_object('aggregate_id',req->'aggregate_id','expected_version',req->'expected_version','payload',p)::text,'UTF8')),'hex');
 perform pg_advisory_xact_lock(hashtextextended(actor::text||idem::text,0));
 if exists(select 1 from private.portfolio_publish_operations where actor_id=actor and idempotency_key=idem and fingerprint<>fp) then perform public.raise_command_error('VALIDATION_ERROR','IDEMPOTENCY_KEY_REUSED'); end if;
 select * into op from private.portfolio_publish_operations where actor_id=actor and idempotency_key=idem and state<>'ABANDONED' for update;
 if found then
  if op.fingerprint<>fp then perform public.raise_command_error('VALIDATION_ERROR','IDEMPOTENCY_KEY_REUSED'); end if;
  select * into item from public.portfolio_items where id=op.item_id;
  if not command._media_authorized(actor,'BRAND',item.brand_id) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED'); end if;
  if op.state='COMMITTED' then return jsonb_build_object('result',op.response); end if;
  perform public.raise_command_error('CONFLICT_RETRY','PUBLICATION_IN_PROGRESS');
 end if;
 select * into item from public.portfolio_items where id=(req->>'aggregate_id')::uuid for update;
 if not found then perform public.raise_command_error('NOT_FOUND','PORTFOLIO_NOT_FOUND'); end if;
 if not command._media_authorized(actor,'BRAND',item.brand_id) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED'); end if;
 if item.version<>(req->>'expected_version')::integer then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
 if item.publish_status not in ('DRAFT','HIDDEN') or item.source<>'SELF_OWNED' then perform public.raise_command_error('ILLEGAL_TRANSITION','PORTFOLIO_NOT_PUBLISHABLE'); end if;
 select * into asset from public.media_assets where id=item.media_asset_id and owner_type='BRAND' and owner_id=item.brand_id and status='READY' and bucket='private-media' for share;
 if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_ASSET'); end if;
 select * into doc from public.legal_documents where id=(p->>'legal_document_id')::uuid and doc_type='RIGHTS_DECLARATION' and status='PUBLISHED' for share;
 if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_DECLARATION'); end if;
 if exists(select 1 from public.legal_documents newer where newer.doc_type=doc.doc_type and newer.locale=doc.locale and newer.status='PUBLISHED' and newer.version>doc.version) then perform public.raise_command_error('VALIDATION_ERROR','LEGAL_DOCUMENT_VERSION_OUTDATED'); end if;
 if not command._portfolio_rights_accepted(actor,doc.id) then perform public.raise_command_error('VALIDATION_ERROR','RIGHTS_CONSENT_REQUIRED'); end if;
 perform 1 from public.brands where id=item.brand_id for update;
 perform command._check_quota(item.brand_id,'portfolio_published_max',(select count(*) from public.portfolio_items where brand_id=item.brand_id and publish_status='PUBLISHED'));
 insert into public.rights_evidence(portfolio_item_id,kind,declaration_doc_version,all_subjects_consented,photographer_rights_declared,created_by) values(item.id,'SELF_DECLARATION',doc.version::text,true,true,actor) returning id into evidence;
 insert into private.portfolio_publish_operations(actor_id,idempotency_key,fingerprint,request_id,item_id,expected_version,asset_id,asset_hash,asset_full,asset_thumb,asset_mime,evidence_id,legal_id) values(actor,idem,fp,(req->>'request_id')::uuid,item.id,item.version,asset.id,asset.content_hash,asset.path_full,asset.path_thumb,asset.mime,evidence,doc.id) returning * into op;
 select min(file_size_limit) into max_bytes from storage.buckets where id in ('private-media','public-portfolio');
 if max_bytes is null or max_bytes<1 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_LIMIT'); end if;
 return jsonb_build_object('operationId',op.id,'publicationKey',op.generation,'bucket',asset.bucket,'fullPath',asset.path_full,'thumbPath',asset.path_thumb,'mime',asset.mime,'maxBytes',max_bytes,'contentHash',asset.content_hash);
end $$;
create function command.portfolio_publish_commit(p_id uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('portfolio.publish'); op private.portfolio_publish_operations%rowtype; item public.portfolio_items%rowtype; evidence public.rights_evidence%rowtype; aid uuid; result jsonb;
begin
 perform 1 from public.profiles where user_id=actor for no key update;
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 perform command._assert_active_actor(actor);
 select * into op from private.portfolio_publish_operations where id=p_id and actor_id=actor for update;
 if not found then perform public.raise_command_error('NOT_FOUND','PUBLICATION_NOT_FOUND'); end if;
 select * into item from public.portfolio_items where id=op.item_id for update;
 if not command._media_authorized(actor,'BRAND',item.brand_id) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED'); end if;
 if op.state='COMMITTED' then return op.response; end if;
 if op.state<>'COPYING' or op.expires_at<=now() then perform public.raise_command_error('CONFLICT_RETRY','PUBLICATION_EXPIRED'); end if;
 if item.version<>op.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
 if item.publish_status not in ('DRAFT','HIDDEN') or item.source<>'SELF_OWNED' then perform public.raise_command_error('ILLEGAL_TRANSITION','PORTFOLIO_NOT_PUBLISHABLE'); end if;
 select * into evidence from public.rights_evidence where id=op.evidence_id and portfolio_item_id=item.id for share;
 if not found or evidence.kind<>'SELF_DECLARATION' or not evidence.all_subjects_consented or not evidence.photographer_rights_declared then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_DECLARATION'); end if;
 perform 1 from public.legal_documents where id=op.legal_id and doc_type='RIGHTS_DECLARATION' and status='PUBLISHED' and version::text=evidence.declaration_doc_version for share;
 if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_DECLARATION'); end if;
 perform 1 from public.media_assets where id=item.media_asset_id and id=op.asset_id and content_hash is not distinct from op.asset_hash and path_full=op.asset_full and path_thumb=op.asset_thumb and mime=op.asset_mime and owner_type='BRAND' and owner_id=item.brand_id and bucket='private-media' and status='READY' for share;
 if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_ASSET'); end if;
 if exists(select 1 from public.legal_documents current_doc join public.legal_documents newer on newer.doc_type=current_doc.doc_type and newer.locale=current_doc.locale and newer.status='PUBLISHED' and newer.version>current_doc.version where current_doc.id=op.legal_id) then perform public.raise_command_error('VALIDATION_ERROR','LEGAL_DOCUMENT_VERSION_OUTDATED'); end if;
 if not command._portfolio_rights_accepted(actor,op.legal_id) then perform public.raise_command_error('VALIDATION_ERROR','RIGHTS_CONSENT_REQUIRED'); end if;
 perform 1 from public.brands where id=item.brand_id for update;
 perform command._check_quota(item.brand_id,'portfolio_published_max',(select count(*) from public.portfolio_items where brand_id=item.brand_id and publish_status='PUBLISHED'));
 update public.portfolio_items set rights_evidence_id=op.evidence_id,public_path=op.generation::text,publish_status='PUBLISHED',published_at=now(),version=version+1 where id=item.id returning * into item;
 aid:=command._audit(op.request_id,actor,'USER','portfolio.publish','portfolio_item',item.id,null,null,null,jsonb_build_object('brand_id',item.brand_id,'state',item.publish_status,'version',item.version));
 result:=jsonb_build_object('request_id',op.request_id,'entity_id',item.id,'state',item.publish_status,'version',item.version,'next_action',null,'audit_event_id',aid);
 update private.portfolio_publish_operations set state='COMMITTED',response=result where id=op.id; return result;
end $$;
create function command.portfolio_publish_reconcile(p_id uuid) returns void language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('portfolio.publish'); op private.portfolio_publish_operations%rowtype;
begin
 select * into op from private.portfolio_publish_operations where id=p_id and actor_id=actor for update;
 if not found then perform public.raise_command_error('NOT_FOUND','PUBLICATION_NOT_FOUND'); end if;
 if op.state='COPYING' then
  insert into private.portfolio_publication_cleanup(public_path) values(op.generation::text) on conflict do nothing;
  update private.portfolio_publish_operations set state='ABANDONED' where id=op.id;
 end if;
end $$;
revoke all on function command.portfolio_publish_prepare(jsonb),command.portfolio_publish_commit(uuid),command.portfolio_publish_reconcile(uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.portfolio_publish_prepare(jsonb),command.portfolio_publish_commit(uuid),command.portfolio_publish_reconcile(uuid) to edge_command;








