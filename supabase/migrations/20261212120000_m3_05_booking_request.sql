-- Serialize planner inputs with catalog and booking transactions.
create trigger resource_booking_catalog_lock before insert or update or delete on public.resources for each statement execute function private.lock_catalog_projection();
create trigger capacity_rule_booking_catalog_lock before insert or update or delete on public.resource_capacity_rules for each statement execute function private.lock_catalog_projection();
create trigger time_block_booking_catalog_lock before insert or update or delete on public.time_blocks for each statement execute function private.lock_catalog_projection();

create function command.booking_request(req jsonb, verified_attribution jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 actor uuid:=command._require_authenticated_actor('booking.request'); p jsonb:=req->'payload'; manual jsonb; branch uuid; brand uuid; area uuid; loc public.location_mode; start_time timestamptz; tz text; q jsonb; plan jsonb; slots jsonb; item jsonb; line jsonb; allocation jsonb; allocations jsonb; reservation_ids jsonb; item_ids uuid[]:='{}'; item_id uuid; customer uuid; booking uuid:=gen_random_uuid(); aid uuid; rid uuid; idem uuid; result jsonb; fp text; profile public.profiles%rowtype; status text; origin text:='UNKNOWN'; confidence text:='NONE'; relation text:='NEW'; share_id uuid; campaign text; deposit numeric; expiry timestamptz; is_manual boolean; verified boolean:=false; start_item timestamptz; end_item timestamptz; i integer; ix integer; ttl integer; name text; phone text; at_ok boolean:=false; group_ids uuid[]:=array_fill(null::uuid,array[12]); group_no integer; previous_group integer:=-1; previous_item uuid; item_mode text;
begin
 perform command._share_envelope(req,'booking.request');
 if not(p ?& array['branch_id','items','location_mode','start_at_utc','plan_kind','quote_hash']) or p-array['branch_id','items','location_mode','client_area_id','start_at_utc','plan_kind','quote_hash','manual','address_text','address_notes','contact_phone_e164']<>'{}'::jsonb or jsonb_typeof(p->'items') is distinct from 'array' or jsonb_array_length(p->'items') not between 1 and 12 or coalesce(p->>'plan_kind','') not in ('REQUESTED','SEQUENTIAL_ALTERNATIVE') or coalesce(p->>'quote_hash','') !~ '^[0-9a-f]{64}$' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING'); end if;
 begin
 branch:=(p->>'branch_id')::uuid; area:=(p->>'client_area_id')::uuid; loc:=(p->>'location_mode')::public.location_mode; start_time:=(p->>'start_at_utc')::timestamptz;
 if branch is null or loc is null or start_time is null or not isfinite(start_time) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING'); end if;
 if exists(select 1 from jsonb_array_elements(p->'items') x where jsonb_typeof(x)<>'object' or not(x ?& array['branch_service_id','quantity','execution_mode','schedule_group']) or x-array['branch_service_id','quantity','execution_mode','schedule_group']<>'{}'::jsonb or jsonb_typeof(x->'branch_service_id') is distinct from 'string' or jsonb_typeof(x->'quantity') is distinct from 'number' or jsonb_typeof(x->'schedule_group') is distinct from 'number' or jsonb_typeof(x->'execution_mode') is distinct from 'string' or (x->>'branch_service_id')::uuid is null or (x->>'quantity')::integer not between 1 and 12 or (x->>'schedule_group')::integer not between 0 and 11 or x->>'execution_mode' not in ('PARALLEL','SEQUENTIAL')) or exists(select 1 from jsonb_array_elements(p->'items') x group by x->>'schedule_group' having count(distinct x->>'execution_mode')>1) or (select sum((x->>'quantity')::integer) from jsonb_array_elements(p->'items') x)>12 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING_ITEMS'); end if;
 exception when data_exception then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING'); end;
 if loc<>'CLIENT_HOME' and p ?| array['address_text','address_notes','contact_phone_e164'] then perform public.raise_command_error('VALIDATION_ERROR','INVALID_HOME_DETAILS'); end if;
 if loc='CLIENT_HOME' and (coalesce(length(btrim(p->>'address_text')),0) not between 1 and 1000 or coalesce(length(p->>'address_notes'),0)>1000 or (p->>'contact_phone_e164' is not null and p->>'contact_phone_e164' !~ '^\+[1-9][0-9]{1,14}$')) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_HOME_DETAILS'); end if;
 manual:=p->'manual'; is_manual:=manual is not null and manual<>'null'::jsonb;
 if is_manual and (jsonb_typeof(manual)<>'object' or manual-array['external_channel','customer_id','display_name','phone_e164','deposit_verified']<>'{}'::jsonb or coalesce(manual->>'external_channel','') not in ('WHATSAPP','PHONE','WALK_IN','OTHER') or ((manual ? 'customer_id') = (manual ? 'display_name')) or (manual ? 'deposit_verified' and jsonb_typeof(manual->'deposit_verified')<>'boolean') or (manual ? 'customer_id' and manual ? 'phone_e164') or (manual ? 'display_name' and coalesce(length(btrim(manual->>'display_name')),0) not between 1 and 100) or (manual ? 'phone_e164' and coalesce(manual->>'phone_e164','') !~ '^\+[1-9][0-9]{1,14}$')) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MANUAL_BOOKING'); end if;
 rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; fp:=encode(sha256(convert_to(p::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,'booking.request',idem,fp);
 perform 1 from public.profiles where user_id=actor for no key update;
 perform command._assert_active_actor(actor);
 if exists(select 1 from public.account_restrictions where subject_type='USER' and subject_id=actor and scope in ('ACCOUNT','BOOKING_CREATE') and starts_at<=now() and (ends_at is null or ends_at>now())) then perform public.raise_command_error('FORBIDDEN_SCOPE','BOOKING_CREATE_RESTRICTED'); end if;
 -- Catalog writers share this lock; resource writers lock the branch/resources.
 perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
 select b.brand_id,b.timezone into brand,tz from public.branches b join public.brands br on br.id=b.brand_id where b.id=branch;
 if brand is null then perform public.raise_command_error('NOT_FOUND','BRANCH_NOT_FOUND'); end if;
 if is_manual then
  perform command._lock_media_authorization(actor,'BRAND',brand);
  if not command._catalog_can(actor,brand,branch,'MANUAL_BOOKING_CREATE') then perform public.raise_command_error('FORBIDDEN_SCOPE','MANUAL_BOOKING_CREATE_REQUIRED'); end if;
  verified:=coalesce((manual->>'deposit_verified')::boolean,false);
  if verified and not command._catalog_can(actor,brand,branch,'DEPOSITS_VERIFY') then perform public.raise_command_error('FORBIDDEN_SCOPE','DEPOSITS_VERIFY_REQUIRED'); end if;
 end if;
 if result is not null then return result; end if;
 if not exists(select 1 from public.branches b join public.brands br on br.id=b.brand_id where b.id=branch and b.status='ACTIVE' and br.brand_status='PUBLISHED') then perform public.raise_command_error('NOT_FOUND','BRANCH_NOT_FOUND'); end if;
 perform command._rate_limit('booking.request:'||actor::text,60,20);
 q:=command._quote(branch,p->'items',loc,area);
 if q->>'quote_hash'<>p->>'quote_hash' then
  result:=jsonb_build_object('error',jsonb_build_object('code','VALIDATION_ERROR','message_key','QUOTE_CHANGED','retryable',false),'next_action',q::text);
  perform command._idempotency_end(actor,'booking.request',idem,result); return result;
 end if;
 perform command._lock_reservation_source('BOOKING_ALLOCATION',booking);
 perform command._lock_reservation_scope(array(select id from public.resources where branch_id=branch and is_active order by id));
 slots:=command._candidate_slots(branch,p->'items',(start_time at time zone tz)::date,(q->>'travel_buffer_min')::integer,clock_timestamp(),start_time,p->>'plan_kind');
 select x into plan from jsonb_array_elements(slots) x where (x->>'start_at_utc')::timestamptz=start_time and x->>'plan_kind'=p->>'plan_kind' limit 1;
 if plan is null then perform public.raise_command_error('SLOT_UNAVAILABLE','SLOT_UNAVAILABLE'); end if;
 deposit:=(q->>'deposit_total')::numeric;
 if verified and deposit<=0 then perform public.raise_command_error('VALIDATION_ERROR','DEPOSIT_NOT_REQUIRED'); end if;
 if is_manual then
  origin:='MANUAL_EXTERNAL'; confidence:='HIGH';
  if manual ? 'customer_id' then
   begin customer:=(manual->>'customer_id')::uuid; exception when data_exception then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CUSTOMER'); end;
   if not exists(select 1 from public.brand_customers c where c.id=customer and c.brand_id=brand and c.erased_at is null and (exists(select 1 from public.brand_memberships m where m.brand_id=brand and m.user_id=actor and m.status='ACTIVE' and m.member_role='OWNER') or (command._catalog_can(actor,brand,branch,'CRM_VIEW') and exists(select 1 from public.service_bookings b where b.brand_id=brand and b.branch_id=branch and b.brand_customer_id=c.id)))) then perform public.raise_command_error('FORBIDDEN_SCOPE','CUSTOMER_NOT_AUTHORIZED'); end if;
  else insert into public.brand_customers(brand_id,display_name,phone_e164,phone_source,created_via) values(brand,btrim(manual->>'display_name'),manual->>'phone_e164',case when manual->>'phone_e164' is not null then 'ENTERED_BY_BRAND' end,'BUSINESS_APP') returning id into customer; end if;
 else
  select * into profile from public.profiles where user_id=actor;
  name:=coalesce(profile.display_name,'Client'); phone:=profile.phone_e164;
  insert into public.brand_customers(brand_id,display_name,phone_e164,phone_source,linked_user_id,created_via) values(brand,name,phone,case when phone is not null then 'CLIENT_ACCOUNT' end,actor,'CLIENT_APP')
   on conflict(brand_id,linked_user_id) where linked_user_id is not null and erased_at is null do update set display_name=excluded.display_name,phone_e164=excluded.phone_e164,phone_source=excluded.phone_source returning id into customer;
  if verified_attribution is not null then
   begin
    at_ok:=jsonb_typeof(verified_attribution)='object' and verified_attribution-array['brand_id','kind','share_link_id','campaign','issued_at','expires_at']='{}'::jsonb and (verified_attribution->>'brand_id')::uuid=brand and (verified_attribution->>'issued_at')::numeric<=extract(epoch from now()) and (verified_attribution->>'issued_at')::numeric>0 and (verified_attribution->>'expires_at')::numeric>extract(epoch from now()) and (verified_attribution->>'expires_at')::numeric>(verified_attribution->>'issued_at')::numeric and (verified_attribution->>'campaign' is null or verified_attribution->>'campaign' ~ '^[a-zA-Z0-9_-]{1,80}$');
    if at_ok and verified_attribution->>'kind'='DISCOVERY' and not(verified_attribution ? 'share_link_id') then origin:='MARKETPLACE_DISCOVERY'; confidence:='MEDIUM';
    elsif at_ok and verified_attribution->>'kind'='SHARE_LINK' then share_id:=(verified_attribution->>'share_link_id')::uuid; if exists(select 1 from private.share_links s where s.id=share_id and s.brand_id=brand and s.revoked_at is null) then origin:='BRAND_SHARE_LINK'; confidence:='HIGH'; else share_id:=null; at_ok:=false; end if;
    else at_ok:=false; end if;
    if at_ok then campaign:=verified_attribution->>'campaign'; end if;
   exception when data_exception then origin:='UNKNOWN';confidence:='NONE';share_id:=null;at_ok:=false; end;
  end if;
 end if;
 if exists(select 1 from public.service_bookings where brand_id=brand and brand_customer_id=customer and booking_status='COMPLETED') then relation:='RETURNING'; end if;
 if not is_manual and (q->>'requires_approval')::boolean then status:='REQUESTED'; select coalesce((value #>> '{}')::integer,24) into ttl from public.app_config where key='booking_request_ttl_hours'; expiry:=now()+make_interval(hours=>coalesce(ttl,24));
 elsif deposit>0 and not verified then status:='AWAITING_DEPOSIT'; select coalesce((value #>> '{}')::integer,60) into ttl from public.app_config where key='hold_ttl_minutes'; expiry:=now()+make_interval(mins=>coalesce(ttl,60));
 else status:='CONFIRMED'; end if;
 insert into public.service_bookings(id,code,brand_id,branch_id,client_user_id,brand_customer_id,booking_status,booking_origin,external_channel,customer_relationship,location_mode,client_area_id,scheduled_start_at,scheduled_end_at,currency,subtotal_snapshot,travel_fee_snapshot,total_snapshot,policy_id,policy_version,requires_approval_snapshot,request_expires_at,created_via,created_by_user_id)
 values(booking,upper(substr(replace(booking::text,'-',''),1,12)),brand,branch,case when not is_manual then actor end,customer,status,origin,case when is_manual then manual->>'external_channel' end,relation,loc,area,(plan->>'start_at_utc')::timestamptz,(plan->>'end_at_utc')::timestamptz,q->>'currency',(q->>'subtotal')::numeric,(q->>'travel_fee')::numeric,(q->>'total')::numeric,(q->>'policy_id')::uuid,(q->>'policy_version')::integer,(q->>'requires_approval')::boolean,case when status='REQUESTED' then expiry end,case when is_manual then 'BUSINESS_APP' else 'CLIENT_APP' end,actor);
 for i in select (ordinality-1)::integer from jsonb_array_elements(p->'items') with ordinality as t(value,ordinality) order by (value->>'schedule_group')::integer,ordinality loop
  item:=p->'items'->i; line:=(q->'items'->i)||jsonb_build_object('travel_buffer_min',(q->>'travel_buffer_min')::integer);
  group_no:=(item->>'schedule_group')::integer; if group_ids[group_no+1] is null then group_ids[group_no+1]:=gen_random_uuid(); end if;
  item_mode:=case when p->>'plan_kind'='SEQUENTIAL_ALTERNATIVE' then 'SEQUENTIAL' else item->>'execution_mode' end;
  select min((x->>'start_at')::timestamptz),max((x->>'end_at')::timestamptz) into start_item,end_item from jsonb_array_elements(plan->'items') x where (x->>'item_index')::integer=i;
  insert into public.booking_items(brand_id,branch_id,booking_id,branch_service_id,quantity,start_at,end_at,execution_mode,schedule_group_id,predecessor_item_id,service_snapshot,unit_price_snapshot,duration_snapshot,deposit_snapshot)
   values(brand,branch,booking,(item->>'branch_service_id')::uuid,(item->>'quantity')::integer,start_item,end_item,item_mode,group_ids[group_no+1],case when item_mode='SEQUENTIAL' and previous_group=group_no then previous_item end,line,(line->>'unit_price')::numeric,(line->>'duration_min')::integer,(line->>'deposit_per_unit')::numeric) returning id into item_id;
  item_ids[i+1]:=item_id; previous_group:=group_no; previous_item:=item_id;
 end loop;
 allocations:=plan->'allocations';
 if status<>'REQUESTED' and jsonb_array_length(allocations)>0 then
  select jsonb_agg(x-array['item_index'] order by ordinality) into reservation_ids from jsonb_array_elements(allocations) with ordinality t(x,ordinality);
  reservation_ids:=command._reserve_resources(reservation_ids,case when status='AWAITING_DEPOSIT' then 'TEMP_HOLD'::public.reservation_kind else 'CONFIRMED_BOOKING'::public.reservation_kind end,case when status='AWAITING_DEPOSIT' then expiry end,'BOOKING_ALLOCATION',booking);
 end if;
 for i in 0..jsonb_array_length(allocations)-1 loop
  allocation:=allocations->i; ix:=(allocation->>'item_index')::integer+1;
  insert into public.booking_item_allocations(brand_id,branch_id,booking_item_id,resource_id,units,reserved_start_at,reserved_end_at,resource_reservation_id)
   values(brand,branch,item_ids[ix],(allocation->>'resource_id')::uuid,(allocation->>'units')::integer,(allocation->>'start_at')::timestamptz,(allocation->>'end_at')::timestamptz,case when reservation_ids is not null then (reservation_ids->i->>'reservation_id')::uuid end);
 end loop;
 if loc='CLIENT_HOME' then insert into public.booking_private_details(booking_id,address_text,address_notes,contact_phone_e164) values(booking,p->>'address_text',p->>'address_notes',p->>'contact_phone_e164'); end if;
 insert into public.booking_deposits(booking_id,amount_snapshot,deposit_status,instructions_snapshot,verified_by,verified_at) values(booking,deposit,case when deposit=0 then 'NOT_REQUIRED' when verified then 'VERIFIED_MANUALLY' else 'REQUIRED' end,case when deposit>0 then (select deposit_instructions_text from public.policies where id=(q->>'policy_id')::uuid) end,case when verified then actor end,case when verified then now() end);
 insert into public.booking_source_attributions(booking_id,brand_id,first_touch,last_touch,share_link_id,campaign_code,attribution_confidence,attribution_policy_version,commission_eligible) values(booking,brand,case when at_ok then verified_attribution end,case when at_ok then verified_attribution end,share_id,campaign,confidence,1,false);
 insert into public.booking_events(booking_id,event_type,to_status,actor_user_id,actor_kind,request_id) values(booking,'BOOKING_CREATED',status,actor,case when is_manual then 'BRAND' else 'CLIENT' end,rid);
 if verified then insert into public.booking_events(booking_id,event_type,to_status,actor_user_id,actor_kind,request_id) values(booking,'DEPOSIT_VERIFIED',status,actor,'BRAND',rid); end if;
 aid:=command._audit(rid,actor,'USER','BOOKING_REQUEST','booking',booking,null,null,null,jsonb_build_object('status',status,'deposit_verified',verified));
 perform command._outbox(case when status='CONFIRMED' then 'booking.confirmed' else 'booking.requested' end,'booking',booking,jsonb_build_object('booking_id',booking,'brand_id',brand,'status',status));
 result:=jsonb_build_object('request_id',rid,'entity_id',booking,'state',status,'version',1,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,'booking.request',idem,result);
 return result;
end $$;
revoke all on function command.booking_request(jsonb,jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.booking_request(jsonb,jsonb) to edge_command;








