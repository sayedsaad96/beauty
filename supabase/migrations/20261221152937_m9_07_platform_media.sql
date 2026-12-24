-- Platform editorial media is staged privately.  Only a verified WebP copy
-- whose bytes match its recorded SHA-256 can enter the public platform bucket.
create table private.platform_media_publication_operations (
  id uuid primary key default gen_random_uuid(),
  actor_user_id uuid not null references auth.users(id) on delete cascade,
  idempotency_key uuid not null,
  request_id uuid not null,
  fingerprint text not null check (btrim(fingerprint) <> ''),
  asset_id uuid not null references public.media_assets(id),
  asset_hash text not null check (asset_hash ~ '^[0-9a-f]{64}$'),
  rights_attestation text not null check (char_length(rights_attestation) between 1 and 500),
  state text not null default 'PREPARED' check (state in ('PREPARED','COMMITTED')),
  response jsonb check (response is null or jsonb_typeof(response) = 'object'),
  created_at timestamptz not null default clock_timestamp(),
  unique (actor_user_id, idempotency_key)
);

create table private.platform_media_publications (
  asset_id uuid primary key references public.media_assets(id),
  public_path text not null check (public_path ~ '^cms/[0-9a-f]{64}[.]webp$'),
  rights_attested_by uuid references auth.users(id) on delete set null,
  rights_attestation text not null check (char_length(rights_attestation) between 1 and 500),
  published_at timestamptz not null default clock_timestamp(),
  audit_event_id uuid not null
);
alter table private.platform_media_publication_operations enable row level security;
alter table private.platform_media_publications enable row level security;
revoke all on private.platform_media_publication_operations, private.platform_media_publications
  from public, anon, authenticated, service_role, edge_command;

create function private.cms_verified_platform_path(p_asset uuid) returns text
language sql stable set search_path='' as $$
  select p.public_path from private.platform_media_publications p
  where p.asset_id=p_asset and p.public_path=private.cms_public_media_path(p_asset);
$$;
revoke all on function private.cms_verified_platform_path(uuid) from public,anon,authenticated,service_role,edge_command;

create function command._platform_media_require_asset(p_actor uuid, p_asset uuid, p_lock boolean default false)
returns public.media_assets language plpgsql security definer set search_path = '' as $$
declare asset public.media_assets%rowtype;
begin
  if p_lock then
    select * into asset from public.media_assets
    where id = p_asset and owner_type = 'PLATFORM' and owner_id = p_actor and bucket = 'private-media'
    for update;
  else
    select * into asset from public.media_assets
    where id = p_asset and owner_type = 'PLATFORM' and owner_id = p_actor and bucket = 'private-media';
  end if;
  if not found then perform public.raise_command_error('NOT_FOUND','PLATFORM_MEDIA_NOT_FOUND'); end if;
  return asset;
end;
$$;

