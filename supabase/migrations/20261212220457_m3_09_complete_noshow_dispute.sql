-- A config row is installed in migrations so no-show has the same safe default
-- even in an environment that has not run development seeds.
insert into public.app_config(key,value,value_type,description,client_visible)
values ('no_show_grace_minutes','30'::jsonb,'number','Grace period before a booking can be marked no-show, in minutes',false)
on conflict (key) do nothing;

-- Malformed tunables must not silently grant an early transition.
create function command._booking_config_nonnegative(p_key text, p_default numeric)
returns numeric language plpgsql stable set search_path = '' as $$
declare
  config_value jsonb;
  amount numeric;
begin
  select value into config_value from public.app_config where key = p_key;
  if not found then return p_default; end if;
  if jsonb_typeof(config_value) is distinct from 'number' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_BOOKING_CONFIG');
  end if;
  amount := (config_value #>> '{}')::numeric;
  if amount < 0 or amount <> trunc(amount) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_BOOKING_CONFIG');
  end if;
  return amount;
end $$;

-- The booking row serializes acknowledgement, new disputes and the job sweep.
-- Keep the original eligibility timestamp while it remains eligible; an open
-- dispute clears it, including when the client has already acknowledged.
create function command._recompute_review_eligibility(p_booking uuid)
returns timestamptz language plpgsql set search_path = '' as $$
declare
  b public.service_bookings%rowtype;
  eligible timestamptz;
  checked_at timestamptz;
begin
  select * into b from public.service_bookings where id = p_booking for update;
  if not found then perform public.raise_command_error('NOT_FOUND', 'BOOKING_NOT_FOUND'); end if;
  checked_at := clock_timestamp();
  if b.booking_status = 'COMPLETED' and b.completed_at is not null and b.client_user_id is not null
    and b.booking_origin in ('MARKETPLACE_DISCOVERY', 'BRAND_SHARE_LINK')
    and not exists (
      select 1 from public.booking_disputes d
      where d.booking_id = b.id and d.dispute_status in ('OPEN', 'UNDER_REVIEW')
    )
  then
    if b.client_completion_ack_at is not null then
      eligible := coalesce(b.review_eligible_at, checked_at);
    elsif extract(epoch from (checked_at - b.completed_at)) / 3600 >=
      command._booking_config_nonnegative('service_completion_dispute_window_hours', 72) then
      eligible := coalesce(b.review_eligible_at, checked_at);
    end if;
  end if;
  if b.review_eligible_at is distinct from eligible then
    update public.service_bookings set review_eligible_at = eligible where id = b.id;
  end if;
  return eligible;
end $$;

create function command._finish_booking(req jsonb, p_scope text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := command._require_authenticated_actor(p_scope);
  p jsonb := req->'payload';
  re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  rid uuid;
  idem uuid;
  target uuid;
  expected_number numeric;
  expected integer;
  fp text;
  result jsonb;
  b public.service_bookings%rowtype;
  actor_kind text;
  old_status text;
  new_status text;
  event_name text;
  outbox_name text;
  reason text;
  aid uuid;
  dispute_id uuid;
  checked_at timestamptz;
  marked_at timestamptz;
  grace numeric;
  dispute_window numeric;
  eligible timestamptz;
begin
 if jsonb_typeof(req) is distinct from 'object' or not(req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
  or req-array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']<>'{}'::jsonb
  or req->>'command' is distinct from p_scope or coalesce(req->>'request_id','') !~* re
  or coalesce(req->>'idempotency_key','') !~* re or coalesce(req->>'aggregate_id','') !~* re
  or jsonb_typeof(req->'expected_version') is distinct from 'number' or jsonb_typeof(p) is distinct from 'object' then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
 end if;
 expected_number:=(req->>'expected_version')::numeric;
 if expected_number<1 or expected_number>2147483647 or expected_number<>trunc(expected_number) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 if p_scope='booking.reportDispute' then
  if not(p ? 'reason_code') or p-array['reason_code']<>'{}'::jsonb or jsonb_typeof(p->'reason_code') is distinct from 'string'
   or coalesce(p->>'reason_code','') not in ('SERVICE_NOT_PROVIDED','NO_SHOW_CONTESTED','DEPOSIT','QUALITY','SAFETY','OTHER') then
   perform public.raise_command_error('VALIDATION_ERROR','INVALID_DISPUTE_REASON');
  end if;
  reason:=p->>'reason_code';
 elsif p_scope in ('booking.complete','booking.clientAckCompletion','booking.markNoShow') then
  if p<>'{}'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING_ACTION'); end if;
 else perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid; target:=(req->>'aggregate_id')::uuid; expected:=expected_number::integer;
 fp:=encode(sha256(convert_to(jsonb_build_object('aggregate_id',target,'expected_version',expected,'payload',p)::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,p_scope,idem,fp);
 perform 1 from public.profiles where user_id=actor for no key update;
 perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
 select * into b from public.service_bookings where id=target;
 if not found then perform public.raise_command_error('NOT_FOUND','BOOKING_NOT_FOUND'); end if;
 if p_scope='booking.clientAckCompletion' then
  if b.client_user_id is distinct from actor then perform public.raise_command_error('FORBIDDEN_SCOPE','BOOKING_CLIENT_REQUIRED'); end if;
  actor_kind:='CLIENT';
 elsif p_scope='booking.reportDispute' and b.client_user_id=actor then actor_kind:='CLIENT';
 else
  perform command._lock_media_authorization(actor,'BRAND',b.brand_id);
  if not command._catalog_can(actor,b.brand_id,b.branch_id,'BOOKINGS_MANAGE') then perform public.raise_command_error('FORBIDDEN_SCOPE','BOOKINGS_MANAGE_REQUIRED'); end if;
  actor_kind:='BRAND';
 end if;
 if result is not null then return result; end if;
 select * into strict b from public.service_bookings where id=target for update;
 if b.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
 checked_at := clock_timestamp();
 old_status := b.booking_status;
 new_status := old_status;
 case p_scope
  when 'booking.complete' then
   if b.booking_status<>'CONFIRMED' then perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_NOT_CONFIRMED'); end if;
   if checked_at<b.scheduled_start_at then perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_NOT_STARTED'); end if;
   new_status := 'COMPLETED';
   event_name := 'BOOKING_COMPLETED';
   outbox_name := 'booking.completed';
   update public.service_bookings
   set booking_status = new_status, completed_at = checked_at, version = version + 1 where id = b.id;
  when 'booking.markNoShow' then
   if b.booking_status<>'CONFIRMED' then perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_NOT_CONFIRMED'); end if;
   grace:=command._booking_config_nonnegative('no_show_grace_minutes',30);
   if extract(epoch from (checked_at - b.scheduled_start_at)) / 60 < grace then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'NO_SHOW_GRACE_NOT_ELAPSED');
   end if;
   new_status := 'NO_SHOW';
   event_name := 'BOOKING_MARKED_NO_SHOW';
   outbox_name := 'booking.no_show';
   update public.service_bookings set booking_status = new_status, version = version + 1 where id = b.id;
  when 'booking.clientAckCompletion' then
   if b.booking_status<>'COMPLETED' then perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_NOT_COMPLETED'); end if;
   if b.client_completion_ack_at is not null then perform public.raise_command_error('ILLEGAL_TRANSITION','COMPLETION_ALREADY_ACKNOWLEDGED'); end if;
   event_name := 'BOOKING_CLIENT_ACK_COMPLETION';
   outbox_name := 'booking.client_ack_completion';
   update public.service_bookings
   set client_completion_ack_at = checked_at, version = version + 1 where id = b.id;
  when 'booking.reportDispute' then
   if reason='NO_SHOW_CONTESTED' and b.booking_status<>'NO_SHOW' then perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_NOT_NO_SHOW'); end if;
   if b.booking_status = 'NO_SHOW' and actor_kind = 'CLIENT' then
    select max(e.created_at) into marked_at from public.booking_events e
    where e.booking_id = b.id and e.event_type = 'BOOKING_MARKED_NO_SHOW';
    dispute_window := command._booking_config_nonnegative('service_completion_dispute_window_hours', 72);
    if marked_at is null or checked_at < marked_at
      or extract(epoch from (checked_at - marked_at)) / 3600 >= dispute_window then
      perform public.raise_command_error('ILLEGAL_TRANSITION', 'NO_SHOW_DISPUTE_WINDOW_CLOSED');
    end if;
   end if;
   insert into public.booking_disputes (booking_id, opened_by, dispute_status, reason_code, created_at)
   values (b.id, actor, 'OPEN', reason, checked_at) returning id into dispute_id;
   update public.service_bookings set version = version + 1 where id = b.id;
   event_name := 'BOOKING_DISPUTE_OPENED';
   outbox_name := 'booking.dispute_opened';
 end case;
 eligible:=command._recompute_review_eligibility(b.id);
 insert into public.booking_events(booking_id,event_type,from_status,to_status,actor_user_id,actor_kind,reason_code,request_id,created_at)
 values(b.id,event_name,old_status,new_status,actor,actor_kind,reason,rid,checked_at);
 aid:=command._audit(rid,actor,'USER',event_name,'booking',b.id,reason,null,
  jsonb_build_object('state',old_status,'version',b.version),
  jsonb_strip_nulls(jsonb_build_object('state',new_status,'version',b.version+1,'dispute_id',dispute_id,'review_eligible_at',eligible)));
 perform command._outbox(outbox_name,'booking',b.id,jsonb_strip_nulls(jsonb_build_object('booking_id',b.id,'brand_id',b.brand_id,'status',new_status,'dispute_id',dispute_id)));
 result:=jsonb_build_object('request_id',rid,'entity_id',b.id,'state',new_status,'version',b.version+1,
  'next_action',case when dispute_id is not null then jsonb_build_object('dispute_id',dispute_id)::text else null end,'audit_event_id',aid);
 perform command._idempotency_end(actor,p_scope,idem,result); return result;
end $$;
create function command.booking_complete(req jsonb) returns jsonb
language sql security definer set search_path = '' as $$
  select command._finish_booking(req, 'booking.complete')
$$;
create function command.booking_client_ack_completion(req jsonb) returns jsonb
language sql security definer set search_path = '' as $$
  select command._finish_booking(req, 'booking.clientAckCompletion')
$$;
create function command.booking_mark_no_show(req jsonb) returns jsonb
language sql security definer set search_path = '' as $$
  select command._finish_booking(req, 'booking.markNoShow')
$$;
create function command.booking_report_dispute(req jsonb) returns jsonb
language sql security definer set search_path = '' as $$
  select command._finish_booking(req, 'booking.reportDispute')
$$;
revoke all on function command._booking_config_nonnegative(text,numeric),
  command._recompute_review_eligibility(uuid), command._finish_booking(jsonb,text),
  command.booking_complete(jsonb), command.booking_client_ack_completion(jsonb),
  command.booking_mark_no_show(jsonb), command.booking_report_dispute(jsonb)
  from public, anon, authenticated, service_role, edge_command;
grant execute on function command.booking_complete(jsonb), command.booking_client_ack_completion(jsonb),
  command.booking_mark_no_show(jsonb), command.booking_report_dispute(jsonb) to edge_command;

