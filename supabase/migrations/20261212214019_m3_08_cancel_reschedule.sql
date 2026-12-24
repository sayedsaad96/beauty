-- A reschedule shifts the immutable itinerary and its original resource assignments.
-- M3-05 snapshots allocations, but not whether a resource rule was pinned, so
-- substituting another resource based on today's catalogue would be unsafe.
create function command._booking_move_fits(
  b public.service_bookings, target_start timestamptz, old_ids uuid[], checked_at timestamptz
) returns boolean language plpgsql stable set search_path = '' as $$
declare
  delta interval := target_start - b.scheduled_start_at;
  occupied_start timestamptz;
  occupied_end timestamptz;
  local_start timestamp;
  local_end timestamp;
  tz text;
begin
  if target_start is null or not isfinite(target_start) then return false; end if;
  select timezone into tz from public.branches
    where id = b.branch_id and brand_id = b.brand_id and status = 'ACTIVE';
  if tz is null or extract(second from (target_start at time zone tz)) <> 0
    or extract(minute from (target_start at time zone tz))::integer % 15 <> 0 then
    return false;
  end if;

  select least(min(i.start_at - make_interval(mins =>
                 coalesce((i.service_snapshot->>'prep_buffer_min')::integer, 0) +
                 coalesce((i.service_snapshot->>'travel_buffer_min')::integer, 0))),
               min(a.reserved_start_at)) + delta,
         greatest(max(i.end_at + make_interval(mins =>
                    coalesce((i.service_snapshot->>'cleanup_buffer_min')::integer, 0) +
                    coalesce((i.service_snapshot->>'travel_buffer_min')::integer, 0))),
                  max(a.reserved_end_at)) + delta
  into occupied_start, occupied_end
  from public.booking_items i left join public.booking_item_allocations a on a.booking_item_id = i.id
  where i.booking_id = b.id;
  if occupied_start is null or occupied_start < checked_at or occupied_end is null then return false; end if;

  local_start := occupied_start at time zone tz;
  local_end := occupied_end at time zone tz;
  if local_start::date <> local_end::date or not exists (
    select 1 from public.branch_working_hours h
    where h.branch_id = b.branch_id and h.weekday = extract(dow from local_start)::integer
      and local_start::time >= h.opens_at and local_end::time <= h.closes_at
      and (
        local_start - (occupied_start at time zone 'UTC') = local_end - (occupied_end at time zone 'UTC')
        or not exists (
          select 1 from generate_series(occupied_start, occupied_end, interval '1 minute') t
          where (t at time zone tz)::date <> local_start::date
            or (t at time zone tz)::time < h.opens_at or (t at time zone tz)::time > h.closes_at
        )
      )
  ) then return false; end if;

  if exists (
    select 1 from public.time_blocks t
    where t.brand_id = b.brand_id and t.branch_id = b.branch_id and t.resource_id is null
      and t.start_at < occupied_end and occupied_start < t.end_at
  ) or exists (
    select 1 from public.booking_item_allocations a join public.booking_items i on i.id = a.booking_item_id
    left join public.resources r on r.id = a.resource_id and r.brand_id = b.brand_id and r.branch_id = b.branch_id
    where i.booking_id = b.id and (r.id is null or not r.is_active or exists (
      select 1 from public.time_blocks t
      where t.brand_id = b.brand_id and t.branch_id = b.branch_id and t.resource_id = a.resource_id
        and t.start_at < a.reserved_end_at + delta and a.reserved_start_at + delta < t.end_at
    ))
  ) then return false; end if;

  -- Count the peak at each interval boundary across this itinerary and other bookings.
  return not exists (
    with wanted as materialized (
      select a.resource_id, a.units::bigint units,
        a.reserved_start_at + delta start_at, a.reserved_end_at + delta end_at
      from public.booking_item_allocations a join public.booking_items i on i.id = a.booking_item_id
      where i.booking_id = b.id
    ), active as (
      select r.resource_id, r.units::bigint units, r.start_at, r.end_at from public.resource_reservations r
      where r.reservation_status = 'ACTIVE'
        and (r.reservation_kind <> 'TEMP_HOLD' or r.hold_expires_at > checked_at)
        and not (r.id = any(old_ids) and r.source_type = 'BOOKING_ALLOCATION' and r.source_id = b.id)
        and exists (select 1 from wanted w where w.resource_id = r.resource_id
          and r.period && tstzrange(w.start_at, w.end_at, '[)'))
    ), edges as (
      select resource_id, start_at boundary, units demand, units requested from wanted
      union all select resource_id, end_at, -units, -units from wanted
      union all select resource_id, start_at, units, 0 from active
      union all select resource_id, end_at, -units, 0 from active
    ), peaks as (
      select resource_id, sum(sum(demand)) over (partition by resource_id order by boundary) demand,
        sum(sum(requested)) over (partition by resource_id order by boundary) requested
      from edges group by resource_id, boundary
    )
    select 1 from peaks p join public.resources r on r.id = p.resource_id
    where p.requested > 0 and p.demand > r.capacity_units
  );
