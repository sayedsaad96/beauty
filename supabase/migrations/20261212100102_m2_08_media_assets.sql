create table private.media_upload_cleanup (
  asset_id uuid primary key references public.media_assets(id) on delete cascade,
  remove_after timestamptz not null,
  completed_at timestamptz
);
create index media_upload_cleanup_due on private.media_upload_cleanup(remove_after)
where completed_at is null;
revoke all on private.media_upload_cleanup from public, anon, authenticated, service_role, edge_command;

create function command._media_authorized(actor uuid, owner_kind text, owner uuid) returns boolean language sql stable security definer set search_path='' as $$
 select case when owner_kind='USER' then actor=owner when owner_kind='BRAND' then exists (
  select 1 from public.brand_memberships m where m.brand_id=owner and m.user_id=actor and m.status='ACTIVE' and
   (m.member_role='OWNER' or exists(select 1 from public.branch_permissions bp left join public.branches b on b.id=bp.branch_id and b.brand_id=owner and b.status='ACTIVE' where bp.membership_id=m.id and bp.permission::text='MEDIA_MANAGE' and (bp.branch_id is null or b.id is not null)))
 ) else false end
$$;
create function command._lock_media_authorization(actor uuid, owner_kind text, owner uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 if owner_kind='BRAND' then
  perform 1 from public.brand_memberships m where m.brand_id=owner and m.user_id=actor for share;
  perform 1 from public.branch_permissions bp join public.brand_memberships m on m.id=bp.membership_id where m.brand_id=owner and m.user_id=actor for share of bp;
  perform 1 from public.branches b join public.branch_permissions bp on bp.branch_id=b.id join public.brand_memberships m on m.id=bp.membership_id where m.brand_id=owner and m.user_id=actor for share of b;
 end if;
end $$;
create function command.media_request_upload(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('media.requestUpload'); p jsonb:=req->'payload'; owner uuid; kind text; size bigint; mime text; id uuid; rid uuid; idem uuid; fp text; result jsonb; audit uuid; max_size bigint;
begin
 perform command._assert_active_actor(actor);
 if jsonb_typeof(req) <> 'object' or req->>'command'<>'media.requestUpload' or req->'aggregate_id'<>'null'::jsonb or req->'expected_version'<>'null'::jsonb or jsonb_typeof(p)<>'object' or not (p ?& array['owner_type','owner_id','mime','bytes']) or p-array['owner_type','owner_id','mime','bytes']<>'{}'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end if;
 begin owner:=(p->>'owner_id')::uuid; rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; size:=(p->>'bytes')::bigint; exception when others then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end;
 kind:=p->>'owner_type'; mime:=p->>'mime';
 select sb.file_size_limit into max_size from storage.buckets sb where sb.id='private-media';
 if owner is null or rid is null or idem is null or kind not in ('USER','BRAND') or mime not in ('image/jpeg','image/webp') or size is null or size<1 or max_size is null or size>max_size then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end if;
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 perform command._lock_media_authorization(actor,kind,owner);
 if not command._media_authorized(actor,kind,owner) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_ACCESS_DENIED'); end if;
 fp:=encode(sha256(convert_to(p::text,'UTF8')),'hex'); result:=command._idempotency_begin(actor,'media.requestUpload',idem,fp);
 if result is not null then return result; end if;
 perform command._rate_limit('media.requestUpload:'||actor::text,3600,30);
 id:=gen_random_uuid();
 insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,uploaded_by) values(id,kind,owner,'private-media',kind||'/'||owner::text||'/'||id::text||'/full',kind||'/'||owner::text||'/'||id::text||'/thumb',mime,size,actor);
 audit:=command._audit(rid,actor,'USER','media.requestUpload','media_asset',id,null,null,null,jsonb_build_object('status','UPLOADING'));
 result:=jsonb_build_object('request_id',rid,'entity_id',id,'state','UPLOADING','version',1,'next_action',null,'audit_event_id',audit);
 perform command._idempotency_end(actor,'media.requestUpload',idem,result); return result;
end $$;
create function command.media_asset_context(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare scope text:=req->>'command'; actor uuid; a public.media_assets%rowtype; id uuid;
begin
 if scope not in ('media.requestUpload','media.finalize','media.signedRead') then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_ACCESS_DENIED'); end if;
 actor:=command._require_authenticated_actor(scope); perform command._assert_active_actor(actor);
 begin id:=(req->>'aggregate_id')::uuid; exception when others then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end;
 if scope='media.requestUpload' then perform pg_catalog.pg_advisory_xact_lock(73024002); end if;
 select m.* into a from public.media_assets m where m.id = (req->>'aggregate_id')::uuid;
 if not found or not command._media_authorized(actor,a.owner_type,a.owner_id) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_ACCESS_DENIED'); end if;
 if scope='media.signedRead' and a.status<>'READY' then perform public.raise_command_error('ILLEGAL_TRANSITION','MEDIA_NOT_READY'); end if;
 if scope='media.requestUpload' and a.status='UPLOADING' then
  -- Storage may accept unused signed upload links for two hours after signing.
  -- Reserve the expiry window before Edge requests either link.
  insert into private.media_upload_cleanup(asset_id,remove_after)
  values(a.id,clock_timestamp()+interval '2 hours 15 minutes')
  on conflict(asset_id) do update set remove_after=greatest(private.media_upload_cleanup.remove_after,excluded.remove_after);
 end if;
 return jsonb_build_object('id',a.id,'bucket',a.bucket,'path_full',a.path_full,'path_thumb',a.path_thumb,'mime',a.mime,'bytes',a.bytes,'max_bytes',(select sb.file_size_limit from storage.buckets sb where sb.id=a.bucket),'status',a.status);
end $$;
create function command.media_finalize(req jsonb, verified jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('media.finalize'); a public.media_assets%rowtype; id uuid; rid uuid; idem uuid; fp text; result jsonb; audit uuid; valid boolean;
begin
 perform command._assert_active_actor(actor);
 begin id:=(req->>'aggregate_id')::uuid; rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; exception when others then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end;
 if id is null or rid is null or idem is null or req->>'command'<>'media.finalize' or req->'payload'<>'{}'::jsonb or req->'expected_version'<>'null'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end if;
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 select m.* into a from public.media_assets m where m.id = (req->>'aggregate_id')::uuid for update;
 if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_ACCESS_DENIED'); end if;
 perform command._lock_media_authorization(actor,a.owner_type,a.owner_id);
 if not command._media_authorized(actor,a.owner_type,a.owner_id) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_ACCESS_DENIED'); end if;
 fp:=encode(sha256(convert_to(id::text,'UTF8')),'hex'); result:=command._idempotency_begin(actor,'media.finalize',idem,fp); if result is not null then return result; end if;
 if a.status<>'UPLOADING' then perform public.raise_command_error('ILLEGAL_TRANSITION','MEDIA_ALREADY_FINALIZED'); end if;
 valid:=verified->'valid'='true'::jsonb;
 if valid then
  if coalesce(verified->>'hash','') !~ '^[0-9a-f]{64}$' or coalesce(verified->>'width','') !~ '^[0-9]{1,4}$' or coalesce(verified->>'height','') !~ '^[0-9]{1,4}$' or (verified->>'width')::int not between 1 and 2048 or (verified->>'height')::int not between 1 and 2048 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_VERIFICATION'); end if;
  update public.media_assets set status='READY',width=(verified->>'width')::int,height=(verified->>'height')::int,content_hash=verified->>'hash' where public.media_assets.id=(req->>'aggregate_id')::uuid returning * into a;
  delete from private.media_upload_cleanup where asset_id=a.id;
 else
  update public.media_assets set status='REJECTED' where public.media_assets.id=(req->>'aggregate_id')::uuid returning * into a;
  insert into private.media_upload_cleanup(asset_id,remove_after) values(a.id,now()) on conflict(asset_id) do nothing;
 end if;
 audit:=command._audit(rid,actor,'USER','media.finalize','media_asset',id,null,null,jsonb_build_object('status','UPLOADING'),jsonb_build_object('status',a.status));
 result:=jsonb_build_object('request_id',rid,'entity_id',id,'state',a.status,'version',1,'next_action',null,'audit_event_id',audit);
 perform command._idempotency_end(actor,'media.finalize',idem,result); return result;
end $$;
revoke all on function command._media_authorized(uuid,text,uuid),command._lock_media_authorization(uuid,text,uuid),command.media_request_upload(jsonb),command.media_asset_context(jsonb),command.media_finalize(jsonb,jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.media_request_upload(jsonb),command.media_asset_context(jsonb),command.media_finalize(jsonb,jsonb) to edge_command;

create function command.media_signed_read(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('media.signedRead'); a jsonb; rid uuid; idem uuid; fp text; result jsonb; aid uuid; id uuid;
begin
 perform command._assert_active_actor(actor);
 if req->>'command'<>'media.signedRead' or req->'expected_version'<>'null'::jsonb or req->'payload' not in ('{"rendition":"full"}'::jsonb,'{"rendition":"thumb"}'::jsonb) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end if;
 begin rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; id:=(req->>'aggregate_id')::uuid; exception when others then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end;
 a:=command.media_asset_context(req);
 fp:=encode(sha256(convert_to((jsonb_build_object('id',id,'payload',req->'payload'))::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,'media.signedRead',idem,fp); if result is not null then return result; end if;
 perform command._rate_limit('media.signedRead:'||actor::text,60,120);
 aid:=command._audit(rid,actor,'USER','media.signedRead','media_asset',id,null,null,null,null);
 result:=jsonb_build_object('request_id',rid,'entity_id',id,'state','READY','version',1,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,'media.signedRead',idem,result); return result;
end $$;
revoke all on function command.media_signed_read(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.media_signed_read(jsonb) to edge_command;

create function command.media_rejected_cleanup_pending(p_limit integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
  perform command._require_portfolio_cleanup_job();
  if p_limit is null or p_limit not between 1 and 100 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CLEANUP_LIMIT');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', due.id, 'bucket', due.bucket, 'fullPath', due.path_full, 'thumbPath', due.path_thumb
  )), '[]'::jsonb) into result
  from (
    select a.id, a.bucket, a.path_full, a.path_thumb
    from private.media_upload_cleanup c join public.media_assets a on a.id=c.asset_id
    where c.completed_at is null and c.remove_after<=now() and a.status='REJECTED' and a.bucket='private-media'
    order by c.remove_after, a.id limit p_limit
  ) due;
  return result;
end $$;

create function command.media_rejected_cleanup_complete(p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform command._require_portfolio_cleanup_job();
  update private.media_upload_cleanup c set completed_at=coalesce(c.completed_at,now())
  from public.media_assets a
  where a.id=c.asset_id and c.asset_id=p_id and c.remove_after<=now()
    and a.status='REJECTED' and a.bucket='private-media';
  if not found then perform public.raise_command_error('NOT_FOUND','CLEANUP_ASSET_NOT_FOUND'); end if;
end $$;
revoke all on function command.media_rejected_cleanup_pending(integer),command.media_rejected_cleanup_complete(uuid)
from public,anon,authenticated,service_role,edge_command;
grant execute on function command.media_rejected_cleanup_pending(integer),command.media_rejected_cleanup_complete(uuid) to edge_command;



