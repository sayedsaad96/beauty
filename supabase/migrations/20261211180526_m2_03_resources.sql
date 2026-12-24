create type public.resource_type as enum ('PERSON','ROOM','CHAIR','STUDIO','STATION','AGGREGATE');
create type public.reservation_kind as enum ('TEMP_HOLD','CONFIRMED_BOOKING','CONFIRMED_SESSION');
create type public.reservation_status as enum ('ACTIVE','RELEASED','EXPIRED','CONSUMED');

create table public.resources (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null,
  branch_id uuid not null,
  resource_type public.resource_type not null,
  name text not null check (length(trim(name)) > 0),
  capacity_units integer not null default 1 check (capacity_units >= 1),
  linked_user_id uuid references auth.users(id),
  is_active boolean not null default true,
  version integer not null default 1 check (version >= 1),
  unique (brand_id, branch_id, id),
  unique (brand_id, branch_id, id, resource_type),
  foreign key (brand_id, branch_id) references public.branches(brand_id, id)
);
alter table public.time_blocks add constraint time_blocks_resource_scope_fk foreign key (brand_id, branch_id, resource_id) references public.resources(brand_id, branch_id, id);
create table public.resource_capacity_rules (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null,
  branch_id uuid not null,
  branch_service_id uuid not null,
  resource_type public.resource_type not null,
  resource_id uuid,
  units_per_quantity integer not null check (units_per_quantity >= 1),
  is_required boolean not null default true,
  foreign key (brand_id, branch_id, branch_service_id) references public.branch_services(brand_id, branch_id, id),
  foreign key (brand_id, branch_id, resource_id, resource_type) references public.resources(brand_id, branch_id, id, resource_type)
);
create table public.resource_reservations (
  id uuid primary key default gen_random_uuid(),
  resource_id uuid not null,
  brand_id uuid not null,
  branch_id uuid not null,
  units integer not null check (units >= 1),
  start_at timestamptz not null,
  end_at timestamptz not null check (end_at > start_at),
  period tstzrange generated always as (tstzrange(start_at, end_at, '[)')) stored,
  exclusive_from timestamptz,
  exclusive_period tstzrange generated always as (
    tstzrange(least(end_at, greatest(start_at, exclusive_from)), end_at, '[)')
  ) stored,
  is_exclusive boolean not null,
  reservation_kind public.reservation_kind not null,
  reservation_status public.reservation_status not null default 'ACTIVE',
  hold_expires_at timestamptz,
  source_type text not null check (source_type in ('BOOKING_ALLOCATION','SESSION_REQUIREMENT')),
  source_id uuid not null,
  check ((reservation_kind = 'TEMP_HOLD') = (hold_expires_at is not null)),
  foreign key (brand_id, branch_id, resource_id) references public.resources(brand_id, branch_id, id),
  exclude using gist (resource_id extensions.gist_uuid_ops with =, exclusive_period with &&)
    where (is_exclusive and reservation_status = 'ACTIVE')
);
create index resource_reservations_source_idx on public.resource_reservations(source_type, source_id);

-- Writers serialize on the resource. Stale holds must be removed before the
-- exclusion constraint evaluates a new active interval.
create function private._reservation_prepare() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_capacity integer;
begin
  if tg_op = 'UPDATE' and new.reservation_status <> 'ACTIVE' then return new; end if;
  select capacity_units into strict v_capacity from public.resources where id = new.resource_id for update;
  update public.resource_reservations set reservation_status = 'EXPIRED'
    where resource_id = new.resource_id and reservation_kind = 'TEMP_HOLD'
      and reservation_status = 'ACTIVE' and hold_expires_at <= now()
      and id <> new.id;
  if new.reservation_status = 'ACTIVE' and new.units > v_capacity then
    raise exception 'reservation units exceed resource capacity' using errcode = '23514';
  end if;
  new.is_exclusive := v_capacity = 1;
  -- When an in-progress reservation becomes exclusive, enforce exclusivity
  -- from the capacity change forward and preserve its original booking period.
  if tg_op = 'INSERT' or new.resource_id is distinct from old.resource_id or not new.is_exclusive then
    new.exclusive_from := null;
  elsif not old.is_exclusive and old.reservation_status = 'ACTIVE' then
    new.exclusive_from := now();
  else
    new.exclusive_from := old.exclusive_from;
  end if;
  return new;