create function command.platform_media_request_upload(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.platformMedia.requestUpload';
  actor uuid := command._require_admin(scope,'CMS_PUBLISH',true);
  p jsonb := req->'payload';
  asset_id uuid;
  request_id uuid;
  idem uuid;
  bytes_count bigint;
  max_bytes bigint;
  existing jsonb;
  audit_id uuid;
  result jsonb;
begin
  if jsonb_typeof(req) is distinct from 'object'
    or req - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
    or req->>'command' <> scope or req->'aggregate_id' <> 'null'::jsonb or req->'expected_version' <> 'null'::jsonb
    or jsonb_typeof(p) is distinct from 'object' or p - array['mime','bytes'] <> '{}'::jsonb
    or p->>'mime' <> 'image/webp' or jsonb_typeof(p->'bytes') <> 'number'
  then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA'); end if;
  begin request_id := (req->>'request_id')::uuid; idem := (req->>'idempotency_key')::uuid; bytes_count := (p->>'bytes')::bigint;
  exception when data_exception then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA'); end;
  select file_size_limit into max_bytes from storage.buckets where id = 'private-media';
  if bytes_count < 1 or max_bytes is null or bytes_count > max_bytes then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA');
  end if;
  existing := command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(p::text,'UTF8')),'hex'));
  if existing is not null then return existing; end if;
  perform command._rate_limit(scope||':'||actor::text,3600,20);
  asset_id := gen_random_uuid();
  insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,uploaded_by)
  values(asset_id,'PLATFORM',actor,'private-media','PLATFORM/'||actor::text||'/'||asset_id::text||'/full',
    'PLATFORM/'||actor::text||'/'||asset_id::text||'/thumb','image/webp',bytes_count,actor);
  insert into private.media_upload_cleanup(asset_id,remove_after)
  values(asset_id,clock_timestamp()+interval '2 hours 15 minutes');
  audit_id := command._audit(request_id,actor,'ADMIN',scope,'media_asset',asset_id,null,null,null,
    jsonb_build_object('state','UPLOADING','owner_type','PLATFORM'));
  result := jsonb_build_object('request_id',request_id,'entity_id',asset_id,'state','UPLOADING','version',1,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
end;
$$;

create function command.platform_media_asset_context(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope text := req->>'command';
  actor uuid;
  asset public.media_assets%rowtype;
  asset_id uuid;
begin
  if scope not in ('admin.platformMedia.requestUpload','admin.platformMedia.finalize','admin.platformMedia.publish') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','PLATFORM_MEDIA_ACCESS_DENIED');
  end if;
  actor := command._require_admin(scope,'CMS_PUBLISH',true);
  begin asset_id := (req->>'aggregate_id')::uuid; exception when data_exception then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA'); end;
  if scope='admin.platformMedia.requestUpload' then perform pg_advisory_xact_lock(73024002); end if;
  asset := command._platform_media_require_asset(actor,asset_id,scope='admin.platformMedia.requestUpload');
  if scope='admin.platformMedia.requestUpload' and asset.status='UPLOADING' then
    insert into private.media_upload_cleanup(asset_id,remove_after)
    values(asset.id,clock_timestamp()+interval '2 hours 15 minutes')
    on conflict on constraint media_upload_cleanup_pkey do update set remove_after=greatest(
      private.media_upload_cleanup.remove_after,excluded.remove_after),completed_at=null;
  end if;
  return jsonb_build_object('id',asset.id,'bucket',asset.bucket,'path_full',asset.path_full,'path_thumb',asset.path_thumb,
    'mime',asset.mime,'bytes',asset.bytes,'max_bytes',(select file_size_limit from storage.buckets where id=asset.bucket),
    'status',asset.status,'content_hash',asset.content_hash);
end;
$$;

create function command.platform_media_finalize(req jsonb, verified jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.platformMedia.finalize';
  actor uuid := command._require_admin(scope,'CMS_PUBLISH',true);
  request_id uuid; idem uuid; asset_id uuid; asset public.media_assets%rowtype;
  prior jsonb; result jsonb; audit_id uuid;
begin
  if jsonb_typeof(req) is distinct from 'object'
    or req - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
    or req->>'command' <> scope or req->'expected_version' <> 'null'::jsonb or req->'payload' <> '{}'::jsonb
    or jsonb_typeof(verified) is distinct from 'object'
  then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA'); end if;
  begin request_id := (req->>'request_id')::uuid; idem := (req->>'idempotency_key')::uuid; asset_id := (req->>'aggregate_id')::uuid;
  exception when data_exception then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA'); end;
  perform pg_advisory_xact_lock(73024002);
  asset := command._platform_media_require_asset(actor,asset_id,true);
  prior := command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(asset_id::text,'UTF8')),'hex'));
  if prior is not null then return prior; end if;
  if asset.status <> 'UPLOADING' then perform public.raise_command_error('ILLEGAL_TRANSITION','PLATFORM_MEDIA_ALREADY_FINALIZED'); end if;
  if verified->'valid' = 'true'::jsonb
    and coalesce(verified->>'hash','') ~ '^[0-9a-f]{64}$'
    and coalesce(verified->>'width','') ~ '^[0-9]{1,4}$' and coalesce(verified->>'height','') ~ '^[0-9]{1,4}$'
    and (verified->>'width')::integer between 1 and 2048 and (verified->>'height')::integer between 1 and 2048
  then
    update public.media_assets set status='READY',width=(verified->>'width')::integer,height=(verified->>'height')::integer,
      content_hash=verified->>'hash' where id=asset.id returning * into asset;
    delete from private.media_upload_cleanup c where c.asset_id=asset.id;
  else
    update public.media_assets set status='REJECTED' where id=asset.id returning * into asset;
    insert into private.media_upload_cleanup(asset_id,remove_after) values(asset.id,clock_timestamp())
    on conflict on constraint media_upload_cleanup_pkey do update set remove_after=excluded.remove_after;
  end if;
  audit_id := command._audit(request_id,actor,'ADMIN',scope,'media_asset',asset.id,null,null,
    jsonb_build_object('state','UPLOADING'),jsonb_build_object('state',asset.status));
  result := jsonb_build_object('request_id',request_id,'entity_id',asset.id,'state',asset.status,'version',1,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result); return result;
end;
$$;

