-- Both lazy and scheduled expiry run under the locked booking row.
create function command._expire_requested_booking(p_booking uuid,p_actor uuid,p_request uuid) returns boolean language plpgsql set search_path='' as $$
declare b public.service_bookings%rowtype;
begin
 select * into b from public.service_bookings where id=p_booking for update;
 if not found or b.booking_status<>'REQUESTED' or b.request_expires_at is null or b.request_expires_at>clock_timestamp() then return false; end if;
 update public.service_bookings set booking_status='EXPIRED',version=version+1 where id=b.id;
 insert into public.booking_events(booking_id,event_type,from_status,to_status,actor_user_id,actor_kind,request_id) values(b.id,'REQUEST_EXPIRED','REQUESTED','EXPIRED',p_actor,case when p_actor is null then 'SYSTEM' else 'BRAND' end,p_request);
 perform command._audit(coalesce(p_request,gen_random_uuid()),p_actor,case when p_actor is null then 'SYSTEM' else 'USER' end,'BOOKING_REQUEST_EXPIRED','booking',b.id,null,null,jsonb_build_object('state','REQUESTED','version',b.version),jsonb_build_object('state','EXPIRED','version',b.version+1));
 perform command._outbox('booking.expired','booking',b.id,jsonb_build_object('booking_id',b.id,'brand_id',b.brand_id,'status','EXPIRED'));
 return true;
end $$;
create function command.expire_due_requests() returns integer language plpgsql security definer set search_path='' as $$
declare r record; n integer:=0;
begin
 for r in select id from public.service_bookings where booking_status='REQUESTED' and request_expires_at<=clock_timestamp() order by request_expires_at,id for update skip locked limit 100 loop
  if command._expire_requested_booking(r.id,null,null) then n:=n+1; end if;
 end loop;
 return n;
end $$;
-- Alternatives are advisory, limited and stripped of internal resource details.
create function command._booking_alternatives(p_booking uuid) returns jsonb language plpgsql set search_path='' as $$
declare b public.service_bookings%rowtype; items jsonb; q jsonb; slots jsonb; tz text; result jsonb;
begin
 select * into strict b from public.service_bookings where id=p_booking;
 select coalesce(jsonb_agg(jsonb_build_object('branch_service_id',i.branch_service_id,'quantity',i.quantity,'execution_mode',i.service_snapshot->>'execution_mode','schedule_group',(i.service_snapshot->>'schedule_group')::integer) order by (i.service_snapshot->>'schedule_group')::integer,i.start_at,i.id),'[]'::jsonb) into items from public.booking_items i where i.booking_id=b.id;
 select timezone into tz from public.branches where id=b.branch_id;
 q:=command._quote(b.branch_id,items,b.location_mode,b.client_area_id);
 slots:=command._candidate_slots(b.branch_id,items,(b.scheduled_start_at at time zone tz)::date,(q->>'travel_buffer_min')::integer,clock_timestamp());
 select coalesce(jsonb_agg(x-array['allocations','occupied_start_at','occupied_end_at'] order by ordinality),'[]'::jsonb) into result from (select x,ordinality from jsonb_array_elements(slots) with ordinality t(x,ordinality) where (x->>'start_at_utc')::timestamptz<>b.scheduled_start_at order by ordinality limit 5) s;
 return result;
