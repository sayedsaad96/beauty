create type public.location_mode as enum ('IN_BRANCH','CLIENT_HOME');
create type public.deposit_mode as enum ('NONE','FIXED','PERCENT');
create type public.hold_policy as enum ('NONE','HOLD_ON_DEPOSIT');
create table public.branches (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null references public.brands(id), name text not null, area_id uuid references public.areas(id), address_text text, timezone text not null default 'Africa/Cairo', is_primary boolean not null default false, status text not null default 'ACTIVE' check (status in ('ACTIVE','INACTIVE')), accepts_home_service boolean not null default false, version integer not null default 1 check (version > 0), unique(brand_id,id)
);
create table public.branch_working_hours (
 id uuid primary key default gen_random_uuid(), branch_id uuid not null references public.branches(id) on delete cascade, weekday integer not null check (weekday between 0 and 6), opens_at time not null, closes_at time not null, check (closes_at > opens_at)
);
create table public.time_blocks (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null, branch_id uuid not null, resource_id uuid, start_at timestamptz not null, end_at timestamptz not null, reason_code text not null check (reason_code in ('CLOSED','BREAK','HOLIDAY','OTHER')), note text, created_by uuid references auth.users(id), check (end_at > start_at), foreign key (brand_id,branch_id) references public.branches(brand_id,id)
);
create table public.coverage_zones (
 id uuid primary key default gen_random_uuid(), branch_id uuid not null references public.branches(id) on delete cascade, area_id uuid not null references public.areas(id), travel_fee_amount numeric(12,2) not null default 0 check (travel_fee_amount >= 0), travel_buffer_min integer not null default 0 check (travel_buffer_min >= 0), is_active boolean not null default true, unique(branch_id,area_id)
);
create table public.services (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null references public.brands(id), category_id uuid not null references public.service_categories(id), name text not null, description text, is_active boolean not null default true, version integer not null default 1 check (version > 0), unique(brand_id,id)
);
create table public.policies (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null references public.brands(id), version integer not null default 1 check (version > 0), cancellation_rules jsonb not null default '{}'::jsonb, reschedule_rules jsonb not null default '{}'::jsonb, refund_rules jsonb not null default '{}'::jsonb, deposit_instructions_text text, status text not null default 'ACTIVE' check (status in ('ACTIVE','RETIRED')), unique(id,version), unique(brand_id,id)
);
create table public.branch_services (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null, branch_id uuid not null, service_id uuid not null, price_amount numeric(12,2) not null check (price_amount >= 0), currency text not null default 'EGP', duration_min integer not null check (duration_min > 0), prep_buffer_min integer not null default 0 check (prep_buffer_min >= 0), cleanup_buffer_min integer not null default 0 check (cleanup_buffer_min >= 0), location_modes public.location_mode[] not null check (cardinality(location_modes) > 0 and array_position(location_modes,null) is null), requires_approval boolean not null default false, deposit_mode public.deposit_mode not null default 'NONE', deposit_value numeric(12,2) not null default 0 check (deposit_value >= 0), hold_policy public.hold_policy not null default 'NONE', max_quantity integer not null default 1 check (max_quantity > 0), policy_id uuid, is_active boolean not null default true, version integer not null default 1 check (version > 0), foreign key (brand_id,branch_id) references public.branches(brand_id,id), foreign key (brand_id,service_id) references public.services(brand_id,id), foreign key (brand_id,policy_id) references public.policies(brand_id,id), unique(branch_id,service_id), check (deposit_mode <> 'PERCENT' or deposit_value <= 100)
);
alter table public.branch_permissions add constraint branch_permissions_branch_fk foreign key (branch_id) references public.branches(id);
-- Both sides of an existing grant must stay in the same brand, including later changes.
create unique index brand_memberships_id_brand_key on public.brand_memberships(id,brand_id);
create function private.check_branch_permission_brand() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.branch_id is not null then
  perform 1 from public.brand_memberships m join public.branches b on b.brand_id=m.brand_id where m.id=new.membership_id and b.id=new.branch_id for share of m,b;
  if not found then raise exception 'branch permission brand mismatch' using errcode='23514'; end if;
 end if;
 return new;