create function command.platform_media_publish_prepare(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.platformMedia.publish';
  actor uuid := command._require_admin(scope,'CMS_PUBLISH',true);
  p jsonb := req->'payload'; request_id uuid; idem uuid; asset_id uuid; asset public.media_assets%rowtype;
  attestation text; fingerprint text; op private.platform_media_publication_operations%rowtype;
begin
  if jsonb_typeof(req) is distinct from 'object'
    or req - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
    or req->>'command' <> scope or req->'expected_version' <> 'null'::jsonb
    or jsonb_typeof(p) is distinct from 'object' or p - array['rights_attested','rights_attestation'] <> '{}'::jsonb
    or p->'rights_attested' is distinct from 'true'::jsonb or jsonb_typeof(p->'rights_attestation') <> 'string'
    or char_length(btrim(p->>'rights_attestation')) not between 1 and 500
  then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA_PUBLICATION'); end if;
  begin request_id := (req->>'request_id')::uuid; idem := (req->>'idempotency_key')::uuid; asset_id := (req->>'aggregate_id')::uuid;
  exception when data_exception then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PLATFORM_MEDIA_PUBLICATION'); end;
  asset := command._platform_media_require_asset(actor,asset_id,true);
  if asset.status <> 'READY' or asset.mime <> 'image/webp' or coalesce(asset.content_hash,'') !~ '^[0-9a-f]{64}$' then
    perform public.raise_command_error('ILLEGAL_TRANSITION','PLATFORM_MEDIA_NOT_READY');
  end if;
  attestation := btrim(p->>'rights_attestation');
  fingerprint := encode(sha256(convert_to(jsonb_build_object('asset_id',asset_id,'payload',p)::text,'UTF8')),'hex');
  select * into op from private.platform_media_publication_operations where actor_user_id=actor and idempotency_key=idem for update;
  if found then
    if op.fingerprint <> fingerprint then perform public.raise_command_error('VALIDATION_ERROR','IDEMPOTENCY_KEY_REUSED'); end if;
    if op.asset_hash is distinct from asset.content_hash then
      perform public.raise_command_error('CONFLICT_RETRY','PLATFORM_MEDIA_CHANGED');
    end if;
    if op.state='COMMITTED' then return jsonb_build_object('result',op.response); end if;
  else
    insert into private.platform_media_publication_operations(actor_user_id,idempotency_key,request_id,fingerprint,asset_id,asset_hash,rights_attestation)
    values(actor,idem,request_id,fingerprint,asset.id,asset.content_hash,attestation) returning * into op;
  end if;
  return jsonb_build_object('operation_id',op.id,'bucket',asset.bucket,'path_full',asset.path_full,'mime',asset.mime,
    'bytes',asset.bytes,'max_bytes',(select file_size_limit from storage.buckets where id=asset.bucket),'content_hash',asset.content_hash,
    'public_path','cms/'||asset.content_hash||'.webp');
end;
$$;

create function command.platform_media_publish_commit(p_operation uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.platformMedia.publish'; actor uuid := command._require_admin(scope,'CMS_PUBLISH',true);
  op private.platform_media_publication_operations%rowtype; asset public.media_assets%rowtype; audit_id uuid; result jsonb;
begin
  select * into op from private.platform_media_publication_operations where id=p_operation and actor_user_id=actor;
  if not found then perform public.raise_command_error('NOT_FOUND','PLATFORM_MEDIA_PUBLICATION_NOT_FOUND'); end if;
  asset := command._platform_media_require_asset(actor,op.asset_id,true);
  select * into strict op from private.platform_media_publication_operations where id=p_operation for update;
  if op.state='COMMITTED' then return op.response; end if;
  if asset.status <> 'READY' or asset.mime <> 'image/webp' or asset.content_hash is distinct from op.asset_hash then
    perform public.raise_command_error('CONFLICT_RETRY','PLATFORM_MEDIA_CHANGED');
  end if;
  if private.cms_public_media_path(asset.id) is distinct from ('cms/'||op.asset_hash||'.webp') then
    perform public.raise_command_error('CONFLICT_RETRY','PLATFORM_MEDIA_PUBLIC_COPY_REQUIRED');
  end if;
  audit_id := command._audit(op.request_id,actor,'ADMIN',scope,'media_asset',asset.id,null,op.rights_attestation,
    null,jsonb_build_object('public_path','cms/'||op.asset_hash||'.webp','rights_attested',true));
  insert into private.platform_media_publications(asset_id,public_path,rights_attested_by,rights_attestation,audit_event_id)
  values(asset.id,'cms/'||op.asset_hash||'.webp',actor,op.rights_attestation,audit_id)
  on conflict on constraint platform_media_publications_pkey do nothing;
  result := jsonb_build_object('request_id',op.request_id,'entity_id',asset.id,'state','PUBLISHED','version',1,
    'next_action',null,'audit_event_id',audit_id);
  update private.platform_media_publication_operations set state='COMMITTED',response=result where id=op.id;
  return result;
end;
$$;

revoke all on function command._platform_media_require_asset(uuid,uuid,boolean), command.platform_media_request_upload(jsonb),
  command.platform_media_asset_context(jsonb), command.platform_media_finalize(jsonb,jsonb),
  command.platform_media_publish_prepare(jsonb), command.platform_media_publish_commit(uuid)
  from public, anon, authenticated, service_role, edge_command;
grant execute on function command.platform_media_request_upload(jsonb), command.platform_media_asset_context(jsonb),
  command.platform_media_finalize(jsonb,jsonb), command.platform_media_publish_prepare(jsonb), command.platform_media_publish_commit(uuid)
  to edge_command;
