-- All planner functions are private to command execution. Availability is advisory:
-- booking.request must plan again and reserve under locks before accepting a slot.
create function command._preview_fits(p_resource uuid,p_units integer,p_start timestamptz,p_end timestamptz,p_allocations jsonb,p_now timestamptz)
returns boolean language sql stable set search_path='' as $$
 with demand as (
  select p_start as a,p_end as b,p_units::bigint as units,true as requested
  union all select (x->>'start_at')::timestamptz,(x->>'end_at')::timestamptz,(x->>'units')::bigint,true from jsonb_array_elements(p_allocations) x where (x->>'resource_id')::uuid=p_resource and (x->>'start_at')::timestamptz<p_end and p_start<(x->>'end_at')::timestamptz
  union all select r.start_at,r.end_at,r.units::bigint,false from public.resource_reservations r where r.resource_id=p_resource and r.period && tstzrange(p_start,p_end,'[)') and r.reservation_status='ACTIVE' and (r.reservation_kind<>'TEMP_HOLD' or r.hold_expires_at>p_now)
 ), edges as (select a as t,units as delta,case when requested then units else 0 end as wanted from demand union all select b,-units,case when requested then -units else 0 end from demand),
 peaks as (select sum(sum(delta)) over(order by t) n,sum(sum(wanted)) over(order by t) w from edges group by t)
 select not exists(select 1 from peaks where w>0 and n>(select capacity_units from public.resources where id=p_resource))
 and not exists(select 1 from public.time_blocks b join public.resources r on r.id=p_resource where b.brand_id=r.brand_id and b.branch_id=r.branch_id and (b.resource_id is null or b.resource_id=r.id) and b.start_at<p_end and p_start<b.end_at)
$$;
-- Backtracking is needed: choosing the first eligible resource greedily can hide
-- a valid itinerary when a later requirement pins that resource.
create function command._preview_assign(p_branch uuid,p_demands jsonb,p_index integer,p_allocations jsonb,p_now timestamptz)
returns jsonb language plpgsql stable set search_path='' as $$
declare d jsonb; candidate uuid; allocations jsonb:=p_allocations; depth integer:=p_index; n integer:=jsonb_array_length(p_demands); cursors uuid[]:=array_fill(null::uuid,array[greatest(n,1)]); attempts integer:=0;
begin
 -- Iterative depth-first search shares one real candidate-attempt budget across
 -- the whole search tree, while keeping the selected resource at each depth.
 loop
  if depth>=n then return allocations; end if;
  d:=p_demands->depth;
  select id into candidate from public.resources
   where branch_id=p_branch and is_active and resource_type=(d->>'resource_type')::public.resource_type
     and (d->>'resource_id' is null or id=(d->>'resource_id')::uuid)
     and (cursors[depth+1] is null or id>cursors[depth+1]) order by id limit 1;
  if candidate is null then
   cursors[depth+1]:=null;
   if depth=p_index then return null; end if;
   depth:=depth-1; allocations:=allocations-(jsonb_array_length(allocations)-1);
   continue;
  end if;
  cursors[depth+1]:=candidate; attempts:=attempts+1;
  if attempts>2000 then perform public.raise_command_error('VALIDATION_ERROR','ITINERARY_TOO_COMPLEX'); end if;
  if command._preview_fits(candidate,(d->>'units')::integer,(d->>'start_at')::timestamptz,(d->>'end_at')::timestamptz,allocations,p_now) then
   allocations:=allocations||jsonb_build_array(jsonb_build_object('resource_id',candidate,'units',(d->>'units')::integer,'start_at',d->>'start_at','end_at',d->>'end_at','item_index',(d->>'item_index')::integer));
   depth:=depth+1;
  end if;
 end loop;
