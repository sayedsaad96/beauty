alter table public.model_profiles add column profile_photo_version integer not null default 1
  check (profile_photo_version > 0);
alter table public.model_portfolio_items add column version integer not null default 1 check (version > 0);

create function authz._my_verified_phone()
returns boolean language sql stable security definer set search_path = ''
as $$
  select (select authz.auth_is_active()) and exists (
    select 1 from auth.users u
    where u.id = (select auth.uid()) and nullif(u.phone, '') is not null and u.phone_confirmed_at is not null
  );
$$;
revoke all on function authz._my_verified_phone() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._my_verified_phone() to authenticated;

create or replace view public.v_my_capabilities with (security_invoker = true) as
select (select authz.auth_is_active()) as is_client,
  (select authz._my_brand_memberships()) as brand_memberships,
  coalesce(m.status = 'ACTIVE', false) as is_model, false as is_admin,
  m.eligibility_state,
  case when m.user_id is not null then (select authz._my_model_verification_status()) end as verification_status,
  (select authz._my_verified_phone()) as phone_verified
from public.profiles p
left join public.model_profiles m on m.user_id = p.user_id
where p.user_id = (select authz.auth_uid());

create function command._model_text_list(p_value jsonb)
returns boolean language sql immutable set search_path = ''
as $$
  select case when jsonb_typeof(p_value) = 'array' then
    jsonb_array_length(p_value) <= 50 and not exists (
      select 1 from jsonb_array_elements(p_value) x
      where jsonb_typeof(x) <> 'string' or length(btrim(x #>> '{}')) not between 1 and 100
    )
  else false end;
$$;

create function command._model_area_list(p_value jsonb)
returns uuid[] language plpgsql stable set search_path = ''
as $$
declare result uuid[];
begin
  if not command._model_text_list(p_value) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MODEL_AREAS');
  end if;
  begin
    select coalesce(array_agg(value::uuid order by ordinal), '{}'::uuid[]) into result
    from jsonb_array_elements_text(p_value) with ordinality as areas(value, ordinal);
  exception when invalid_text_representation then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MODEL_AREAS');
  end;
  if cardinality(result) <> (select count(distinct a.id) from public.areas a where a.id = any(result)) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MODEL_AREAS');
  end if;
  return result;
end;
$$;

create function command._model_ready_photo(p_actor uuid, p_asset uuid)
returns void language plpgsql set search_path = ''
as $$
begin
  perform 1 from public.media_assets a
  where a.id = p_asset and a.owner_type = 'MODEL' and a.owner_id = p_actor
    and a.bucket = 'model-media' and a.status = 'READY'
  for share;
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'MODEL_MEDIA_NOT_FOUND');
  end if;
end;
$$;

create function command._execute_model_command(p_request jsonb, p_scope text)
returns jsonb language plpgsql set search_path = ''
as $$
declare
  actor uuid := command._require_authenticated_actor(p_scope);
  fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  payload jsonb := p_request->'payload';
  request_id uuid;
  idem_key uuid;
  target_id uuid;
  expected_version integer;
  expected_number numeric;
  model public.model_profiles%rowtype;
  item public.model_portfolio_items%rowtype;
  dob date;
  area_list uuid[];
  photo_changed boolean;
  entity_id uuid := actor;
  entity_version integer := 1;
  entity_state text := 'ACTIVE';
  audit_id uuid;
  audit_target text := 'model_profile';
  result jsonb;
begin
  if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields)
    or p_request - fields <> '{}'::jsonb or p_request->>'command' is distinct from p_scope
    or coalesce(p_request->>'request_id', '') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key', '') !~* uuid_pattern
    or (jsonb_typeof(p_request->'aggregate_id') <> 'null' and coalesce(p_request->>'aggregate_id', '') !~* uuid_pattern)
    or jsonb_typeof(p_request->'expected_version') not in ('number','null')
    or jsonb_typeof(payload) is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMAND_ENVELOPE');
  end if;
  request_id := (p_request->>'request_id')::uuid;
  idem_key := (p_request->>'idempotency_key')::uuid;
  target_id := (p_request->>'aggregate_id')::uuid;
  expected_number := (p_request->>'expected_version')::numeric;
  if (target_id is null) <> (expected_number is null)
     or expected_number not between 1 and 2147483647 or expected_number <> trunc(expected_number) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPECTED_VERSION');
  end if;
  expected_version := expected_number::integer;

  -- Account mutations use the same profile lock. This also serializes concurrent registration.
  perform 1 from public.profiles where user_id = actor for no key update;
  perform command._assert_active_actor(actor);
  result := command._idempotency_begin(actor, p_scope, idem_key, encode(sha256(convert_to(
    jsonb_build_array(target_id, expected_version, payload)::text, 'UTF8')), 'hex'));
  if result is not null then return result; end if;
  perform command._rate_limit(p_scope || ':' || actor::text, 60, 30);

  if p_scope <> 'model.register' then
    select m.* into model from public.model_profiles m where m.user_id = actor for update;
    if not found or model.status <> 'ACTIVE' then
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'ACTIVE_MODEL_REQUIRED');
    end if;
  end if;
  if payload ? 'display_name' and (
    jsonb_typeof(payload->'display_name') <> 'string'
    or length(btrim(payload->>'display_name')) not between 2 and 60) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_DISPLAY_NAME');
  end if;

  case p_scope
    when 'model.register' then
      if target_id is not null or not (payload ?& array['display_name','date_of_birth','adult_declared','terms_document_id','profile_photo_media_id'])
        or payload - array['display_name','date_of_birth','adult_declared','terms_document_id','profile_photo_media_id'] <> '{}'::jsonb
        or coalesce(payload->>'date_of_birth', '') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
        or coalesce(payload->>'terms_document_id', '') !~* uuid_pattern
        or coalesce(payload->>'profile_photo_media_id', '') !~* uuid_pattern
        or payload->'adult_declared' is distinct from 'true'::jsonb then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MODEL_REGISTRATION');
      end if;
      if not command._flag_enabled('model_registration_enabled') then
        perform public.raise_command_error('FEATURE_DISABLED', 'MODEL_REGISTRATION_DISABLED');
      end if;
      begin
        dob := (payload->>'date_of_birth')::date;
      exception when datetime_field_overflow or invalid_datetime_format then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_DATE_OF_BIRTH');
      end;
      if extract(year from age((statement_timestamp() at time zone 'Africa/Cairo')::date, dob)) < 18 then
        perform public.raise_command_error('VALIDATION_ERROR', 'UNDER_MINIMUM_AGE');
      end if;
      if not exists (select 1 from auth.users u where u.id = actor
        and nullif(u.phone, '') is not null and u.phone_confirmed_at is not null) then
        perform public.raise_command_error('FORBIDDEN_SCOPE', 'VERIFIED_PHONE_REQUIRED');
      end if;
      if exists (select 1 from public.model_profiles m where m.user_id = actor) then
        perform public.raise_command_error('ILLEGAL_TRANSITION', 'MODEL_ALREADY_REGISTERED');
      end if;
      perform command._model_ready_photo(actor, (payload->>'profile_photo_media_id')::uuid);
      perform command._accept_account_consents(actor, jsonb_build_array(
        jsonb_build_object('consent_type','TERMS','legal_document_id',payload->'terms_document_id'),
        jsonb_build_object('consent_type','ADULT_DECLARATION','legal_document_id',null)));
      insert into public.model_profiles (user_id, display_name, adult_declared_at, profile_photo_media_id)
      values (actor, btrim(payload->>'display_name'), statement_timestamp(), (payload->>'profile_photo_media_id')::uuid);
      insert into private.model_birthdates (user_id, date_of_birth) values (actor, dob);
      insert into public.user_roles (user_id, role, source) values (actor, 'MODEL', p_scope)
      on conflict (user_id, role) do nothing;
      perform command.recompute_model_eligibility(actor);
      select m.version into entity_version from public.model_profiles m where m.user_id = actor;

    when 'model.updateProfile' then
      if target_id is distinct from actor then
        perform public.raise_command_error('FORBIDDEN_SCOPE', 'MODEL_ACTOR_MISMATCH');
      end if;
      if model.version <> expected_version then
        perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
      end if;
      if payload = '{}'::jsonb or payload - array[
        'display_name','area_id','bio','profile_photo_media_id','work_types','compensation_preference','directory_visible'] <> '{}'::jsonb
        or (payload ? 'area_id' and payload->'area_id' <> 'null'::jsonb and coalesce(payload->>'area_id', '') !~* uuid_pattern)
        or (payload ? 'profile_photo_media_id' and coalesce(payload->>'profile_photo_media_id', '') !~* uuid_pattern)
        or (payload ? 'work_types' and not command._model_text_list(payload->'work_types'))
        or (payload ? 'directory_visible' and jsonb_typeof(payload->'directory_visible') <> 'boolean')
        or (payload ? 'bio' and (jsonb_typeof(payload->'bio') not in ('string','null') or length(payload->>'bio') > 2000))
        or (payload ? 'compensation_preference' and payload->'compensation_preference' <> 'null'::jsonb
          and payload->>'compensation_preference' not in ('PAID','TFP','NEGOTIABLE')) then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MODEL_PROFILE');
      end if;
      if payload->>'area_id' is not null then
        perform command._model_area_list(jsonb_build_array(payload->'area_id'));
      end if;
      photo_changed := payload ? 'profile_photo_media_id'
        and (payload->>'profile_photo_media_id')::uuid is distinct from model.profile_photo_media_id;
      if payload ? 'profile_photo_media_id' then
        perform command._model_ready_photo(actor, (payload->>'profile_photo_media_id')::uuid);
      end if;
      update public.model_profiles set
        display_name = coalesce(btrim(payload->>'display_name'), model.display_name),
        area_id = case when payload ? 'area_id' then (payload->>'area_id')::uuid else model.area_id end,
        bio = case when payload ? 'bio' then payload->>'bio' else model.bio end,
        profile_photo_media_id = coalesce((payload->>'profile_photo_media_id')::uuid, model.profile_photo_media_id),
        profile_photo_version = model.profile_photo_version + photo_changed::integer,
        work_types = case when payload ? 'work_types' then array(select jsonb_array_elements_text(payload->'work_types')) else model.work_types end,
        compensation_preference = case when payload ? 'compensation_preference' then payload->>'compensation_preference' else model.compensation_preference end,
        directory_visible = coalesce((payload->>'directory_visible')::boolean, model.directory_visible),
        version = model.version + 1
      where user_id = actor returning version into entity_version;
      if photo_changed then
        update public.verification_checks v set result = case when v.result = 'PASSED' then 'EXPIRED'::public.verification_result
          else 'CANCELLED'::public.verification_result end
        where v.subject_user_id = actor and v.result in ('PASSED','PENDING');
      end if;

    when 'model.setOpenCall' then
      if target_id is not null or jsonb_typeof(payload->'is_active') is distinct from 'boolean'
        or payload - array['is_active','project_types','area_ids','availability_note','compensation_type','bio'] <> '{}'::jsonb
        or (payload ? 'project_types' and not command._model_text_list(payload->'project_types'))
        or (payload ? 'availability_note' and (jsonb_typeof(payload->'availability_note') not in ('string','null') or length(payload->>'availability_note') > 2000))
        or (payload ? 'bio' and (jsonb_typeof(payload->'bio') not in ('string','null') or length(payload->>'bio') > 2000))
        or (payload ? 'compensation_type' and payload->'compensation_type' <> 'null'::jsonb
          and payload->>'compensation_type' not in ('PAID','TFP','NEGOTIABLE')) then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MODEL_OPEN_CALL');
      end if;
      area_list := command._model_area_list(coalesce(payload->'area_ids', '[]'::jsonb));
      insert into public.model_open_calls as current_call
        (model_user_id, project_types, area_ids, availability_note, compensation_type, bio, is_active)
      values (actor, array(select jsonb_array_elements_text(coalesce(payload->'project_types', '[]'::jsonb))),
        area_list, payload->>'availability_note', payload->>'compensation_type', payload->>'bio', (payload->>'is_active')::boolean)
      on conflict (model_user_id) do update set
        project_types = case when payload ? 'project_types' then excluded.project_types else current_call.project_types end,
        area_ids = case when payload ? 'area_ids' then excluded.area_ids else current_call.area_ids end,
        availability_note = case when payload ? 'availability_note' then excluded.availability_note else current_call.availability_note end,
        compensation_type = case when payload ? 'compensation_type' then excluded.compensation_type else current_call.compensation_type end,
        bio = case when payload ? 'bio' then excluded.bio else current_call.bio end,
        is_active = excluded.is_active, updated_at = statement_timestamp();
      audit_target := 'model_open_call';
      entity_state := case when (payload->>'is_active')::boolean then 'ACTIVE' else 'INACTIVE' end;

    when 'model.portfolioUpsert' then
      if coalesce(payload->>'media_asset_id', '') !~* uuid_pattern
        or payload - array['media_asset_id','caption','work_type','sort','is_hidden'] <> '{}'::jsonb
        or (payload ? 'caption' and (jsonb_typeof(payload->'caption') not in ('string','null') or length(payload->>'caption') > 2000))
        or (payload ? 'work_type' and (jsonb_typeof(payload->'work_type') not in ('string','null') or length(payload->>'work_type') > 100))
        or (payload ? 'sort' and (jsonb_typeof(payload->'sort') <> 'number' or payload->>'sort' !~ '^-?[0-9]{1,8}$'))
        or (payload ? 'is_hidden' and jsonb_typeof(payload->'is_hidden') <> 'boolean') then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MODEL_PORTFOLIO_ITEM');
      end if;
      if target_id is not null then
        select v.* into item from public.model_portfolio_items v
        where v.id = target_id and v.model_user_id = actor for update;
        if not found then
          perform public.raise_command_error('NOT_FOUND', 'MODEL_PORTFOLIO_ITEM_NOT_FOUND');
        end if;
        if item.version <> expected_version then
          perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
        end if;
        if item.source <> 'SELF' then
          perform public.raise_command_error('FORBIDDEN_SCOPE', 'MODEL_PORTFOLIO_ITEM_NOT_EDITABLE');
        end if;
      end if;
      perform command._model_ready_photo(actor, (payload->>'media_asset_id')::uuid);
      if exists (select 1 from public.model_portfolio_items v where v.model_user_id = actor
        and v.media_asset_id = (payload->>'media_asset_id')::uuid and v.id is distinct from target_id) then
        perform public.raise_command_error('ILLEGAL_TRANSITION', 'MODEL_MEDIA_ALREADY_IN_PORTFOLIO');
      end if;
      if target_id is null then
        insert into public.model_portfolio_items (model_user_id, media_asset_id, caption, work_type, sort, is_hidden)
        values (actor, (payload->>'media_asset_id')::uuid, payload->>'caption', payload->>'work_type',
          coalesce((payload->>'sort')::integer, 0), coalesce((payload->>'is_hidden')::boolean, false))
        returning * into item;
      else
        update public.model_portfolio_items set media_asset_id = (payload->>'media_asset_id')::uuid,
          caption = case when payload ? 'caption' then payload->>'caption' else item.caption end,
          work_type = case when payload ? 'work_type' then payload->>'work_type' else item.work_type end,
          sort = coalesce((payload->>'sort')::integer, item.sort),
          is_hidden = coalesce((payload->>'is_hidden')::boolean, item.is_hidden),
          version = item.version + 1
        where id = target_id returning * into item;
      end if;
      audit_target := 'model_portfolio_item';
      entity_id := item.id;
      entity_version := item.version;
      entity_state := case when item.is_hidden then 'HIDDEN' else 'VISIBLE' end;
  end case;

  audit_id := command._audit(request_id, actor, 'USER', p_scope, audit_target, entity_id, null, null,
    null, jsonb_build_object('state', entity_state, 'version', entity_version));
  result := jsonb_build_object('request_id', request_id, 'entity_id', entity_id, 'state', entity_state,
    'version', entity_version, 'next_action', null, 'audit_event_id', audit_id);
  perform command._idempotency_end(actor, p_scope, idem_key, result);
  return result;