end $$;

create function command._booking_move_alternatives(
  b public.service_bookings, proposed timestamptz, old_ids uuid[], checked_at timestamptz
) returns jsonb language plpgsql stable set search_path = '' as $$
declare
  tz text;
  slot_day date;
  slot_start timestamptz;
  slots jsonb := '[]';
begin
  select timezone into tz from public.branches where id = b.branch_id;
  slot_day := (proposed at time zone tz)::date;
  for slot_start in
    select g from generate_series((slot_day::timestamp at time zone tz) - interval '4 hours',
      ((slot_day + 1)::timestamp at time zone tz) + interval '4 hours', interval '15 minutes') g
    where (g at time zone tz)::date = slot_day and extract(minute from (g at time zone tz))::integer % 15 = 0
    order by g
  loop
    if slot_start <> proposed and slot_start <> b.scheduled_start_at
      and command._booking_move_fits(b, slot_start, old_ids, checked_at) then
      slots := slots || jsonb_build_array(jsonb_build_object(
        'start_at_utc', slot_start, 'end_at_utc', slot_start + (b.scheduled_end_at - b.scheduled_start_at)));
      exit when jsonb_array_length(slots) >= 5;
    end if;
  end loop;
  return slots;
end $$;
create function command._change_booking(req jsonb, p_scope text) returns jsonb
language plpgsql security definer set search_path = '' set timezone = 'UTC' as $$
declare
  actor uuid := command._require_authenticated_actor(p_scope);
  p jsonb := req->'payload';
  re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  rid uuid;
  idem uuid;
  target uuid;
  expected integer;
  ev numeric;
  fp text;
  result jsonb;
  b public.service_bookings%rowtype;
  pol public.policies%rowtype;
  dep public.booking_deposits%rowtype;
  actor_kind text;
  new_status text;
  consequence text;
  aid uuid;
  cutoff_value jsonb;
  cutoff_minutes numeric;
  cutoff_error text;
  old_ids uuid[];
  resources uuid[];
  requested timestamptz;
  checked_at timestamptz;
  delta interval;
  alloc jsonb;
  reserved jsonb;
  detail text;