end $$;
revoke all on function command._preview_fits(uuid,integer,timestamptz,timestamptz,jsonb,timestamptz),command._preview_assign(uuid,jsonb,integer,jsonb,timestamptz) from public,anon,authenticated,service_role,edge_command;
create function command._plan_itinerary(p_branch uuid,p_items jsonb,p_start timestamptz,p_sequential_alternative boolean,p_travel_buffer integer,p_now timestamptz)
returns jsonb language plpgsql stable set search_path='' as $$
declare grp record; entry record; svc public.branch_services%rowtype; rule record; q integer; item_idx integer; base timestamptz:=p_start; item_start timestamptz; item_end timestamptz; occupied_start timestamptz; occupied_end timestamptz; group_end timestamptz; seq boolean; demands jsonb:='[]'; result_items jsonb:='[]'; allocations jsonb; begin_at timestamptz; finish_at timestamptz; search_budget numeric:=1; demand jsonb; options integer; group_lead integer;
begin
 for grp in select distinct (x.value->>'schedule_group')::integer n from jsonb_array_elements(p_items) x order by n loop
  group_end:=base;
  select max(bs.prep_buffer_min)+p_travel_buffer into group_lead from jsonb_array_elements(p_items) x
   join public.branch_services bs on bs.id=(x->>'branch_service_id')::uuid
   where (x->>'schedule_group')::integer=grp.n;
  for entry in select x.value,x.ordinality from jsonb_array_elements(p_items) with ordinality x(value,ordinality) where (x.value->>'schedule_group')::integer=grp.n order by x.ordinality loop
   select * into strict svc from public.branch_services where id=(entry.value->>'branch_service_id')::uuid and branch_id=p_branch;
   seq:=p_sequential_alternative or entry.value->>'execution_mode'='SEQUENTIAL';
   for q in 1..(entry.value->>'quantity')::integer loop
    if seq then
     occupied_start:=group_end; item_start:=occupied_start+make_interval(mins=>svc.prep_buffer_min+p_travel_buffer);
    else
     item_start:=base+make_interval(mins=>group_lead); occupied_start:=item_start-make_interval(mins=>svc.prep_buffer_min+p_travel_buffer);
    end if;
    item_end:=item_start+make_interval(mins=>svc.duration_min);
    occupied_end:=item_end+make_interval(mins=>svc.cleanup_buffer_min+p_travel_buffer);
    group_end:=greatest(group_end,occupied_end); item_idx:=entry.ordinality::integer-1;
    result_items:=result_items||jsonb_build_array(jsonb_build_object('item_index',item_idx,'quantity_index',q-1,'branch_service_id',svc.id,'start_at',item_start,'end_at',item_end));
    for rule in select * from public.resource_capacity_rules where branch_id=p_branch and branch_service_id=svc.id and is_required order by id loop
      demands:=demands||jsonb_build_array(jsonb_build_object('resource_type',rule.resource_type,'resource_id',rule.resource_id,'units',rule.units_per_quantity,'start_at',occupied_start,'end_at',occupied_end,'item_index',item_idx));
    end loop;
   end loop;
  end loop;
  base:=group_end;
 end loop;
 if jsonb_array_length(demands)>24 then perform public.raise_command_error('VALIDATION_ERROR','ITINERARY_TOO_COMPLEX'); end if;
 if exists(select 1 from public.time_blocks b where b.branch_id=p_branch and b.resource_id is null and b.start_at<base and p_start<b.end_at) then return null; end if;
 -- Most constrained requirements first, especially pinned resources.
 select coalesce(jsonb_agg(v order by case when v->>'resource_id' is null then 1 else 0 end, (select count(*) from public.resources r where r.branch_id=p_branch and r.is_active and r.resource_type=(v->>'resource_type')::public.resource_type and (v->>'resource_id' is null or r.id=(v->>'resource_id')::uuid))), '[]'::jsonb) into demands from jsonb_array_elements(demands) v;
 allocations:=command._preview_assign(p_branch,demands,0,'[]'::jsonb,p_now);
 if allocations is null then return null; end if;
 select min((x->>'start_at')::timestamptz),max((x->>'end_at')::timestamptz) into begin_at,finish_at from jsonb_array_elements(result_items) x;
 return jsonb_build_object('start_at_utc',begin_at,'end_at_utc',finish_at,'occupied_start_at',p_start,'occupied_end_at',base,'plan_kind',case when p_sequential_alternative then 'SEQUENTIAL_ALTERNATIVE' else 'REQUESTED' end,'items',result_items,'allocations',allocations);
