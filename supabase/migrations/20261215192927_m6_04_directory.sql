-- This projection is never granted to the Data API. Commands enforce brand scope and quota.
create view private.v_model_directory with (security_invoker = true) as
select m.user_id, m.display_name, m.area_id, m.bio, m.work_types, m.compensation_preference,
  m.profile_photo_media_id, m.profile_photo_version, m.eligibility_state = 'ELIGIBLE' as age_eligible,
  c.model_user_id is not null as has_open_call, c.project_types, c.area_ids as open_call_area_ids,
  c.availability_note, c.compensation_type as open_call_compensation_type, c.bio as open_call_bio
from public.model_profiles m
join public.profiles p on p.user_id = m.user_id and p.account_status = 'ACTIVE'
join auth.users u on u.id = m.user_id and u.deleted_at is null
left join public.model_open_calls c on c.model_user_id = m.user_id and c.is_active
where m.status = 'ACTIVE' and m.directory_visible
  and not exists (
    select 1 from public.account_restrictions r
    where r.subject_type = 'USER' and r.subject_id = m.user_id and r.scope in ('ACCOUNT','MODEL_DIRECTORY')
      and r.starts_at <= statement_timestamp() and (r.ends_at is null or r.ends_at > statement_timestamp())
  );
revoke all on private.v_model_directory from public, anon, authenticated, service_role, edge_command;
create index model_directory_name_idx on public.model_profiles (display_name,user_id)
where status = 'ACTIVE' and directory_visible;

create function command._directory_brand_error(p_actor uuid, p_brand uuid)
returns text language plpgsql stable set search_path = ''
as $$
declare membership public.brand_memberships%rowtype;
begin
  select m.* into membership from public.brand_memberships m
  where m.user_id = p_actor and m.brand_id = p_brand and m.status = 'ACTIVE';
  if not found then return 'FORBIDDEN_SCOPE'; end if;
  if not authz.auth_brand_trusted(p_brand) then return 'NOT_TRUSTED'; end if;
  if (membership.member_role <> 'OWNER' and not exists (
    select 1 from public.branch_permissions bp where bp.membership_id = membership.id
      and bp.branch_id is null and bp.permission = 'COLLAB_DIRECTORY_VIEW'
  )) or exists (
    select 1 from public.account_restrictions r where r.subject_type = 'USER' and r.subject_id = p_actor
      and r.scope = 'MODEL_DIRECTORY' and r.starts_at <= statement_timestamp()
      and (r.ends_at is null or r.ends_at > statement_timestamp())
  ) then return 'FORBIDDEN_SCOPE'; end if;
  return null;
end;
$$;

create function command._directory_blocked(p_actor uuid, p_brand uuid, p_model uuid)
returns boolean language sql stable set search_path = ''
as $$
  select exists (
    select 1 from public.user_blocks b
    where (b.blocker_user_id = p_model and b.blocked_user_id in (
      select p_actor union all
      select m.user_id from public.brand_memberships m where m.brand_id = p_brand and m.member_role = 'OWNER' and m.status = 'ACTIVE'
    )) or (b.blocked_user_id = p_model and b.blocker_user_id in (
      select p_actor union all
      select m.user_id from public.brand_memberships m where m.brand_id = p_brand and m.member_role = 'OWNER' and m.status = 'ACTIVE'
    ))
  );
$$;

create function command._directory_take_quota(p_brand uuid)
returns jsonb language plpgsql set search_path = ''
as $$
declare
  local_day date := (clock_timestamp() at time zone 'Africa/Cairo')::date;
  started timestamptz := local_day::timestamp at time zone 'Africa/Cairo';
  resets timestamptz := (local_day + 1)::timestamp at time zone 'Africa/Cairo';
  max_count integer := command._brand_trust_config('directory_profile_views_per_brand_per_day', 200, 0);
