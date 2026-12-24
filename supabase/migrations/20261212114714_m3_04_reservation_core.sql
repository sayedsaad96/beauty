create index active_resource_reservation_period_idx on public.resource_reservations
using gist (resource_id extensions.gist_uuid_ops, period)
where reservation_status = 'ACTIVE';

-- Booking and collaboration commands share this lock order. For a reschedule,
-- lock the source and the union of old/new resources before releasing anything.
create function command._lock_reservation_source(p_source_type text, p_source_id uuid)
returns void language plpgsql set search_path = '' as $$
begin
  if p_source_id is null or p_source_type is null
    or p_source_type not in ('BOOKING_ALLOCATION', 'SESSION_REQUIREMENT') then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RESERVATION_SOURCE');
  end if;
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('reservation:' || p_source_type || ':' || p_source_id::text, 0)
  );
end $$;

create function command._lock_reservation_resources(p_resource_ids uuid[])
returns void language sql set search_path = '' as $$
  select r.id from public.resources r
  where r.id = any(p_resource_ids)
  order by r.id for update;
$$;

create function command._lock_reservation_scope(p_resource_ids uuid[])
returns void language plpgsql set search_path = '' as $$
begin
  -- Catalog mutations take the branch lock before locking its resources.
  perform b.id from public.branches b where exists (
    select 1 from public.resources r
    where r.id=any(p_resource_ids) and r.brand_id=b.brand_id and r.branch_id=b.id
  ) order by b.id for share;
  perform command._lock_reservation_resources(p_resource_ids);
end $$;

create function command._expire_stale_holds(p_resource_ids uuid[])
returns integer language plpgsql set search_path = '' as $$
declare
  affected integer;
  locked_at timestamptz;
begin
  perform command._lock_reservation_resources(p_resource_ids);
  locked_at := clock_timestamp();
  update public.resource_reservations
  set reservation_status = 'EXPIRED'
  where resource_id = any(p_resource_ids) and reservation_kind = 'TEMP_HOLD'
    and reservation_status = 'ACTIVE' and hold_expires_at <= locked_at;
  get diagnostics affected = row_count;
  return affected;
end $$;

-- Allocations use the actual occupied intervals, including any booking buffers.
-- Returned IDs follow input order even though writes are ordered by resource.
create function command._reserve_resources(
  p_allocations jsonb, p_kind public.reservation_kind, p_hold_expires_at timestamptz,
  p_source_type text, p_source_id uuid
) returns jsonb language plpgsql set search_path = '' as $$
declare
  resource_ids uuid[];
  resource_count integer;
  branch_count integer;
  locked_at timestamptz;
  result jsonb;