end $$;
create trigger reservation_prepare before insert or update on public.resource_reservations
for each row execute function private._reservation_prepare();

create function private._resource_capacity_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.capacity_units = old.capacity_units then return new; end if;
  update public.resource_reservations set reservation_status = 'EXPIRED'
    where resource_id = old.id and reservation_kind = 'TEMP_HOLD'
      and reservation_status = 'ACTIVE' and hold_expires_at <= now();
  if exists (
    select 1 from (
      select boundary, sum(sum(delta)) over (order by boundary) as demand
      from (
        select greatest(start_at, now()) as boundary, units::bigint as delta
        from public.resource_reservations where resource_id = old.id and reservation_status = 'ACTIVE' and end_at > now()
        union all
        select end_at, -units::bigint
        from public.resource_reservations where resource_id = old.id and reservation_status = 'ACTIVE' and end_at > now()
      ) events group by boundary
    ) segments where demand > new.capacity_units
  ) then raise exception 'resource capacity exceeded' using errcode = '23514'; end if;
  -- Avoid the prepare trigger reading OLD capacity while this row is updating.
  return new;
end $$;
create trigger resource_capacity_check before update of capacity_units on public.resources
for each row execute function private._resource_capacity_change();
create function private._resource_capacity_sync() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.capacity_units <> old.capacity_units then
    update public.resource_reservations set is_exclusive = (new.capacity_units = 1)
      where resource_id = new.id and reservation_status = 'ACTIVE' and end_at > now();
  end if;
  return new;
end $$;
create trigger resource_capacity_sync after update of capacity_units on public.resources
for each row execute function private._resource_capacity_sync();

alter table public.resources enable row level security;
alter table public.resource_capacity_rules enable row level security;
alter table public.resource_reservations enable row level security;
revoke all on public.resources, public.resource_capacity_rules, public.resource_reservations from public, anon, authenticated, service_role, edge_command;
revoke all on function private._reservation_prepare(), private._resource_capacity_change(), private._resource_capacity_sync() from public, anon, authenticated, service_role, edge_command;
-- A narrow, branch-authorized projection keeps raw reservations ungranted.
create function authz._brand_calendar_reservations()
returns table (id uuid, resource_id uuid, brand_id uuid, branch_id uuid, units integer,
  start_at timestamptz, end_at timestamptz, reservation_kind public.reservation_kind,
  reservation_status public.reservation_status, source_type text, source_id uuid)
language sql stable security definer set search_path = '' as $$
  select r.id, r.resource_id, r.brand_id, r.branch_id, r.units, r.start_at, r.end_at,
    r.reservation_kind, r.reservation_status, r.source_type, r.source_id
  from public.resource_reservations r
  where authz.auth_branch_read(r.brand_id, r.branch_id);
$$;
revoke all on function authz._brand_calendar_reservations() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._brand_calendar_reservations() to authenticated;
create view public.v_brand_calendar_reservations with (security_invoker = true) as
  select * from authz._brand_calendar_reservations();
revoke all on public.v_brand_calendar_reservations from public, anon, authenticated, service_role, edge_command;
grant select on public.v_brand_calendar_reservations to authenticated;

grant select on public.resources, public.resource_capacity_rules to authenticated;
create policy resources_member_read on public.resources for select to authenticated using (authz.auth_branch_read(brand_id,branch_id));
create policy resource_rules_member_read on public.resource_capacity_rules for select to authenticated using (authz.auth_branch_read(brand_id,branch_id));