end $$;
create trigger check_branch_permission_brand before insert or update on public.branch_permissions for each row execute function private.check_branch_permission_brand();
create function private.prevent_grant_brand_change() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.brand_id is distinct from old.brand_id and exists (select 1 from public.branch_permissions p where (tg_table_name='branches' and p.branch_id=old.id) or (tg_table_name='brand_memberships' and p.membership_id=old.id and p.branch_id is not null)) then raise exception 'cannot move a granted branch or membership' using errcode='23514'; end if; return new;
end $$;
create trigger branch_grant_brand before update of brand_id on public.branches for each row execute function private.prevent_grant_brand_change();
create trigger membership_grant_brand before update of brand_id on public.brand_memberships for each row execute function private.prevent_grant_brand_change();
revoke all on function private.check_branch_permission_brand(), private.prevent_grant_brand_change() from public, anon, authenticated, service_role, edge_command;
create function authz.auth_branch_read(p_brand uuid,p_branch uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists (select 1 from public.brand_memberships m where m.brand_id=p_brand and m.user_id=(select auth.uid()) and m.status='ACTIVE' and (select authz.auth_is_active()) and (m.member_role='OWNER' or exists (select 1 from public.branch_permissions p where p.membership_id=m.id and (p.branch_id is null or p.branch_id=p_branch))))
$$;
revoke all on function authz.auth_branch_read(uuid,uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function authz.auth_branch_read(uuid,uuid) to authenticated;
do $$ declare t text; begin foreach t in array array['branches','branch_working_hours','time_blocks','coverage_zones','services','policies','branch_services'] loop execute format('alter table public.%I enable row level security',t); execute format('revoke all on public.%I from public, anon, authenticated, service_role, edge_command',t); execute format('grant select on public.%I to authenticated',t); end loop; end $$;
create policy branch_read on public.branches for select to authenticated using (authz.auth_branch_read(brand_id,id));
create policy hours_read on public.branch_working_hours for select to authenticated using (exists(select 1 from public.branches b where b.id=branch_id and authz.auth_branch_read(b.brand_id,b.id)));
create policy block_read on public.time_blocks for select to authenticated using (authz.auth_branch_read(brand_id,branch_id));
create policy coverage_read on public.coverage_zones for select to authenticated using (exists(select 1 from public.branches b where b.id=branch_id and authz.auth_branch_read(b.brand_id,b.id)));
create policy service_read on public.services for select to authenticated using (authz.auth_branch_read(brand_id,null) or exists(select 1 from public.branch_services bs where bs.service_id=services.id and authz.auth_branch_read(bs.brand_id,bs.branch_id)));
create policy policy_read on public.policies for select to authenticated using (authz.auth_branch_read(brand_id,null) or exists(select 1 from public.branch_services bs where bs.policy_id=policies.id and authz.auth_branch_read(bs.brand_id,bs.branch_id)));
create policy branch_service_read on public.branch_services for select to authenticated using (authz.auth_branch_read(brand_id,branch_id));
alter table public.branch_services add constraint branch_services_scope_key unique(brand_id,branch_id,id);
create table public.public_policy_projection (id uuid primary key, brand_id uuid not null, version integer not null, cancellation_rules jsonb not null, reschedule_rules jsonb not null, refund_rules jsonb not null, deposit_instructions_text text);
create table public.public_branch_projection (id uuid primary key, brand_id uuid not null, name text not null, area_id uuid, address_text text, timezone text not null, is_primary boolean not null, accepts_home_service boolean not null);
create table public.public_hours_projection (id uuid primary key, branch_id uuid not null, weekday integer not null, opens_at time not null, closes_at time not null);
create table public.public_coverage_projection (id uuid primary key, branch_id uuid not null, area_id uuid not null, travel_fee_amount numeric(12,2) not null, travel_buffer_min integer not null);
create table public.public_service_projection (id uuid primary key, brand_id uuid not null, branch_id uuid not null, service_id uuid not null, category_id uuid not null, name text not null, description text, price_amount numeric(12,2) not null, currency text not null, duration_min integer not null, location_modes public.location_mode[] not null, requires_approval boolean not null, deposit_mode public.deposit_mode not null, deposit_value numeric(12,2) not null, hold_policy public.hold_policy not null, max_quantity integer not null, policy_id uuid);
do $$ declare t text; begin foreach t in array array['public_policy_projection','public_branch_projection','public_hours_projection','public_coverage_projection','public_service_projection'] loop execute format('alter table public.%I enable row level security',t); execute format('revoke all on public.%I from public, anon, authenticated, service_role, edge_command',t); execute format('grant select on public.%I to anon, authenticated',t); execute format('create policy projection_read on public.%I for select to anon, authenticated using (true)',t); end loop; end $$;
create view public.v_public_policies with (security_invoker=true) as select * from public.public_policy_projection;
create view public.v_public_branches with (security_invoker=true) as select * from public.public_branch_projection;
create view public.v_public_hours with (security_invoker=true) as select * from public.public_hours_projection;
create view public.v_public_coverage with (security_invoker=true) as select * from public.public_coverage_projection;
create view public.v_public_services with (security_invoker=true) as select * from public.public_service_projection;
revoke all on public.v_public_policies, public.v_public_branches, public.v_public_hours, public.v_public_coverage, public.v_public_services from public,anon,authenticated,service_role,edge_command;
grant select on public.v_public_policies, public.v_public_branches, public.v_public_hours, public.v_public_coverage, public.v_public_services to anon,authenticated;
-- Serialize source changes before mutation so rebuilding the projections cannot lose a concurrent update.
create function private.lock_catalog_projection() returns trigger language plpgsql security definer set search_path='' as $$ begin perform pg_catalog.pg_advisory_xact_lock(73024002); return null; end $$;
create function private.refresh_catalog_brand(p_brand uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 delete from public.public_policy_projection where brand_id=p_brand;
 delete from public.public_service_projection where brand_id=p_brand;
 delete from public.public_hours_projection where branch_id in (select id from public.public_branch_projection where brand_id=p_brand);
 delete from public.public_coverage_projection where branch_id in (select id from public.public_branch_projection where brand_id=p_brand);
 delete from public.public_branch_projection where brand_id=p_brand;
 insert into public.public_policy_projection select p.id,p.brand_id,p.version,p.cancellation_rules,p.reschedule_rules,p.refund_rules,p.deposit_instructions_text from public.policies p join public.brands br on br.id=p.brand_id where p.brand_id=p_brand and p.status='ACTIVE' and br.brand_status='PUBLISHED';
 insert into public.public_branch_projection select b.id,b.brand_id,b.name,b.area_id,b.address_text,b.timezone,b.is_primary,b.accepts_home_service from public.branches b join public.brands br on br.id=b.brand_id where b.brand_id=p_brand and b.status='ACTIVE' and br.brand_status='PUBLISHED';
 insert into public.public_hours_projection select h.id,h.branch_id,h.weekday,h.opens_at,h.closes_at from public.branch_working_hours h join public.public_branch_projection b on b.id=h.branch_id where b.brand_id=p_brand;
 insert into public.public_coverage_projection select c.id,c.branch_id,c.area_id,c.travel_fee_amount,c.travel_buffer_min from public.coverage_zones c join public.public_branch_projection b on b.id=c.branch_id where b.brand_id=p_brand and b.accepts_home_service and c.is_active;
 insert into public.public_service_projection select bs.id,bs.brand_id,bs.branch_id,bs.service_id,s.category_id,s.name,s.description,bs.price_amount,bs.currency,bs.duration_min,bs.location_modes,bs.requires_approval,bs.deposit_mode,bs.deposit_value,bs.hold_policy,bs.max_quantity,bs.policy_id from public.branch_services bs join public.public_branch_projection b on b.id=bs.branch_id join public.services s on s.id=bs.service_id join public.service_categories c on c.id=s.category_id where bs.brand_id=p_brand and bs.is_active and s.is_active and c.is_active;
end $$;
create function private.refresh_catalog_projection() returns trigger language plpgsql security definer set search_path='' as $$
declare old_row jsonb; new_row jsonb; brand uuid;
begin
 if tg_op <> 'INSERT' then old_row := to_jsonb(old); end if;
 if tg_op <> 'DELETE' then new_row := to_jsonb(new); end if;
 if tg_table_name='service_categories' then
  for brand in select distinct s.brand_id from public.services s where s.category_id in ((old_row->>'id')::uuid,(new_row->>'id')::uuid) loop
   perform private.refresh_catalog_brand(brand);
  end loop;
 elsif tg_table_name in ('branch_working_hours','coverage_zones') then
  for brand in select distinct b.brand_id from public.branches b where b.id in ((old_row->>'branch_id')::uuid,(new_row->>'branch_id')::uuid) loop
   perform private.refresh_catalog_brand(brand);
  end loop;
 else
  for brand in select distinct v.id from (values
   (case when tg_table_name='brands' then (old_row->>'id')::uuid else (old_row->>'brand_id')::uuid end),
   (case when tg_table_name='brands' then (new_row->>'id')::uuid else (new_row->>'brand_id')::uuid end)) v(id) where v.id is not null loop
   perform private.refresh_catalog_brand(brand);
  end loop;
 end if;
 return null;
end $$;
revoke all on function private.lock_catalog_projection(), private.refresh_catalog_brand(uuid), private.refresh_catalog_projection() from public,anon,authenticated,service_role,edge_command;
do $$ declare t text; begin foreach t in array array['brands','branches','branch_working_hours','coverage_zones','services','branch_services','policies','service_categories'] loop execute format('create trigger catalog_lock before insert or update or delete on public.%I for each statement execute function private.lock_catalog_projection()',t); execute format('create trigger catalog_refresh after insert or update or delete on public.%I for each row execute function private.refresh_catalog_projection()',t); end loop; end $$;
-- The guard becomes effective as soon as service_bookings is created.
create function private.guard_referenced_policy() returns trigger language plpgsql security definer set search_path='' as $$
declare used boolean;
begin
 if pg_catalog.to_regclass('public.service_bookings') is not null then
  execute 'select exists(select 1 from public.service_bookings where policy_id=$1 and policy_version=$2)' into used using old.id,old.version;
 end if;
 if used then raise exception 'referenced policy version is immutable' using errcode='23514'; end if;
 if tg_op='DELETE' then return old; end if; return new;
end $$;
revoke all on function private.guard_referenced_policy() from public,anon,authenticated,service_role,edge_command;
create trigger policy_immutable before update or delete on public.policies for each row execute function private.guard_referenced_policy();