begin
  if max_count > 0 then
    insert into private.rate_limit_buckets as bucket (bucket_key, window_start, window_end, count)
    values ('model-directory:' || p_brand::text, started, resets, 1)
    on conflict (bucket_key, window_start) do update set count = bucket.count + 1
    where bucket.count < max_count;
    if found then return null; end if;
  end if;
  return jsonb_build_object('error', jsonb_build_object(
    'code','RATE_LIMITED','message_key','DIRECTORY_DAILY_LIMIT','retryable',false),
    'next_action',jsonb_build_object('reset_at',to_char(resets at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'))::text);
end;
$$;

create function command._directory_collaboration_rating(p_model uuid)
returns jsonb language plpgsql stable set search_path = ''
as $$
declare
  average numeric;
  sample_size bigint := 0;
  min_sample integer := command._brand_trust_config('review_min_sample_for_average',3,1);
begin
  -- Agreements and published reviews are introduced by M6-07 and M6-14.
  if to_regclass('public.collaboration_agreements') is not null
     and to_regclass('public.collaboration_reviews') is not null then
    execute $reviews$
      select avg(r.rating), count(*)
      from public.collaboration_reviews r
      join public.collaboration_agreements a on a.id = r.agreement_id
      where a.model_user_id = $1 and r.from_party = 'BRAND' and r.to_party = 'MODEL'
        and r.status = 'PUBLISHED' and r.published_at is not null
    $reviews$ into average, sample_size using p_model;
  end if;
  return jsonb_build_object('average',case when sample_size >= min_sample then round(average,2) end,
    'sample_size',sample_size);
end;
$$;

create function command._directory_view_audit(p_actor uuid,p_brand uuid,p_model uuid,p_request_id uuid)
returns uuid language sql set search_path = ''
as $$
  select command._audit(p_request_id,p_actor,'USER','directory.profile_viewed','model_profile',p_model,
    null,null,null,jsonb_build_object('brand_id',p_brand));
$$;

create function command._directory_link_access(p_actor uuid,p_brand uuid,p_model uuid,p_request_id uuid)
returns jsonb language plpgsql set search_path = ''
as $$
declare brand uuid := p_brand; quota_error jsonb;
begin
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  if brand is null then
    select m.brand_id into brand from public.brand_memberships m
    where m.user_id = p_actor and m.status = 'ACTIVE'
      and command._directory_brand_error(p_actor,m.brand_id) is null
    order by m.brand_id limit 1;
  end if;
  if brand is null or command._directory_brand_error(p_actor,brand) is not null
     or not exists(select 1 from private.v_model_directory d where d.user_id = p_model)
     or command._directory_blocked(p_actor,brand,p_model) then
    return jsonb_build_object('state','NOT_ALLOWED');
  end if;
  quota_error := command._directory_take_quota(brand);
  if quota_error is not null then return quota_error; end if;
  return jsonb_build_object('state','AUTHORIZED','brand_id',brand,
    'audit_event_id',command._directory_view_audit(p_actor,brand,p_model,p_request_id));
end;
$$;

create function command._execute_directory_command(req jsonb, scope text)
returns jsonb language plpgsql set search_path = ''
as $$
declare
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  brand uuid;
  model_id uuid;
  area uuid;
  permission_error text;
  quota_error jsonb;
  page_limit integer;
  page_offset integer;
  result jsonb;
  aid text := '';
  entity uuid;
  state text;
  unavailable constant jsonb := '{"error":{"code":"NOT_FOUND","message_key":"DIRECTORY_PROFILE_NOT_FOUND","retryable":false}}';
begin
  perform command._share_envelope(req,scope);
  if coalesce(p->>'brand_id','') !~* uuid_pattern then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_DIRECTORY_REQUEST');
  end if;
  brand := (p->>'brand_id')::uuid;
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  perform command._assert_active_actor(actor);
  permission_error := command._directory_brand_error(actor,brand);
  if permission_error is not null then
    perform public.raise_command_error(permission_error,'DIRECTORY_ACCESS_DENIED');
  end if;

  if scope = 'directory.search' then
    if p - array['brand_id','area_id','work_type','compensation_type','has_open_call','limit','offset'] <> '{}'::jsonb
      or (p ? 'area_id' and coalesce(p->>'area_id','') !~* uuid_pattern)
      or (p ? 'work_type' and (jsonb_typeof(p->'work_type') <> 'string' or length(btrim(p->>'work_type')) not between 1 and 100))
      or (p ? 'compensation_type' and coalesce(p->>'compensation_type','') not in ('PAID','TFP','NEGOTIABLE'))
      or (p ? 'has_open_call' and jsonb_typeof(p->'has_open_call') <> 'boolean')
      or (p ? 'limit' and (jsonb_typeof(p->'limit') <> 'number' or p->>'limit' !~ '^(?:[1-9]|1[0-9]|20)$'))
      or (p ? 'offset' and (jsonb_typeof(p->'offset') <> 'number' or p->>'offset' !~ '^(?:0|[1-9][0-9]?|1[0-9]{2}|200)$')) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_DIRECTORY_FILTERS');
    end if;
    quota_error := command._directory_take_quota(brand);
    if quota_error is not null then return quota_error; end if;
    area := (p->>'area_id')::uuid;
    page_limit := coalesce((p->>'limit')::integer,20);
    page_offset := coalesce((p->>'offset')::integer,0);
    with recursive areas as (
      select a.id from public.public_areas a where a.id = area
      union
      select a.id from public.public_areas a join areas parent on a.parent_id = parent.id
    ), candidates as (
      select d.user_id as model_user_id, d.display_name, d.area_id, d.work_types, d.has_open_call,
        coalesce(d.open_call_compensation_type,d.compensation_preference) as compensation_type
      from private.v_model_directory d
      where (area is null or exists(select 1 from areas a where a.id = d.area_id or a.id = any(d.open_call_area_ids)))
        and (not(p ? 'work_type') or btrim(p->>'work_type') = any(d.work_types)
          or btrim(p->>'work_type') = any(d.project_types))
        and (not(p ? 'compensation_type') or p->>'compensation_type' = coalesce(d.open_call_compensation_type,d.compensation_preference))
        and (not(p ? 'has_open_call') or (p->>'has_open_call')::boolean = d.has_open_call)
        and not command._directory_blocked(actor,brand,d.user_id)
      order by d.display_name,d.user_id limit page_limit + 1 offset page_offset
    ), page as (
      select * from candidates order by display_name,model_user_id limit page_limit
    )
    select jsonb_build_object('items',coalesce(jsonb_agg(to_jsonb(page) order by page.display_name,page.model_user_id),'[]'::jsonb),
      'next_offset',case when page_offset + page_limit <= 200
        and (select count(*) from candidates) > page_limit then page_offset + page_limit end)
    into result from page;
    state := 'RESULTS';
    entity := brand;
  else
    if p - array['brand_id','model_user_id','portfolio_offset'] <> '{}'::jsonb
      or coalesce(p->>'model_user_id','') !~* uuid_pattern
      or (p ? 'portfolio_offset' and (jsonb_typeof(p->'portfolio_offset') <> 'number'
        or p->>'portfolio_offset' !~ '^(?:0|[1-9][0-9]?|1[0-9]{2}|200)$')) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_DIRECTORY_PROFILE_REQUEST');
    end if;
    quota_error := command._directory_take_quota(brand);
    if quota_error is not null then return quota_error; end if;
    model_id := (p->>'model_user_id')::uuid;
    page_offset := coalesce((p->>'portfolio_offset')::integer,0);
    if command._directory_blocked(actor,brand,model_id) then return unavailable; end if;
    select jsonb_build_object('profile',jsonb_build_object(
      'model_user_id',d.user_id,'display_name',d.display_name,'area_id',d.area_id,'bio',d.bio,'work_types',d.work_types,
      'compensation_preference',d.compensation_preference,'profile_photo_path',photo.path_thumb,
      'eligible_to_confirm',case when d.age_eligible and coalesce(verification.passed,false)
        then 'YES' else 'PENDING' end,
      'rating',command._directory_collaboration_rating(d.user_id),
      'open_call',case when d.has_open_call then jsonb_build_object('project_types',d.project_types,
        'area_ids',d.open_call_area_ids,'availability_note',d.availability_note,
        'compensation_type',d.open_call_compensation_type,'bio',d.open_call_bio) end,
      'portfolio',items.portfolio,'portfolio_next_offset',items.next_offset))
    into result from private.v_model_directory d
    left join public.media_assets photo on photo.id = d.profile_photo_media_id and photo.owner_type = 'MODEL'
      and photo.owner_id = d.user_id and photo.status = 'READY' and photo.bucket = 'model-media'
    left join lateral (
      select v.result = 'PASSED' and v.expires_at > statement_timestamp()
        and v.reference_media_version = d.profile_photo_version as passed
      from public.verification_checks v where v.subject_user_id = d.user_id
      order by v.created_at desc,v.id desc limit 1
    ) verification on true
    cross join lateral (
      with candidates as (
        select v.id,v.caption,v.work_type,a.path_thumb as thumbnail_path,v.sort
        from public.model_portfolio_items v
        join public.media_assets a on a.id = v.media_asset_id and a.owner_type = 'MODEL'
          and a.owner_id = d.user_id and a.bucket = 'model-media' and a.status = 'READY'
        where v.model_user_id = d.user_id and not v.is_hidden
        order by v.sort,v.id limit 21 offset page_offset
      ), page as (
        select * from candidates order by sort,id limit 20
      )
      select coalesce(jsonb_agg(to_jsonb(page)-'sort' order by page.sort,page.id),'[]'::jsonb) as portfolio,
        case when page_offset + 20 <= 200 and (select count(*) from candidates) > 20
          then page_offset + 20 end as next_offset
      from page
    ) items
    where d.user_id = model_id;
    if not found then return unavailable; end if;
    aid := command._directory_view_audit(actor,brand,model_id,(req->>'request_id')::uuid)::text;
    state := 'AVAILABLE';
    entity := model_id;
  end if;
  return jsonb_build_object('request_id',req->>'request_id','entity_id',entity,'state',state,
    'version',1,'next_action',result::text,'audit_event_id',aid);
end;
$$;

create function command.directory_search(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_directory_command($1,'directory.search'); $$;
create function command.directory_profile(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_directory_command($1,'directory.profile'); $$;

revoke all on function command._directory_brand_error(uuid,uuid), command._directory_blocked(uuid,uuid,uuid),
  command._directory_take_quota(uuid), command._directory_collaboration_rating(uuid), command._directory_view_audit(uuid,uuid,uuid,uuid),
  command._directory_link_access(uuid,uuid,uuid,uuid), command._execute_directory_command(jsonb,text),
  command.directory_search(jsonb), command.directory_profile(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.directory_search(jsonb), command.directory_profile(jsonb) to edge_command;

create or replace function command.share_create_link(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('share.createLink'); p jsonb:=req->'payload'; target uuid; brand uuid; rid uuid; idem uuid; result jsonb; path text; aid uuid; fp text;
 re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 perform command._share_envelope(req,'share.createLink');
 if not(p ?& array['target_type','target_id']) or p-array['target_type','target_id']<>'{}'::jsonb or coalesce(p->>'target_type','') not in ('BRAND','PORTFOLIO_ITEM','MODEL_PROFILE') or coalesce(p->>'target_id','') !~* re then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SHARE_TARGET'); end if;
 target:=(p->>'target_id')::uuid; rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid;
 fp:=encode(sha256(convert_to(p::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,'share.createLink',idem,fp);
 perform 1 from public.profiles where user_id=actor for no key update;
 perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if p->>'target_type'='MODEL_PROFILE' then
  if target is distinct from actor then perform public.raise_command_error('FORBIDDEN_SCOPE','MODEL_ACTOR_MISMATCH'); end if;
  perform 1 from public.model_profiles where user_id=target and status='ACTIVE' for update;
  if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','ACTIVE_MODEL_REQUIRED'); end if;
 else
  if p->>'target_type'='BRAND' then select id into brand from public.public_brand_projection where id=target;
  else select brand_id into brand from public.public_portfolio_projection where id=target; end if;
  if brand is null then perform public.raise_command_error('NOT_FOUND','SHARE_TARGET_NOT_FOUND'); end if;
  perform command._lock_media_authorization(actor,'BRAND',brand);
  if not command._media_authorized(actor,'BRAND',brand) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED'); end if;
 end if;
 if result is not null then return result; end if;
 perform command._rate_limit('share.createLink:'||actor::text,60,60);
 update private.share_links set revoked_at=now() where target_type=p->>'target_type' and target_id=target and revoked_at is null;
 if p->>'target_type'='MODEL_PROFILE' then
  insert into private.share_links(token,target_type,target_id,created_by) values (encode(extensions.gen_random_bytes(24),'hex'),'MODEL_PROFILE',target,actor) returning '/m/'||token into path;
 elsif p->>'target_type'='BRAND' then
  update public.public_brand_projection set share_path=null where id=target returning share_path into path;
 else
  update public.public_portfolio_projection set share_path=null where id=target returning share_path into path;
 end if;
 update private.share_links set created_by=actor where target_type=p->>'target_type' and target_id=target and revoked_at is null;
 aid:=command._audit(rid,actor,'USER','share.createLink','share_target',target,null,null,null,jsonb_build_object('target_type',p->>'target_type','brand_id',brand));
 result:=jsonb_build_object('request_id',rid,'entity_id',target,'state','ACTIVE','version',1,'next_action',path,'audit_event_id',aid);
 perform command._idempotency_end(actor,'share.createLink',idem,result); return result;
end $$;

create or replace function command.share_resolve(req jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := command._require_share_principal('share.resolve');
  p jsonb := req->'payload';
  token_value text := p->>'token';
  brand_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  link private.share_links%rowtype;
  details jsonb;
  access_result jsonb;
begin
  perform command._share_envelope(req,'share.resolve');
  if p - array['token','brand_id'] <> '{}'::jsonb
    or coalesce(token_value,'') !~ '^[0-9a-f]{48}$'
    or (p ? 'brand_id' and coalesce(p->>'brand_id','') !~* brand_pattern) then
    perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND');
  end if;
  select * into link from private.share_links where token = token_value and revoked_at is null;
  if not found then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;

  if link.target_type in ('MODEL_PROFILE','CASTING') then
    if link.target_type = 'MODEL_PROFILE' then
      -- Serialize model link resolution with rotation and live brand permission changes.
      perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
      select * into link from private.share_links
      where token = token_value and revoked_at is null and target_type = 'MODEL_PROFILE';
      if not found then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
      if actor is not null then
        access_result := command._directory_link_access(actor,(p->>'brand_id')::uuid,link.target_id,(req->>'request_id')::uuid);
        if access_result ? 'error' then return access_result; end if;
        if access_result->>'state' = 'AUTHORIZED' then
          details := jsonb_build_object('target_type','MODEL_PROFILE','brand_id',access_result->>'brand_id');
          return jsonb_build_object('request_id',req->>'request_id','entity_id',link.target_id,
            'state','AUTHORIZED','version',1,'next_action',details::text,'audit_event_id',access_result->>'audit_event_id');
        end if;
      end if;
    end if;
    return jsonb_build_object('request_id',req->>'request_id','entity_id','',
      'state',case when actor is null then 'SIGN_IN_REQUIRED' else 'NOT_ALLOWED' end,
      'version',1,'next_action',null,'audit_event_id','');
  end if;

  if link.target_type = 'BRAND' and exists (
    select 1 from public.public_brand_projection b where b.id = link.target_id and b.share_path = '/b/' || link.token
  ) then
    details := jsonb_build_object('target_type',link.target_type,'brand_id',link.target_id);
  elsif link.target_type = 'PORTFOLIO_ITEM' and exists (
    select 1 from public.public_portfolio_projection x join public.public_brand_projection b on b.id = x.brand_id
    where x.id = link.target_id and x.public_path = link.publication_key and x.share_path = '/l/' || link.token
  ) then
    details := jsonb_build_object('target_type',link.target_type,'brand_id',link.brand_id);
  else
    perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND');
  end if;
  return jsonb_build_object('request_id',req->>'request_id','entity_id',link.target_id,'state','PUBLIC',
    'version',1,'next_action',details::text,'audit_event_id','');
end;
$$;