end $$;
revoke all on function command._plan_itinerary(uuid,jsonb,timestamptz,boolean,integer,timestamptz) from public,anon,authenticated,service_role,edge_command;
create function command._quote(p_branch uuid,p_items jsonb,p_location public.location_mode,p_area uuid)
returns jsonb language plpgsql stable set search_path='' as $$
declare item record; svc record; policy uuid; pv integer; currency text; subtotal numeric(12,2):=0; deposit numeric(12,2):=0; fee numeric(12,2):=0; travel integer:=0; quote_items jsonb:='[]'; q jsonb; approval boolean:=false; hold boolean:=false; line_deposit numeric(12,2);
begin
 if p_location='CLIENT_HOME' then
  select travel_fee_amount,travel_buffer_min into fee,travel from public.coverage_zones where branch_id=p_branch and area_id=p_area and is_active;
  if not found or not exists(select 1 from public.branches where id=p_branch and accepts_home_service) then perform public.raise_command_error('VALIDATION_ERROR','AREA_NOT_COVERED'); end if;
 elsif p_area is not null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CLIENT_AREA'); end if;
 for item in select x.value,x.ordinality from jsonb_array_elements(p_items) with ordinality x(value,ordinality) order by x.ordinality loop
  select bs.*,s.name,s.description,p.version as policy_version into svc from public.branch_services bs join public.services s on s.id=bs.service_id and s.is_active join public.service_categories c on c.id=s.category_id and c.is_active join public.policies p on p.id=bs.policy_id and p.status='ACTIVE' where bs.id=(item.value->>'branch_service_id')::uuid and bs.branch_id=p_branch and bs.is_active;
  if not found or not(p_location=any(svc.location_modes)) or (item.value->>'quantity')::integer>svc.max_quantity then perform public.raise_command_error('VALIDATION_ERROR','SERVICE_UNAVAILABLE'); end if;
  if policy is not null and (policy<>svc.policy_id or currency<>svc.currency) then perform public.raise_command_error('VALIDATION_ERROR','INCOMPATIBLE_SERVICES'); end if;
  policy:=svc.policy_id; pv:=svc.policy_version; currency:=svc.currency;
  line_deposit:=case svc.deposit_mode when 'FIXED' then svc.deposit_value when 'PERCENT' then round(svc.price_amount*svc.deposit_value/100,2) else 0 end;
  subtotal:=subtotal+svc.price_amount*(item.value->>'quantity')::integer; deposit:=deposit+line_deposit*(item.value->>'quantity')::integer;
  approval:=approval or svc.requires_approval; hold:=hold or svc.hold_policy='HOLD_ON_DEPOSIT';
  quote_items:=quote_items||jsonb_build_array(jsonb_build_object('branch_service_id',svc.id,'quantity',(item.value->>'quantity')::integer,'execution_mode',item.value->>'execution_mode','schedule_group',(item.value->>'schedule_group')::integer,'service_name',svc.name,'service_version',svc.version,'unit_price',svc.price_amount,'duration_min',svc.duration_min,'prep_buffer_min',svc.prep_buffer_min,'cleanup_buffer_min',svc.cleanup_buffer_min,'deposit_per_unit',line_deposit));
 end loop;
 q:=jsonb_build_object('branch_id',p_branch,'location_mode',p_location,'client_area_id',p_area,'items',quote_items,'currency',currency,'subtotal',subtotal,'travel_fee',fee,'travel_buffer_min',travel,'total',subtotal+fee,'deposit_total',deposit,'policy_id',policy,'policy_version',pv,'requires_approval',approval,'hold_policy',case when hold then 'HOLD_ON_DEPOSIT' else 'NONE' end);
 return q||jsonb_build_object('quote_hash',encode(extensions.digest(convert_to(q::text,'UTF8'),'sha256'),'hex'));
