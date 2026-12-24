create index confirmed_reservation_insights_idx on public.resource_reservations
using gist (resource_id extensions.gist_uuid_ops,period)
where reservation_status='ACTIVE' and reservation_kind in ('CONFIRMED_BOOKING','CONFIRMED_SESSION');

-- Aggregate only branch IDs explicitly visible to the caller. Both periods
-- reuse the same calculation and the current entitlement authority.
create function authz._brand_insights(p_days integer)
returns table (
  brand_id uuid, days integer, period_start timestamptz, period_end timestamptz,
  bookings_by_origin jsonb, confirmed bigint, completed bigint, cancelled bigint,
  no_show bigint, pending_requests bigint, returning_pct numeric,
  reserved_capacity_minutes numeric, available_capacity_minutes numeric, occupancy_pct numeric
)
language sql stable security definer set search_path='' as $$
  with bounds as (
    select now()-make_interval(days=>p_days) as start_at,now() as end_at
    where p_days in (30,90)
  ), accessible as (
    select b.id,b.brand_id,b.timezone,b.status,w.start_at,w.end_at
    from public.branches b cross join bounds w
    where authz.auth_brand_can(b.brand_id,b.id,'BOOKINGS_VIEW')
      and (p_days=30 or command._effective_entitlement_at(b.brand_id,w.end_at)->'limits'->>'insights_level'='EXTENDED_90D')
  ), recent_bookings as (
    select s.brand_id,s.booking_status,s.booking_origin,s.customer_relationship,
      s.scheduled_start_at>=b.start_at and s.scheduled_start_at<b.end_at as within_period
    from accessible b
    join public.service_bookings s on s.brand_id=b.brand_id and s.branch_id=b.id
      and ((s.scheduled_start_at>=b.start_at and s.scheduled_start_at<b.end_at) or s.booking_status='REQUESTED')
  ), booking_totals as (
    select s.brand_id,
      jsonb_build_object(
        'MARKETPLACE_DISCOVERY',count(*) filter (where within_period and booking_origin='MARKETPLACE_DISCOVERY'),
        'BRAND_SHARE_LINK',count(*) filter (where within_period and booking_origin='BRAND_SHARE_LINK'),
        'MANUAL_EXTERNAL',count(*) filter (where within_period and booking_origin='MANUAL_EXTERNAL'),
        'UNKNOWN',count(*) filter (where within_period and booking_origin='UNKNOWN')) as by_origin,
      count(*) filter (where within_period and booking_status='CONFIRMED') as confirmed,
      count(*) filter (where within_period and booking_status='COMPLETED') as completed,
      count(*) filter (where within_period and booking_status in ('CANCELLED_BY_CLIENT','CANCELLED_BY_BUSINESS')) as cancelled,
      count(*) filter (where within_period and booking_status='NO_SHOW') as no_show,
      count(*) filter (where booking_status='REQUESTED') as pending,
      round(100.0*count(*) filter (where within_period and booking_status='COMPLETED' and customer_relationship='RETURNING')
        /nullif(count(*) filter (where within_period and booking_status='COMPLETED' and customer_relationship in ('NEW','RETURNING')),0),2)
        as returning_pct
    from recent_bookings s group by s.brand_id
  ), open_capacity as (
    select b.brand_id,r.id,r.capacity_units,x.period
    from accessible b
    join public.resources r on r.branch_id=b.id and r.brand_id=b.brand_id and r.is_active
    cross join lateral (
      select coalesce(range_agg(
        case when hours.opens<hours.closes then tstzrange(hours.opens,hours.closes,'[)')*tstzrange(b.start_at,b.end_at,'[)') end
      ),'{}'::tstzmultirange) as on_duty
      from generate_series(0,(b.end_at at time zone b.timezone)::date-(b.start_at at time zone b.timezone)::date) d(offset_days)
      cross join lateral (
        select (b.start_at at time zone b.timezone)::date+d.offset_days as local_day
      ) date_row
      join public.branch_working_hours h on h.branch_id=b.id and h.weekday=extract(dow from date_row.local_day)
      cross join lateral (
        select (date_row.local_day+h.opens_at) at time zone b.timezone as opens,
          (date_row.local_day+h.closes_at) at time zone b.timezone as closes
      ) hours
    ) working
    cross join lateral (
      select coalesce(range_agg(tstzrange(t.start_at,t.end_at,'[)')),'{}'::tstzmultirange) as blocked
      from public.time_blocks t
      where t.branch_id=b.id and (t.resource_id is null or t.resource_id=r.id)
        and t.start_at<b.end_at and t.end_at>b.start_at
    ) closed
    cross join lateral unnest(working.on_duty-closed.blocked) x(period)
    where b.status='ACTIVE'
  ), capacity as (
    select c.brand_id,sum(c.capacity_units*extract(epoch from (upper(c.period)-lower(c.period)))/60) as available
    from open_capacity c group by c.brand_id
  ), occupied as (
    select c.brand_id,sum(r.units*extract(epoch from (upper(r.period*c.period)-lower(r.period*c.period)))/60) as reserved
    from open_capacity c
    join public.resource_reservations r on r.resource_id=c.id and r.brand_id=c.brand_id and r.period && c.period
      and r.reservation_status='ACTIVE' and r.reservation_kind in ('CONFIRMED_BOOKING','CONFIRMED_SESSION')
    group by c.brand_id
  )
  select allowed.brand_id,p_days,w.start_at,w.end_at,
    coalesce(b.by_origin,'{"MARKETPLACE_DISCOVERY":0,"BRAND_SHARE_LINK":0,"MANUAL_EXTERNAL":0,"UNKNOWN":0}'::jsonb),
    coalesce(b.confirmed,0),coalesce(b.completed,0),coalesce(b.cancelled,0),coalesce(b.no_show,0),coalesce(b.pending,0),
    b.returning_pct,round(coalesce(o.reserved,0),2),round(coalesce(c.available,0),2),
    round(100*coalesce(o.reserved,0)/nullif(c.available,0),2)
  from (select distinct a.brand_id from accessible a) allowed cross join bounds w
  left join booking_totals b on b.brand_id=allowed.brand_id
  left join capacity c on c.brand_id=allowed.brand_id
  left join occupied o on o.brand_id=allowed.brand_id;
$$;

revoke all on function authz._brand_insights(integer) from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._brand_insights(integer) to authenticated;
create view public.v_brand_insights_basic with (security_invoker=true) as select * from authz._brand_insights(30);
create view public.v_brand_insights_extended with (security_invoker=true) as select * from authz._brand_insights(90);
revoke all on public.v_brand_insights_basic,public.v_brand_insights_extended from public,anon,authenticated,service_role,edge_command;
grant select on public.v_brand_insights_basic,public.v_brand_insights_extended to authenticated;