begin
  if jsonb_typeof(p_allocations) is distinct from 'array' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RESERVATION_ALLOCATIONS');
  end if;
  if jsonb_array_length(p_allocations) not between 1 and 256 or exists (
    select 1 from jsonb_array_elements(p_allocations) a(item)
    where jsonb_typeof(item) is distinct from 'object'
      or not (item ?& array['resource_id','units','start_at','end_at'])
      or item - array['resource_id','units','start_at','end_at'] <> '{}'::jsonb
      or jsonb_typeof(item->'resource_id') is distinct from 'string'
      or jsonb_typeof(item->'units') is distinct from 'number'
      or jsonb_typeof(item->'start_at') is distinct from 'string'
      or jsonb_typeof(item->'end_at') is distinct from 'string'
  ) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RESERVATION_ALLOCATIONS');
  end if;
  if p_kind is null or (p_kind = 'TEMP_HOLD') <> (p_hold_expires_at is not null)
    or (p_kind = 'CONFIRMED_BOOKING' and p_source_type is distinct from 'BOOKING_ALLOCATION')
    or (p_kind = 'CONFIRMED_SESSION' and p_source_type is distinct from 'SESSION_REQUIREMENT') then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RESERVATION_KIND');
  end if;
  begin
    if exists (
      select 1 from jsonb_to_recordset(p_allocations) as a(resource_id uuid, units numeric, start_at timestamptz, end_at timestamptz)
      where a.resource_id is null or a.units not between 1 and 2147483647 or a.units <> trunc(a.units)
        or not isfinite(a.start_at) or not isfinite(a.end_at) or a.start_at >= a.end_at
    ) then
      perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RESERVATION_ALLOCATIONS');
    end if;
    select array_agg(distinct a.resource_id) into resource_ids
    from jsonb_to_recordset(p_allocations) as a(resource_id uuid);
  exception when data_exception then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RESERVATION_ALLOCATIONS');
  end;

  perform command._lock_reservation_source(p_source_type, p_source_id);
  perform command._lock_reservation_scope(resource_ids);
  locked_at := clock_timestamp();
  if p_kind = 'TEMP_HOLD' and (not isfinite(p_hold_expires_at) or p_hold_expires_at <= locked_at) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_HOLD_EXPIRY');
  end if;
  select count(*), count(distinct (r.brand_id, r.branch_id)) into resource_count, branch_count
  from public.resources r join public.branches b on b.id = r.branch_id and b.brand_id = r.brand_id
  where r.id = any(resource_ids) and r.is_active and b.status = 'ACTIVE';
  if resource_count <> cardinality(resource_ids) or branch_count <> 1 then
    perform public.raise_command_error('SLOT_UNAVAILABLE', 'RESOURCE_UNAVAILABLE');
  end if;
  perform command._expire_stale_holds(resource_ids);
  if exists (
    select 1 from public.resource_reservations r where r.source_type = p_source_type and r.source_id = p_source_id
      and r.reservation_status = 'ACTIVE'
      and (r.reservation_kind <> 'TEMP_HOLD' or r.hold_expires_at > locked_at)
  ) then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'SOURCE_ALREADY_RESERVED');
  end if;
  if exists (
    select 1
    from jsonb_to_recordset(p_allocations) as a(resource_id uuid, start_at timestamptz, end_at timestamptz)
    join public.resources r on r.id = a.resource_id
    join public.time_blocks t on t.brand_id = r.brand_id and t.branch_id = r.branch_id
      and (t.resource_id is null or t.resource_id = r.id)
      and t.start_at < a.end_at and a.start_at < t.end_at
  ) then
    perform public.raise_command_error('SLOT_UNAVAILABLE', 'RESOURCE_TIME_BLOCKED');
  end if;

  if exists (
    with wanted as materialized (
      select resource_id, units::bigint as units, start_at, end_at,
        tstzrange(start_at, end_at, '[)') as period
      from jsonb_to_recordset(p_allocations) as a(resource_id uuid, units numeric, start_at timestamptz, end_at timestamptz)
    ), active as (
      select r.resource_id, r.units::bigint as units, r.start_at, r.end_at
      from public.resource_reservations r
      where r.reservation_status = 'ACTIVE'
        and (r.reservation_kind <> 'TEMP_HOLD' or r.hold_expires_at > locked_at)
        and exists (select 1 from wanted w where w.resource_id = r.resource_id and w.period && r.period)
    ), edges as (
      select resource_id, start_at as boundary, units as demand, units as requested from wanted
      union all select resource_id, end_at, -units, -units from wanted
      union all select resource_id, start_at, units, 0 from active
      union all select resource_id, end_at, -units, 0 from active
    ), peaks as (
      select resource_id,
        sum(sum(demand)) over (partition by resource_id order by boundary) as demand,
        sum(sum(requested)) over (partition by resource_id order by boundary) as requested
      from edges group by resource_id, boundary
    )
    select 1 from peaks p join public.resources r on r.id = p.resource_id
    where p.requested > 0 and p.demand > r.capacity_units
  ) then
    perform public.raise_command_error('SLOT_UNAVAILABLE', 'RESOURCE_CAPACITY_EXCEEDED');
  end if;

  with requested as materialized (
    select gen_random_uuid() as id, a.ordinality, (item->>'resource_id')::uuid as resource_id,
      ((item->>'units')::numeric)::integer as units, (item->>'start_at')::timestamptz as start_at,
      (item->>'end_at')::timestamptz as end_at
    from jsonb_array_elements(p_allocations) with ordinality as a(item, ordinality)
  ), inserted as (
    insert into public.resource_reservations (
      id, resource_id, brand_id, branch_id, units, start_at, end_at, is_exclusive,
      reservation_kind, hold_expires_at, source_type, source_id
    )
    select a.id, r.id, r.brand_id, r.branch_id, a.units, a.start_at, a.end_at, r.capacity_units = 1,
      p_kind, p_hold_expires_at, p_source_type, p_source_id
    from requested a join public.resources r on r.id = a.resource_id
    order by r.id, a.ordinality
    returning id
  )
  select jsonb_agg(jsonb_build_object('reservation_id', a.id, 'resource_id', a.resource_id) order by a.ordinality)
  into result from requested a join inserted i on i.id = a.id;
  return result;