end $$;
create function command._candidate_slots(p_branch uuid,p_items jsonb,p_day date,p_travel integer,p_now timestamptz,
 p_selected_start timestamptz default null,p_selected_kind text default null)
returns jsonb language plpgsql stable set search_path='' as $$
declare tz text; candidate timestamptz; plan jsonb; slots jsonb:='[]'; has_parallel boolean; offset_min integer; fallback_offset integer; first_mode text; local_start timestamp; local_end timestamp;
begin
 select timezone into tz from public.branches where id=p_branch;
 select x.value->>'execution_mode',bs.prep_buffer_min+p_travel into first_mode,fallback_offset
 from jsonb_array_elements(p_items) with ordinality x(value,ordinality)
 join public.branch_services bs on bs.id=(x.value->>'branch_service_id')::uuid
 order by (x.value->>'schedule_group')::integer,x.ordinality limit 1;
 if first_mode='PARALLEL' then
  select max(bs.prep_buffer_min)+p_travel into offset_min from jsonb_array_elements(p_items) x join public.branch_services bs on bs.id=(x->>'branch_service_id')::uuid where (x->>'schedule_group')::integer=(select min((y->>'schedule_group')::integer) from jsonb_array_elements(p_items) y);
 else offset_min:=fallback_offset; end if;
 select exists(select 1 from jsonb_array_elements(p_items) x where x->>'execution_mode'='PARALLEL') into has_parallel;
 -- Enumerating UTC preserves both occurrences of a repeated wall-clock time and
 -- skips nonexistent local times on DST transitions.
 for candidate in select g from generate_series((p_day::timestamp at time zone tz)-interval '4 hours',((p_day+1)::timestamp at time zone tz)+interval '4 hours',interval '15 minutes') g
  where (p_selected_start is null or g=p_selected_start) and (g at time zone tz)::date=p_day and extract(minute from (g at time zone tz))::integer%15=0 order by g loop
  if not exists(select 1 from public.branch_working_hours h where h.branch_id=p_branch and h.weekday=extract(dow from p_day)::integer and (candidate at time zone tz)::time between h.opens_at and h.closes_at) then continue; end if;
  plan:=null;
  if p_selected_kind is distinct from 'SEQUENTIAL_ALTERNATIVE' and candidate-make_interval(mins=>offset_min)>=p_now then
   plan:=command._plan_itinerary(p_branch,p_items,candidate-make_interval(mins=>offset_min),false,p_travel,p_now);
  end if;
  if plan is null and has_parallel and p_selected_kind is distinct from 'REQUESTED' and candidate-make_interval(mins=>fallback_offset)>=p_now then
   plan:=command._plan_itinerary(p_branch,p_items,candidate-make_interval(mins=>fallback_offset),true,p_travel,p_now);
  end if;
  if plan is null then continue; end if;
  local_start:=(plan->>'occupied_start_at')::timestamptz at time zone tz; local_end:=(plan->>'occupied_end_at')::timestamptz at time zone tz;
  if local_start::date<>p_day or local_end::date<>p_day or not exists(select 1 from public.branch_working_hours h where h.branch_id=p_branch and h.weekday=extract(dow from p_day)::integer and local_start::time>=h.opens_at and local_end::time<=h.closes_at) then continue; end if;
  -- On offset changes check every elapsed minute against one local shift;
  -- endpoint checks alone are insufficient during a repeated clock hour.
  if (local_start-((plan->>'occupied_start_at')::timestamptz at time zone 'UTC')) is distinct from (local_end-((plan->>'occupied_end_at')::timestamptz at time zone 'UTC')) and not exists (
   select 1 from public.branch_working_hours h where h.branch_id=p_branch and h.weekday=extract(dow from p_day)::integer
    and not exists(select 1 from generate_series((plan->>'occupied_start_at')::timestamptz,(plan->>'occupied_end_at')::timestamptz,interval '1 minute') tick
     where (tick at time zone tz)::date<>p_day or (tick at time zone tz)::time<h.opens_at or (tick at time zone tz)::time>h.closes_at)
  ) then continue; end if;
  slots:=slots||jsonb_build_array(plan); if jsonb_array_length(slots)>=40 then exit; end if;
 end loop;
 return slots;
