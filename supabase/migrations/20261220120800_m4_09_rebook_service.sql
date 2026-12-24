-- Use the public visibility projections and the owned source row when opening
-- a rebook draft or claiming its lineage during a normal booking request.
create function command._service_rebook_brand(actor uuid,kind text,source uuid)
returns uuid language plpgsql stable set search_path='' as $$
declare brand uuid;
begin
  if kind='BOOKING' then
    select b.brand_id into brand from public.service_bookings b
    where b.id=source and b.client_user_id=actor and b.created_via='CLIENT_APP'
      and b.booking_status in ('COMPLETED','EXPIRED','REJECTED','CANCELLED_BY_CLIENT','CANCELLED_BY_BUSINESS','NO_SHOW');
  elsif kind in ('SAVED_BRAND','SAVED_LOOK') and exists (
    select 1 from public.user_saves s where s.user_id=actor and s.target_id=source
      and s.target_type=case when kind='SAVED_BRAND' then 'BRAND' else 'LOOK' end
  ) then
    if kind='SAVED_BRAND' then
      select id into brand from public.v_public_brands where id=source;
    else
      select brand_id into brand from public.v_public_portfolio where id=source;
    end if;
  end if;
  if brand is null then perform public.raise_command_error('NOT_FOUND','REBOOK_SERVICE_SOURCE_UNAVAILABLE'); end if;
  return brand;
end;
$$;

create function command.retention_rebook_service(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'retention.rebookService';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  kind text := p->>'source_type';
  source uuid;
  brand uuid;
  branch public.branches%rowtype;
  selection uuid;
  mode public.location_mode;
  area uuid;
  day date;
  req_id uuid;
  idem uuid;
  audit_id uuid;
  catalog jsonb;
  items jsonb := '[]';
  removed jsonb := '[]';
  quote jsonb;
  slots jsonb := '[]';
  draft_error text;
  result jsonb;
begin
  perform command._share_envelope(req,scope);
  if jsonb_typeof(p) is distinct from 'object' or p-array[
    'source_type','source_id','branch_id','branch_service_id','location_mode','client_area_id','date']<>'{}'::jsonb
    or coalesce(kind,'') not in ('BOOKING','SAVED_BRAND','SAVED_LOOK')
    or jsonb_typeof(p->'source_id') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_SERVICE');
  end if;
  source := (p->>'source_id')::uuid;
  selection := (p->>'branch_service_id')::uuid;
  mode := coalesce((p->>'location_mode')::public.location_mode,'IN_BRANCH');
  area := (p->>'client_area_id')::uuid;
  day := (p->>'date')::date;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  if day is not null and (not isfinite(day) or p->>'date'<>to_char(day,'YYYY-MM-DD')) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_DATE');
  end if;
  if mode<>'CLIENT_HOME' and area is not null then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CLIENT_AREA');
  end if;

  result := command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(p::text,'UTF8')),'hex'));
  perform command._assert_active_actor(actor);
  perform pg_advisory_xact_lock_shared(73024002);
  brand := command._service_rebook_brand(actor,kind,source);
  if result is not null then return result; end if;
  perform command._rate_limit(scope || ':' || actor::text,60,20);
  select b.* into branch
  from public.branches b join public.brands br on br.id=b.brand_id and br.brand_status='PUBLISHED'
  where b.brand_id=brand and b.status='ACTIVE' and (p->>'branch_id' is null or b.id=(p->>'branch_id')::uuid)
  order by (b.id=(select sb.branch_id from public.service_bookings sb where kind='BOOKING' and sb.id=source)) desc nulls last,
    b.is_primary desc,b.id
  limit 1;
  if not found then perform public.raise_command_error('NOT_FOUND','REBOOK_SERVICE_BRANCH_UNAVAILABLE'); end if;
  day := coalesce(day,(now() at time zone branch.timezone)::date);
  if day < (now() at time zone branch.timezone)::date then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_DATE');
  end if;

  with offerings as (
    select bs.id,bs.service_id,s.name,bs.price_amount,bs.currency,bs.duration_min,bs.max_quantity,
      bs.policy_id,policy.version as policy_version
    from public.branch_services bs
    join public.services s on s.id=bs.service_id and s.is_active
    join public.service_categories c on c.id=s.category_id and c.is_active
    join public.policies policy on policy.id=bs.policy_id and policy.status='ACTIVE'
    where bs.branch_id=branch.id and bs.is_active and mode=any(bs.location_modes)
  ), historical as (
    select bi.*,prior.service_id,o.id as current_id,
      min(bi.start_at) over(partition by coalesce(bi.schedule_group_id,bi.id)) as group_start
    from public.booking_items bi join public.branch_services prior on prior.id=bi.branch_service_id
    left join offerings o on o.service_id=prior.service_id and o.max_quantity>=bi.quantity
    where kind='BOOKING' and bi.booking_id=source
  ), mapped as (
    select h.*,dense_rank() over(order by group_start,coalesce(schedule_group_id,id))-1 as group_index
    from historical h
  )
  select
    (select coalesce(jsonb_agg(to_jsonb(o) order by o.name,o.id),'[]') from offerings o
      where kind<>'SAVED_LOOK' or exists (
        select 1 from public.portfolio_service_links l
        where l.portfolio_item_id=source and l.branch_service_id=o.id)),
    (select coalesce(jsonb_agg(jsonb_build_object('branch_service_id',m.current_id,'quantity',m.quantity,
      'execution_mode',m.execution_mode,'schedule_group',m.group_index) order by m.group_index,m.start_at,m.id),'[]')
      from mapped m where m.current_id is not null),
    (select coalesce(jsonb_agg(jsonb_build_object('service_id',m.service_id,'quantity',m.quantity)
      order by m.group_index,m.start_at,m.id),'[]') from mapped m where m.current_id is null)
  into catalog,items,removed;

  if selection is not null then
    if not exists (select 1 from jsonb_array_elements(catalog) c where c->>'id'=selection::text) then
      perform public.raise_command_error('NOT_FOUND','REBOOK_SERVICE_UNAVAILABLE');
    end if;
    items := jsonb_build_array(jsonb_build_object('branch_service_id',selection,'quantity',1,
      'execution_mode','SEQUENTIAL','schedule_group',0));
  end if;

  if items<>'[]'::jsonb then
    begin
      quote := command._quote(branch.id,items,mode,area);
      slots := command._candidate_slots(branch.id,items,day,(quote->>'travel_buffer_min')::integer,now());
      select coalesce(jsonb_agg(x-array['allocations','occupied_start_at','occupied_end_at'] order by ordinality),'[]')
      into slots from jsonb_array_elements(slots) with ordinality a(x,ordinality);
    exception when sqlstate 'P0001' then
      if sqlerrm not in ('INCOMPATIBLE_SERVICES','AREA_NOT_COVERED','SERVICE_UNAVAILABLE') then raise; end if;
      draft_error := sqlerrm;
    end;
  end if;

  audit_id := command._audit(req_id,actor,'USER',scope,'rebook_service_draft',source,null,null,null,
    jsonb_build_object('source_type',kind));
  perform command._outbox('rebook_service_started','rebook_service_draft',audit_id,
    jsonb_build_object('source_type',kind));
  result := jsonb_build_object('request_id',req_id,'entity_id',source,'state','DRAFT','version',1,
    'audit_event_id',audit_id,'next_action',jsonb_build_object(
      'source_type',kind,'source_id',source,'brand_id',brand,'branch_id',branch.id,'location_mode',mode,
      'client_area_id',area,'date',day,'timezone',branch.timezone,'catalog',catalog,'items',items,
      'removed_items',removed,'quote',quote,'slots',slots,'preview_error',draft_error
    )::text);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_SERVICE');
  return null;