begin
 if jsonb_typeof(req) is distinct from 'object' or not(req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']) or req-array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']<>'{}'::jsonb or req->>'command' is distinct from p_scope or coalesce(req->>'request_id','') !~* re or coalesce(req->>'idempotency_key','') !~* re or coalesce(req->>'aggregate_id','') !~* re or jsonb_typeof(req->'expected_version') is distinct from 'number' or jsonb_typeof(p) is distinct from 'object' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 ev:=(req->>'expected_version')::numeric; if ev<1 or ev>2147483647 or ev<>trunc(ev) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 if p_scope='booking.cancel' then
  if p-array['reason_code']<>'{}'::jsonb or (p ? 'reason_code' and (jsonb_typeof(p->'reason_code') is distinct from 'string' or coalesce(p->>'reason_code','') !~ '^[A-Z][A-Z0-9_]{0,79}$')) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CANCELLATION'); end if;
 elsif p_scope='booking.reschedule' then
  if not(p ? 'start_at_utc') or p-array['start_at_utc']<>'{}'::jsonb or jsonb_typeof(p->'start_at_utc') is distinct from 'string' or p->>'start_at_utc' !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|[+-]\d{2}:\d{2})$' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESCHEDULE'); end if;
  begin requested:=(p->>'start_at_utc')::timestamptz; if not isfinite(requested) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESCHEDULE'); end if; exception when data_exception then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESCHEDULE'); end;
 else perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; target:=(req->>'aggregate_id')::uuid; expected:=ev::integer;
 fp:=encode(sha256(convert_to(jsonb_build_object('aggregate_id',target,'expected_version',expected,'payload',p)::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,p_scope,idem,fp);
 perform 1 from public.profiles where user_id=actor for no key update; perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
 select * into b from public.service_bookings where id=target;
 if not found then perform public.raise_command_error('NOT_FOUND','BOOKING_NOT_FOUND'); end if;
 if b.client_user_id=actor then actor_kind:='CLIENT';
 else
  perform command._lock_media_authorization(actor,'BRAND',b.brand_id);
  if not command._catalog_can(actor,b.brand_id,b.branch_id,'BOOKINGS_MANAGE') then perform public.raise_command_error('FORBIDDEN_SCOPE','BOOKINGS_MANAGE_REQUIRED'); end if;
  actor_kind:='BRAND';
 end if;
 if result is not null then return result; end if;
 select * into strict b from public.service_bookings where id=target for update;
 if b.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
 select * into strict pol from public.policies where id=b.policy_id and version=b.policy_version and brand_id=b.brand_id;
 if p_scope='booking.cancel' then
  if b.booking_status not in ('REQUESTED','AWAITING_DEPOSIT','CONFIRMED') then perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_NOT_CANCELLABLE'); end if;
  if actor_kind='BRAND' and not(p ? 'reason_code') then perform public.raise_command_error('VALIDATION_ERROR','REASON_REQUIRED'); end if;
  if actor_kind = 'CLIENT' then
    if pol.cancellation_rules->'client_allowed' is distinct from 'true'::jsonb then
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'CANCELLATION_NOT_ALLOWED');
    end if;
    cutoff_value := coalesce(pol.cancellation_rules->'cutoff_minutes', '0'::jsonb);
    cutoff_error := 'CANCELLATION_CUTOFF_PASSED';
  end if;
 else
  if b.booking_status <> 'CONFIRMED' then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'BOOKING_NOT_CONFIRMED');
  end if;
  if requested = b.scheduled_start_at then
    perform public.raise_command_error('VALIDATION_ERROR', 'RESCHEDULE_TIME_UNCHANGED');
  end if;
  if actor_kind = 'CLIENT' then
    if b.requires_approval_snapshot or not (pol.reschedule_rules ? 'cutoff_minutes') then
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'RESCHEDULE_NOT_ALLOWED');
    end if;
    cutoff_value := pol.reschedule_rules->'cutoff_minutes';
    cutoff_error := 'RESCHEDULE_CUTOFF_PASSED';
  end if;
 end if;
 if actor_kind = 'CLIENT' then
  if jsonb_typeof(cutoff_value) = 'number' then
    cutoff_minutes := (cutoff_value #>> '{}')::numeric;
  end if;
  if cutoff_minutes is null or cutoff_minutes < 0 or cutoff_minutes <> trunc(cutoff_minutes) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_BOOKING_POLICY_CUTOFF');
  end if;
 end if;

 perform command._lock_reservation_source('BOOKING_ALLOCATION', b.id);
 resources := array(
   select r.resource_id from public.resource_reservations r
   where r.source_type = 'BOOKING_ALLOCATION' and r.source_id = b.id and r.reservation_status = 'ACTIVE'
   union
   select a.resource_id from public.booking_item_allocations a
   join public.booking_items i on i.id = a.booking_item_id
   where p_scope = 'booking.reschedule' and i.booking_id = b.id
   order by 1
 );
 perform command._lock_reservation_scope(resources);
 checked_at := clock_timestamp();
 if cutoff_minutes is not null
    and extract(epoch from b.scheduled_start_at - checked_at) / 60 <= cutoff_minutes then
  perform public.raise_command_error('ILLEGAL_TRANSITION', cutoff_error);
 end if;

 if p_scope='booking.cancel' then
  if b.booking_status='REQUESTED' and b.request_expires_at<=checked_at then
   perform command._expire_requested_booking(b.id,actor,rid);
   result:=jsonb_build_object('error',jsonb_build_object('code','ILLEGAL_TRANSITION','message_key','REQUEST_EXPIRED','retryable',false));
   perform command._idempotency_end(actor,p_scope,idem,result); return result;
  elsif b.booking_status='AWAITING_DEPOSIT' and b.deposit_hold_expires_at<=checked_at then
   -- This is an authoritative expiry check. Preserve the sweep version so a
   -- later manual receipt can be recorded against the prior version.
   perform command._expire_booking_deposit_hold(b,true);
   result:=jsonb_build_object('error',jsonb_build_object('code','HOLD_EXPIRED','message_key','HOLD_EXPIRED','retryable',false));
   perform command._idempotency_end(actor,p_scope,idem,result); return result;
  end if;
  select * into strict dep from public.booking_deposits where booking_id = b.id;
  new_status:=case when actor_kind='CLIENT' then 'CANCELLED_BY_CLIENT' else 'CANCELLED_BY_BUSINESS' end;
  consequence := case
    when dep.verified_at is null or dep.deposit_status in ('REFUND_PENDING','REFUNDED') then 'NONE'
    when pol.refund_rules #> array['on_cancellation', new_status] = 'true'::jsonb then 'REFUND_DUE'
    else 'DEPOSIT_RETAINED' end;
  perform command._release_reservations('BOOKING_ALLOCATION',b.id,'RELEASED');
  update public.service_bookings set booking_status=new_status,version=version+1 where id=b.id;
  insert into public.booking_events(booking_id,event_type,from_status,to_status,actor_user_id,actor_kind,reason_code,request_id) values(b.id,'BOOKING_CANCELLED',b.booking_status,new_status,actor,actor_kind,p->>'reason_code',rid);
  aid:=command._audit(rid,actor,'USER','BOOKING_CANCELLED','booking',b.id,p->>'reason_code',null,jsonb_build_object('state',b.booking_status,'version',b.version),jsonb_build_object('state',new_status,'version',b.version+1,'deposit_consequence',consequence));
  perform command._outbox('booking.cancelled','booking',b.id,jsonb_build_object('booking_id',b.id,'brand_id',b.brand_id,'status',new_status));
  result:=jsonb_build_object('request_id',rid,'entity_id',b.id,'state',new_status,'version',b.version+1,'next_action',jsonb_build_object('deposit_consequence',consequence)::text,'audit_event_id',aid);
 else
  old_ids := array(
    select a.resource_reservation_id from public.booking_item_allocations a
    join public.booking_items i on i.id = a.booking_item_id where i.booking_id = b.id order by a.id
  );
  if exists (
    select 1 from public.booking_item_allocations a
    join public.booking_items i on i.id = a.booking_item_id
    left join public.resource_reservations r on r.id = a.resource_reservation_id
      and r.resource_id = a.resource_id and r.brand_id = a.brand_id and r.branch_id = a.branch_id
      and r.source_type = 'BOOKING_ALLOCATION' and r.source_id = b.id
      and r.reservation_kind = 'CONFIRMED_BOOKING' and r.reservation_status = 'ACTIVE'
      and r.start_at = a.reserved_start_at and r.end_at = a.reserved_end_at and r.units = a.units
    where i.booking_id = b.id and r.id is null
  ) or cardinality(old_ids) <> (
    select count(distinct u.reservation_id) from unnest(old_ids) as u(reservation_id)
  ) or cardinality(old_ids) <> (
    select count(*) from public.resource_reservations r
    where r.source_type = 'BOOKING_ALLOCATION' and r.source_id = b.id and r.reservation_status = 'ACTIVE'
  ) then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'BOOKING_RESERVATION_INCONSISTENT');
  end if;
  if not command._booking_move_fits(b,requested,old_ids,checked_at) then
   result:=jsonb_build_object('error',jsonb_build_object('code','SLOT_UNAVAILABLE','message_key','SLOT_UNAVAILABLE','retryable',false),'next_action',jsonb_build_object('slots',command._booking_move_alternatives(b,requested,old_ids,clock_timestamp()))::text);
   perform command._idempotency_end(actor,p_scope,idem,result); return result;
  end if;
  delta:=requested-b.scheduled_start_at;
  select coalesce(jsonb_agg(jsonb_build_object('resource_id',a.resource_id,'units',a.units,'start_at',a.reserved_start_at+delta,'end_at',a.reserved_end_at+delta) order by a.id),'[]'::jsonb) into alloc from public.booking_item_allocations a join public.booking_items i on i.id=a.booking_item_id where i.booking_id=b.id;
  begin
   update public.resource_reservations set reservation_status='RELEASED' where id=any(old_ids) and source_type='BOOKING_ALLOCATION' and source_id=b.id and reservation_status='ACTIVE';
   if jsonb_array_length(alloc)>0 then reserved:=command._reserve_resources(alloc,'CONFIRMED_BOOKING',null,'BOOKING_ALLOCATION',b.id); end if;
   update public.booking_item_allocations a
   set reserved_start_at = a.reserved_start_at + delta, reserved_end_at = a.reserved_end_at + delta,
     resource_reservation_id = (r.entry->>'reservation_id')::uuid
   from unnest(old_ids) with ordinality o(reservation_id, pos)
   join jsonb_array_elements(reserved) with ordinality r(entry, pos) using (pos)
   where a.resource_reservation_id = o.reservation_id
     and exists (select 1 from public.booking_items i where i.id = a.booking_item_id and i.booking_id = b.id);
   update public.booking_items set start_at=start_at+delta,end_at=end_at+delta where booking_id=b.id;
   update public.service_bookings set scheduled_start_at=scheduled_start_at+delta,scheduled_end_at=scheduled_end_at+delta,version=version+1 where id=b.id;
  exception when sqlstate 'P0001' then
   get stacked diagnostics detail=pg_exception_detail;
   if detail<>'SLOT_UNAVAILABLE' then raise; end if;
   result:=jsonb_build_object('error',jsonb_build_object('code','SLOT_UNAVAILABLE','message_key','SLOT_UNAVAILABLE','retryable',false),'next_action',jsonb_build_object('slots',command._booking_move_alternatives(b,requested,old_ids,clock_timestamp()))::text);
   perform command._idempotency_end(actor,p_scope,idem,result); return result;
  end;
  insert into public.booking_events(booking_id,event_type,from_status,to_status,actor_user_id,actor_kind,request_id) values(b.id,'BOOKING_RESCHEDULED','CONFIRMED','CONFIRMED',actor,actor_kind,rid);
  aid:=command._audit(rid,actor,'USER','BOOKING_RESCHEDULED','booking',b.id,null,null,jsonb_build_object('start_at',b.scheduled_start_at,'version',b.version),jsonb_build_object('start_at',requested,'version',b.version+1));
  perform command._outbox('booking.rescheduled','booking',b.id,jsonb_build_object('booking_id',b.id,'brand_id',b.brand_id,'status','CONFIRMED'));
  result:=jsonb_build_object('request_id',rid,'entity_id',b.id,'state','CONFIRMED','version',b.version+1,'next_action',null,'audit_event_id',aid);
 end if;
 perform command._idempotency_end(actor,p_scope,idem,result); return result;
end $$;
create function command.booking_cancel(req jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._change_booking(req,'booking.cancel') $$;
create function command.booking_reschedule(req jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._change_booking(req,'booking.reschedule') $$;
revoke all on function command._booking_move_fits(public.service_bookings,timestamptz,uuid[],timestamptz),command._booking_move_alternatives(public.service_bookings,timestamptz,uuid[],timestamptz),command._change_booking(jsonb,text),command.booking_cancel(jsonb),command.booking_reschedule(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.booking_cancel(jsonb),command.booking_reschedule(jsonb) to edge_command;