exception when exclusion_violation then
  perform public.raise_command_error('SLOT_UNAVAILABLE', 'RESOURCE_CAPACITY_EXCEEDED');
end $$;

create function command._release_reservations(
  p_source_type text, p_source_id uuid, p_to_status public.reservation_status
) returns integer language plpgsql set search_path = '' as $$
declare
  resource_ids uuid[];
  affected integer;
begin
  if p_to_status is null or p_to_status not in ('RELEASED', 'EXPIRED') then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_RELEASE_STATUS');
  end if;
  perform command._lock_reservation_source(p_source_type, p_source_id);
  select array_agg(distinct resource_id) into resource_ids from public.resource_reservations
  where source_type = p_source_type and source_id = p_source_id and reservation_status = 'ACTIVE';
  perform command._lock_reservation_resources(resource_ids);
  update public.resource_reservations set reservation_status = p_to_status
  where source_type = p_source_type and source_id = p_source_id and reservation_status = 'ACTIVE'
    and (p_to_status = 'RELEASED' or (reservation_kind = 'TEMP_HOLD' and hold_expires_at <= clock_timestamp()));
  get diagnostics affected = row_count;
  return affected;
end $$;

-- Expiry returns a domain outcome so a late manual deposit can commit its audit
-- and expiry together. A failed conversion (e.g. a new block) rolls back the swap.
create function command._consume_hold(p_source_type text, p_source_id uuid)
returns jsonb language plpgsql set search_path = '' as $$
declare
  resource_ids uuid[];
  held_ids uuid[];
  allocations jsonb;
  reservations jsonb;
  result jsonb;
  locked_at timestamptz;
begin
  perform command._lock_reservation_source(p_source_type, p_source_id);
  select array_agg(distinct resource_id) into resource_ids from public.resource_reservations
  where source_type = p_source_type and source_id = p_source_id and reservation_kind = 'TEMP_HOLD'
    and reservation_status = 'ACTIVE';
  perform command._lock_reservation_scope(resource_ids);
  locked_at := clock_timestamp();
  if exists (
    select 1 from public.resource_reservations
    where source_type = p_source_type and source_id = p_source_id and reservation_kind = 'TEMP_HOLD'
      and reservation_status = 'ACTIVE' and hold_expires_at <= locked_at
  ) then
    update public.resource_reservations set reservation_status = 'EXPIRED'
    where source_type = p_source_type and source_id = p_source_id and reservation_kind = 'TEMP_HOLD'
      and reservation_status = 'ACTIVE';
    return jsonb_build_object('state', 'HOLD_EXPIRED', 'reservations', '[]'::jsonb);
  end if;
  select array_agg(id order by id), jsonb_agg(jsonb_build_object(
    'resource_id', resource_id, 'start_at', start_at, 'end_at', end_at, 'units', units
  ) order by id) into held_ids, allocations
  from public.resource_reservations
  where source_type = p_source_type and source_id = p_source_id and reservation_kind = 'TEMP_HOLD'
    and reservation_status = 'ACTIVE';
  if held_ids is null then
    if exists (
      select 1 from public.resource_reservations
      where source_type = p_source_type and source_id = p_source_id and reservation_kind = 'TEMP_HOLD'
        and reservation_status = 'EXPIRED'
    ) then
      return jsonb_build_object('state', 'HOLD_EXPIRED', 'reservations', '[]'::jsonb);
    end if;
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'NO_ACTIVE_HOLD');
  end if;
  update public.resource_reservations set reservation_status = 'CONSUMED' where id = any(held_ids);
  reservations := command._reserve_resources(allocations,
    case p_source_type when 'BOOKING_ALLOCATION' then 'CONFIRMED_BOOKING'::public.reservation_kind
      else 'CONFIRMED_SESSION'::public.reservation_kind end, null, p_source_type, p_source_id);
  select jsonb_agg(entry || jsonb_build_object('previous_reservation_id', held_ids[ordinality]) order by ordinality)
  into result from jsonb_array_elements(reservations) with ordinality as r(entry, ordinality);
  return jsonb_build_object('state', 'CONSUMED', 'reservations', result);
end $$;

revoke all on function command._lock_reservation_source(text,uuid), command._lock_reservation_resources(uuid[]),
  command._lock_reservation_scope(uuid[]),
  command._expire_stale_holds(uuid[]), command._reserve_resources(jsonb,public.reservation_kind,timestamptz,text,uuid),
  command._release_reservations(text,uuid,public.reservation_status), command._consume_hold(text,uuid)
from public, anon, authenticated, service_role, edge_command;