end;
$$;

create function command.model_register(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_model_command($1, 'model.register'); $$;
create function command.model_update_profile(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_model_command($1, 'model.updateProfile'); $$;
create function command.model_set_open_call(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_model_command($1, 'model.setOpenCall'); $$;
create function command.model_portfolio_upsert(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_model_command($1, 'model.portfolioUpsert'); $$;

revoke all on function command._model_text_list(jsonb), command._model_area_list(jsonb),
  command._model_ready_photo(uuid,uuid), command._execute_model_command(jsonb,text),
  command.model_register(jsonb), command.model_update_profile(jsonb), command.model_set_open_call(jsonb),
  command.model_portfolio_upsert(jsonb) from public, anon, authenticated, service_role, edge_command;
grant execute on function command.model_register(jsonb), command.model_update_profile(jsonb),
  command.model_set_open_call(jsonb), command.model_portfolio_upsert(jsonb) to edge_command;

create or replace function command._media_authorized(actor uuid, owner_kind text, owner uuid) returns boolean language sql stable security definer set search_path='' as $$
 select case when owner_kind in ('USER','MODEL') then actor=owner when owner_kind='BRAND' then exists (
  select 1 from public.brand_memberships m where m.brand_id=owner and m.user_id=actor and m.status='ACTIVE' and
   (m.member_role='OWNER' or exists(select 1 from public.branch_permissions bp left join public.branches b on b.id=bp.branch_id and b.brand_id=owner and b.status='ACTIVE' where bp.membership_id=m.id and bp.permission::text='MEDIA_MANAGE' and (bp.branch_id is null or b.id is not null)))
 ) else false end
$$;

create or replace function command.media_request_upload(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('media.requestUpload'); p jsonb:=req->'payload'; owner uuid; kind text; size bigint; mime text; id uuid; rid uuid; idem uuid; fp text; result jsonb; audit uuid; max_size bigint; target_bucket text;
begin
 perform command._assert_active_actor(actor);
 if jsonb_typeof(req) <> 'object' or req->>'command'<>'media.requestUpload' or req->'aggregate_id'<>'null'::jsonb or req->'expected_version'<>'null'::jsonb or jsonb_typeof(p)<>'object' or not (p ?& array['owner_type','owner_id','mime','bytes']) or p-array['owner_type','owner_id','mime','bytes']<>'{}'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end if;
 begin owner:=(p->>'owner_id')::uuid; rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; size:=(p->>'bytes')::bigint; exception when others then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end;
 kind:=p->>'owner_type'; mime:=p->>'mime';
 target_bucket:=case when kind='MODEL' then 'model-media' else 'private-media' end;
 select sb.file_size_limit into max_size from storage.buckets sb where sb.id=target_bucket;
 if owner is null or rid is null or idem is null or kind not in ('USER','BRAND','MODEL') or mime not in ('image/jpeg','image/webp') or size is null or size<1 or max_size is null or size>max_size then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA'); end if;
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 perform command._lock_media_authorization(actor,kind,owner);
 if not command._media_authorized(actor,kind,owner) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_ACCESS_DENIED'); end if;
 fp:=encode(sha256(convert_to(p::text,'UTF8')),'hex'); result:=command._idempotency_begin(actor,'media.requestUpload',idem,fp);
 if result is not null then return result; end if;
 perform command._rate_limit('media.requestUpload:'||actor::text,3600,30);
 id:=gen_random_uuid();
 insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,uploaded_by) values(id,kind,owner,target_bucket,kind||'/'||owner::text||'/'||id::text||'/full',kind||'/'||owner::text||'/'||id::text||'/thumb',mime,size,actor);
 audit:=command._audit(rid,actor,'USER','media.requestUpload','media_asset',id,null,null,null,jsonb_build_object('status','UPLOADING'));
 result:=jsonb_build_object('request_id',rid,'entity_id',id,'state','UPLOADING','version',1,'next_action',null,'audit_event_id',audit);
 perform command._idempotency_end(actor,'media.requestUpload',idem,result); return result;
end $$;

create or replace function command.media_rejected_cleanup_pending(p_limit integer) returns jsonb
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
    where c.completed_at is null and c.remove_after<=now() and a.status='REJECTED' and a.bucket in ('private-media','model-media')
    order by c.remove_after, a.id limit p_limit
  ) due;
  return result;
end $$;


create or replace function command.media_rejected_cleanup_complete(p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform command._require_portfolio_cleanup_job();
  update private.media_upload_cleanup c set completed_at=coalesce(c.completed_at,now())
  from public.media_assets a
  where a.id=c.asset_id and c.asset_id=p_id and c.remove_after<=now()
    and a.status='REJECTED' and a.bucket in ('private-media','model-media');
  if not found then perform public.raise_command_error('NOT_FOUND','CLEANUP_ASSET_NOT_FOUND'); end if;
end $$;