end $$;
create function command.booking_preview(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_share_principal('booking.preview'); p jsonb:=req->'payload'; branch uuid; mode public.location_mode; area uuid; d date; q jsonb; slots jsonb; tz text; data jsonb;
begin
 perform command._share_envelope(req,'booking.preview');
 if jsonb_typeof(p) is distinct from 'object' or not(p ?& array['branch_id','items','location_mode','date']) or p-array['branch_id','items','location_mode','date','client_area_id','attribution_token']<>'{}'::jsonb or jsonb_typeof(p->'items') is distinct from 'array' or jsonb_array_length(p->'items') not between 1 and 12 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREVIEW'); end if;
 begin
  branch:=(p->>'branch_id')::uuid; mode:=(p->>'location_mode')::public.location_mode; area:=(p->>'client_area_id')::uuid; d:=(p->>'date')::date;
  if mode is null or d is null or p->>'date'<>to_char(d,'YYYY-MM-DD') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREVIEW'); end if;
  if exists(select 1 from jsonb_array_elements(p->'items') x where jsonb_typeof(x)<>'object' or not(x ?& array['branch_service_id','quantity','execution_mode','schedule_group']) or x-array['branch_service_id','quantity','execution_mode','schedule_group']<>'{}'::jsonb or jsonb_typeof(x->'branch_service_id') is distinct from 'string' or jsonb_typeof(x->'quantity') is distinct from 'number' or jsonb_typeof(x->'schedule_group') is distinct from 'number' or jsonb_typeof(x->'execution_mode') is distinct from 'string' or (x->>'branch_service_id')::uuid is null or (x->>'quantity')::integer not between 1 and 12 or (x->>'schedule_group')::integer not between 0 and 11 or x->>'execution_mode' not in ('PARALLEL','SEQUENTIAL')) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREVIEW_ITEMS'); end if;
  if exists(select 1 from jsonb_array_elements(p->'items') x group by x->>'schedule_group' having count(distinct x->>'execution_mode')>1) or (select sum((x->>'quantity')::integer) from jsonb_array_elements(p->'items') x)>12 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREVIEW_ITEMS'); end if;
 exception when data_exception then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREVIEW'); end;
 select b.timezone into tz from public.branches b join public.brands br on br.id=b.brand_id where b.id=branch and b.status='ACTIVE' and br.brand_status='PUBLISHED';
 if tz is null then perform public.raise_command_error('NOT_FOUND','BRANCH_NOT_FOUND'); end if;
 q:=command._quote(branch,p->'items',mode,area); slots:=command._candidate_slots(branch,p->'items',d,(q->>'travel_buffer_min')::integer,now());
 select coalesce(jsonb_agg(x - array['allocations','occupied_start_at','occupied_end_at'] order by ordinality),'[]'::jsonb) into slots from jsonb_array_elements(slots) with ordinality a(x,ordinality);
 data:=jsonb_build_object('slots',slots,'quote',q,'branch_timezone',tz);
 return jsonb_build_object('request_id',req->>'request_id','entity_id',branch,'state','AVAILABLE','version',1,'next_action',data::text,'audit_event_id','');
end $$;
revoke all on function command._quote(uuid,jsonb,public.location_mode,uuid),command._candidate_slots(uuid,jsonb,date,integer,timestamptz,timestamptz,text),command.booking_preview(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.booking_preview(jsonb) to edge_command;