exception when others then return '[]'::jsonb;
end $$;
create function command._decide_booking(req jsonb,p_scope text) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor(p_scope); p jsonb:=req->'payload'; re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'; rid uuid; idem uuid; target uuid; expected integer; ev numeric; fp text; result jsonb; b public.service_bookings%rowtype; aid uuid; d public.booking_deposits%rowtype; alloc jsonb; reserved jsonb; x record; n integer; ttl integer; expiry timestamptz; new_status text; error_detail text; occupied_start timestamptz; occupied_end timestamptz;
begin
 if jsonb_typeof(req) is distinct from 'object' or not(req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']) or req-array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']<>'{}'::jsonb or req->>'command' is distinct from p_scope or coalesce(req->>'request_id','') !~* re or coalesce(req->>'idempotency_key','') !~* re or coalesce(req->>'aggregate_id','') !~* re or jsonb_typeof(req->'expected_version') is distinct from 'number' or jsonb_typeof(p) is distinct from 'object' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 ev:=(req->>'expected_version')::numeric; if ev<1 or ev>2147483647 or ev<>trunc(ev) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 if p_scope='booking.confirm' and p<>'{}'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING_DECISION'); end if;
 if p_scope='booking.reject' and (not(p ? 'reason_code') or p-array['reason_code','alternative_slots_text']<>'{}'::jsonb or jsonb_typeof(p->'reason_code') is distinct from 'string' or coalesce(p->>'reason_code','') !~ '^[A-Z][A-Z0-9_]{0,79}$' or (p ? 'alternative_slots_text' and (jsonb_typeof(p->'alternative_slots_text') is distinct from 'string' or length(p->>'alternative_slots_text')>500))) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING_DECISION'); end if;
 rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; target:=(req->>'aggregate_id')::uuid; expected:=ev::integer;
 fp:=encode(sha256(convert_to(jsonb_build_object('aggregate_id',target,'expected_version',expected,'payload',p)::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,p_scope,idem,fp);
 perform 1 from public.profiles where user_id=actor for no key update; perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
 select * into b from public.service_bookings where id=target;
 if not found then perform public.raise_command_error('NOT_FOUND','BOOKING_NOT_FOUND'); end if;
 perform command._lock_media_authorization(actor,'BRAND',b.brand_id);
 if not command._catalog_can(actor,b.brand_id,b.branch_id,'BOOKINGS_MANAGE') then perform public.raise_command_error('FORBIDDEN_SCOPE','BOOKINGS_MANAGE_REQUIRED'); end if;
 if result is not null then return result; end if;
 select * into b from public.service_bookings where id=target for update;
 -- Wait for competing capacity writers before the authoritative deadline check.
 if p_scope='booking.confirm' and b.booking_status='REQUESTED' and b.version=expected and b.request_expires_at>clock_timestamp() then
  perform command._lock_reservation_source('BOOKING_ALLOCATION',b.id);
  perform command._lock_reservation_scope(array(select distinct a.resource_id from public.booking_item_allocations a join public.booking_items i on i.id=a.booking_item_id where i.booking_id=b.id order by a.resource_id));
 end if;
 if (b.booking_status='EXPIRED' and exists(select 1 from public.booking_events e where e.booking_id=b.id and e.event_type='REQUEST_EXPIRED')) or (b.booking_status='REQUESTED' and b.request_expires_at<=clock_timestamp()) then
  perform command._expire_requested_booking(b.id,actor,rid);
  result:=jsonb_build_object('error',jsonb_build_object('code','ILLEGAL_TRANSITION','message_key','REQUEST_EXPIRED','retryable',false));
  perform command._idempotency_end(actor,p_scope,idem,result); return result;
 end if;
 if b.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
 if b.booking_status<>'REQUESTED' then perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_NOT_REQUESTED'); end if;
 if p_scope='booking.reject' then new_status:='REJECTED';
 else
  select * into strict d from public.booking_deposits where booking_id=b.id;
  new_status:=case when d.amount_snapshot>0 then 'AWAITING_DEPOSIT' else 'CONFIRMED' end;
  if new_status='AWAITING_DEPOSIT' then select (value #>> '{}')::integer into ttl from public.app_config where key='hold_ttl_minutes' and value_type='number'; expiry:=clock_timestamp()+make_interval(mins=>coalesce(ttl,60)); end if;
  select coalesce(jsonb_agg(jsonb_build_object('resource_id',a.resource_id,'units',a.units,'start_at',a.reserved_start_at,'end_at',a.reserved_end_at) order by a.id),'[]'::jsonb) into alloc from public.booking_item_allocations a join public.booking_items i on i.id=a.booking_item_id where i.booking_id=b.id;
  select least(min(i.start_at-make_interval(mins=>coalesce((i.service_snapshot->>'prep_buffer_min')::integer,0)+coalesce((i.service_snapshot->>'travel_buffer_min')::integer,0))),coalesce(min(a.reserved_start_at),'infinity'::timestamptz)),
   greatest(max(i.end_at+make_interval(mins=>coalesce((i.service_snapshot->>'cleanup_buffer_min')::integer,0)+coalesce((i.service_snapshot->>'travel_buffer_min')::integer,0))),coalesce(max(a.reserved_end_at),'-infinity'::timestamptz))
   into occupied_start,occupied_end from public.booking_items i left join public.booking_item_allocations a on a.booking_item_id=i.id where i.booking_id=b.id;
  if not exists(select 1 from public.branches where id=b.branch_id and brand_id=b.brand_id and status='ACTIVE') or occupied_start is null or occupied_end is null or occupied_start<=clock_timestamp() or exists(select 1 from public.time_blocks t where t.brand_id=b.brand_id and t.branch_id=b.branch_id and t.resource_id is null and t.start_at<occupied_end and occupied_start<t.end_at) then
   result:=jsonb_build_object('error',jsonb_build_object('code','SLOT_UNAVAILABLE','message_key','SLOT_UNAVAILABLE','retryable',false),'next_action',jsonb_build_object('slots',command._booking_alternatives(b.id))::text);
   perform command._idempotency_end(actor,p_scope,idem,result); return result;
  end if;
  if jsonb_array_length(alloc)>0 then
   begin
    reserved:=command._reserve_resources(alloc,case when new_status='AWAITING_DEPOSIT' then 'TEMP_HOLD'::public.reservation_kind else 'CONFIRMED_BOOKING'::public.reservation_kind end,expiry,'BOOKING_ALLOCATION',b.id);
   exception when sqlstate 'P0001' then
    get stacked diagnostics error_detail=pg_exception_detail;
    if error_detail<>'SLOT_UNAVAILABLE' then raise; end if;
    result:=jsonb_build_object('error',jsonb_build_object('code','SLOT_UNAVAILABLE','message_key','SLOT_UNAVAILABLE','retryable',false),'next_action',jsonb_build_object('slots',command._booking_alternatives(b.id))::text);
    perform command._idempotency_end(actor,p_scope,idem,result); return result;
   end;
   n:=0;
   for x in select a.id from public.booking_item_allocations a join public.booking_items i on i.id=a.booking_item_id where i.booking_id=b.id order by a.id loop
    update public.booking_item_allocations set resource_reservation_id=(reserved->n->>'reservation_id')::uuid where id=x.id; n:=n+1;
   end loop;
  end if;
 end if;
 update public.service_bookings set booking_status=new_status,version=version+1 where id=b.id;
 insert into public.booking_events(booking_id,event_type,from_status,to_status,actor_user_id,actor_kind,reason_code,note,request_id) values(b.id,case when p_scope='booking.reject' then 'BOOKING_REJECTED' else 'BOOKING_CONFIRMED' end,'REQUESTED',new_status,actor,'BRAND',p->>'reason_code',p->>'alternative_slots_text',rid);
 aid:=command._audit(rid,actor,'USER',case when p_scope='booking.reject' then 'BOOKING_REJECTED' else 'BOOKING_CONFIRMED' end,'booking',b.id,p->>'reason_code',null,jsonb_build_object('state','REQUESTED','version',b.version),jsonb_build_object('state',new_status,'version',b.version+1));
 perform command._outbox(case when p_scope='booking.reject' then 'booking.rejected' when new_status='AWAITING_DEPOSIT' then 'booking.awaiting_deposit' else 'booking.confirmed' end,'booking',b.id,jsonb_build_object('booking_id',b.id,'brand_id',b.brand_id,'status',new_status));
 result:=jsonb_build_object('request_id',rid,'entity_id',b.id,'state',new_status,'version',b.version+1,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,p_scope,idem,result); return result;
end $$;
create function command.booking_confirm(req jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._decide_booking(req,'booking.confirm') $$;
create function command.booking_reject(req jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._decide_booking(req,'booking.reject') $$;
revoke all on function command._expire_requested_booking(uuid,uuid,uuid),command.expire_due_requests(),command._booking_alternatives(uuid),command._decide_booking(jsonb,text),command.booking_confirm(jsonb),command.booking_reject(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.booking_confirm(jsonb),command.booking_reject(jsonb) to edge_command;