end;
$$;

create unique index rebook_new_booking_idx on public.rebook_source_links(new_booking_id)
where new_booking_id is not null;

-- Delegate quotation, attribution, deposits and capacity to the normal booking
-- transaction. The outer key protects the booking and the source link together.
alter function command.booking_request(jsonb,jsonb) rename to _booking_request_without_rebook;
revoke all on function command._booking_request_without_rebook(jsonb,jsonb) from public,anon,authenticated,service_role,edge_command;

create function command.booking_request(req jsonb, verified_attribution jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  p jsonb := req->'payload';
  rebook jsonb := p->'rebook_source';
  actor uuid;
  source uuid;
  kind text;
  brand uuid;
  new_booking uuid;
  idem uuid;
  result jsonb;
begin
  if not coalesce(p ? 'rebook_source',false) then
    return command._booking_request_without_rebook(req,verified_attribution);
  end if;

  actor := command._require_authenticated_actor('booking.request');
  perform command._share_envelope(req,'booking.request');
  if (p ? 'manual' and p->'manual'<>'null'::jsonb)
    or jsonb_typeof(rebook) is distinct from 'object' or rebook-array['type','id']<>'{}'::jsonb
    or coalesce(rebook->>'type','') not in ('BOOKING','SAVED_BRAND','SAVED_LOOK')
    or jsonb_typeof(rebook->'id') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_SERVICE');
  end if;
  source := (rebook->>'id')::uuid;
  kind := rebook->>'type';
  idem := (req->>'idempotency_key')::uuid;

  result := command._idempotency_begin(actor,'booking.request',idem,
    encode(sha256(convert_to(p::text,'UTF8')),'hex'));
  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);
  if result is not null then return result; end if;
  perform pg_advisory_xact_lock_shared(73024002);
  brand := command._service_rebook_brand(actor,kind,source);
  if not exists(select 1 from public.branches b where b.id=(p->>'branch_id')::uuid and b.brand_id=brand) then
    perform public.raise_command_error('NOT_FOUND','REBOOK_SERVICE_BRANCH_UNAVAILABLE');
  end if;

  result := command._booking_request_without_rebook(req || jsonb_build_object(
    'idempotency_key',gen_random_uuid(),'payload',p-'rebook_source'),verified_attribution);
  if result ? 'entity_id' then
    new_booking := (result->>'entity_id')::uuid;
    insert into public.rebook_source_links(new_booking_id,source_type,source_id)
    values (new_booking,kind,source);
    if kind='BOOKING' then
      update public.service_bookings b set rebook_of_booking_id=source where b.id=new_booking;
    end if;
    if result->>'state'='CONFIRMED' then
      perform command._outbox('rebook_service_confirmed','booking',new_booking,'{}');
    end if;
  end if;
  perform command._idempotency_end(actor,'booking.request',idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_SERVICE');
  return null;
end;
$$;

create function private.queue_service_rebook_confirmed()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if exists(select 1 from public.rebook_source_links r where r.new_booking_id=new.id) then
    perform command._outbox('rebook_service_confirmed','booking',new.id,'{}');
  end if;
  return new;
end;
$$;
create trigger service_rebook_confirmed after update of booking_status on public.service_bookings
for each row when (new.booking_status='CONFIRMED' and old.booking_status<>'CONFIRMED')
execute function private.queue_service_rebook_confirmed();

revoke all on function command._service_rebook_brand(uuid,text,uuid),
  command.retention_rebook_service(jsonb),command.booking_request(jsonb,jsonb),private.queue_service_rebook_confirmed()
  from public,anon,authenticated,service_role,edge_command;
grant execute on function command.retention_rebook_service(jsonb),command.booking_request(jsonb,jsonb) to edge_command;
