alter table public.service_bookings add column deposit_hold_expires_at timestamptz;
alter table public.booking_disputes add unique (booking_id, id);
alter table public.booking_deposits
  add column payment_reference text check (char_length(payment_reference) <= 60),
  add column refund_dispute_id uuid,
  add foreign key (booking_id, refund_dispute_id)
    references public.booking_disputes (booking_id, id);

-- Booking-level deadlines also cover services without resource allocations.
-- For legacy bookings with no reservation and no recorded deadline, expire
-- at the original transition time rather than extend a historical hold.
update public.service_bookings b
set deposit_hold_expires_at = coalesce(
  (select min(r.hold_expires_at) from public.resource_reservations r
   where r.source_type = 'BOOKING_ALLOCATION' and r.source_id = b.id
     and r.reservation_kind = 'TEMP_HOLD'),
  (select max(e.created_at) from public.booking_events e
   where e.booking_id = b.id and e.to_status = 'AWAITING_DEPOSIT'),
  b.created_at)
where b.booking_status = 'AWAITING_DEPOSIT';

alter table public.service_bookings
  add check (booking_status <> 'AWAITING_DEPOSIT' or
    (deposit_hold_expires_at is not null and isfinite(deposit_hold_expires_at)));
create index booking_deposit_hold_due_idx on public.service_bookings (deposit_hold_expires_at, id)
  where booking_status = 'AWAITING_DEPOSIT';

create function private.set_booking_deposit_deadline() returns trigger
language plpgsql set search_path = '' as $$
declare
  ttl integer;
  entered_at timestamptz;
begin
  if new.booking_status <> 'AWAITING_DEPOSIT' then return new; end if;
  if tg_op = 'UPDATE' and old.booking_status = 'AWAITING_DEPOSIT' then return new; end if;
  if new.deposit_hold_expires_at is not null then return new; end if;
  if tg_op = 'UPDATE' then
    select min(r.hold_expires_at) into new.deposit_hold_expires_at
    from public.resource_reservations r
    where r.source_type = 'BOOKING_ALLOCATION' and r.source_id = new.id
      and r.reservation_kind = 'TEMP_HOLD' and r.reservation_status = 'ACTIVE';
    if new.deposit_hold_expires_at is not null then return new; end if;
    entered_at := clock_timestamp();
  else
    entered_at := now();
  end if;
  select (value #>> '{}')::integer into ttl from public.app_config
    where key = 'hold_ttl_minutes' and value_type = 'number';
  new.deposit_hold_expires_at := entered_at + make_interval(mins => coalesce(ttl, 60));
  return new;
end $$;
create trigger booking_deposit_deadline
  before insert or update of booking_status on public.service_bookings
  for each row execute function private.set_booking_deposit_deadline();

-- Only the authoritative sweep may grant the one-version exception.
create table private.booking_deposit_expiries (
  booking_id uuid primary key references public.service_bookings(id),
  prior_version integer not null check (prior_version > 0)
);
alter table private.booking_deposit_expiries enable row level security;
revoke all on private.booking_deposit_expiries from public, anon, authenticated, service_role, edge_command;

-- The caller holds the booking, source and applicable resource locks.
create function command._expire_booking_deposit_hold(b public.service_bookings, p_swept boolean)
returns integer language plpgsql set search_path = '' as $$
begin
  update public.resource_reservations
  set reservation_status = 'EXPIRED'
  where source_type = 'BOOKING_ALLOCATION' and source_id = b.id
    and reservation_kind = 'TEMP_HOLD' and reservation_status = 'ACTIVE';
  update public.service_bookings set booking_status = 'EXPIRED', version = version + 1 where id = b.id;
  if p_swept then
    insert into private.booking_deposit_expiries (booking_id, prior_version) values (b.id, b.version);
  end if;
  insert into public.booking_events (booking_id, event_type, from_status, to_status, actor_kind)
    values (b.id, 'DEPOSIT_HOLD_EXPIRED', 'AWAITING_DEPOSIT', 'EXPIRED', 'SYSTEM');
  perform command._audit(gen_random_uuid(), null, 'SYSTEM', 'DEPOSIT_HOLD_EXPIRED', 'booking',
    b.id, null, null, jsonb_build_object('state', 'AWAITING_DEPOSIT', 'version', b.version),
    jsonb_build_object('state', 'EXPIRED', 'version', b.version + 1));
  perform command._outbox('booking.expired', 'booking', b.id,
    jsonb_build_object('booking_id', b.id, 'brand_id', b.brand_id, 'status', 'EXPIRED'));
  return b.version + 1;
end $$;

create function command.expire_due_booking_holds() returns integer
language plpgsql security definer set search_path = '' as $$
declare
  cutoff timestamptz := clock_timestamp();
  due_ids uuid[];
  booking_id uuid;
  b public.service_bookings%rowtype;
begin
  select array_agg(d.id order by d.id) into due_ids from (
    select id from public.service_bookings
    where booking_status = 'AWAITING_DEPOSIT' and deposit_hold_expires_at <= cutoff
    order by deposit_hold_expires_at, id limit 100 for update skip locked
  ) d;
  if due_ids is null then return 0; end if;
  foreach booking_id in array due_ids loop
    perform command._lock_reservation_source('BOOKING_ALLOCATION', booking_id);
  end loop;
  perform command._lock_reservation_scope(array(
    select distinct r.resource_id from public.resource_reservations r
    where r.source_type = 'BOOKING_ALLOCATION' and r.source_id = any(due_ids)
      and r.reservation_kind = 'TEMP_HOLD' and r.reservation_status = 'ACTIVE'
    order by r.resource_id));
  for b in select * from public.service_bookings where id = any(due_ids) loop
    perform command._expire_booking_deposit_hold(b, true);
  end loop;
  return cardinality(due_ids);
end $$;

-- Null means the deposit was recorded after expiry. The caller commits the
-- receipt and returns its replayable domain error.
create function command._confirm_deposit_hold(b public.service_bookings)
returns text language plpgsql set search_path = '' as $$
declare
  resources uuid[];
  converted jsonb;
  checked_at timestamptz;
begin
  perform command._lock_reservation_source('BOOKING_ALLOCATION', b.id);
  resources := array(
    select distinct a.resource_id from public.booking_item_allocations a
    join public.booking_items i on i.id = a.booking_item_id
    where i.booking_id = b.id order by a.resource_id);
  -- The caller's shared catalog lock also serializes branch-wide blocks for
  -- services without resources.
  perform command._lock_reservation_scope(resources);
  if b.deposit_hold_expires_at <= clock_timestamp() then return null; end if;
  if cardinality(resources) > 0 then
    converted := command._consume_hold('BOOKING_ALLOCATION', b.id);
    if converted->>'state' = 'HOLD_EXPIRED' then return null; end if;
    update public.booking_item_allocations a
      set resource_reservation_id = (r.entry->>'reservation_id')::uuid
    from jsonb_array_elements(converted->'reservations') r(entry)
    where a.resource_reservation_id = (r.entry->>'previous_reservation_id')::uuid
      and exists (select 1 from public.booking_items i where i.id = a.booking_item_id and i.booking_id = b.id);
    if exists (
      select 1 from public.booking_item_allocations a
      join public.booking_items i on i.id = a.booking_item_id
      left join public.resource_reservations r on r.id = a.resource_reservation_id
        and r.source_type = 'BOOKING_ALLOCATION' and r.source_id = b.id
        and r.reservation_kind = 'CONFIRMED_BOOKING' and r.reservation_status = 'ACTIVE'
      where i.booking_id = b.id and r.id is null
    ) then
      perform public.raise_command_error('ILLEGAL_TRANSITION', 'NO_ACTIVE_HOLD');
    end if;
  end if;
  checked_at := clock_timestamp();
  if not exists (select 1 from public.branches where id = b.branch_id and status = 'ACTIVE')
    or not exists (select 1 from public.booking_items where booking_id = b.id)
    or exists (
      select 1 from public.booking_item_allocations a
      join public.booking_items i on i.id = a.booking_item_id
      where i.booking_id = b.id and a.reserved_start_at <= checked_at
    )
    or exists (
      select 1 from public.booking_items i
      cross join lateral (
        select i.start_at - make_interval(mins => coalesce((i.service_snapshot->>'prep_buffer_min')::integer, 0)
                 + coalesce((i.service_snapshot->>'travel_buffer_min')::integer, 0)) as occupied_start,
               i.end_at + make_interval(mins => coalesce((i.service_snapshot->>'cleanup_buffer_min')::integer, 0)
                 + coalesce((i.service_snapshot->>'travel_buffer_min')::integer, 0)) as occupied_end
      ) slot
      where i.booking_id = b.id and (slot.occupied_start <= checked_at or exists (
        select 1 from public.time_blocks t where t.branch_id = b.branch_id and t.resource_id is null
          and t.start_at < slot.occupied_end and slot.occupied_start < t.end_at))
    )
  then
    perform public.raise_command_error('SLOT_UNAVAILABLE', 'SLOT_UNAVAILABLE');
  end if;
  return 'CONFIRMED';
end $$;

create function command._booking_payment_event(req jsonb, p_scope text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  actor uuid := command._require_authenticated_actor(p_scope);
  payload jsonb := req->'payload';
  target_event text := payload->>'event';
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  rid uuid;
  idem uuid;
  target uuid;
  dispute uuid;
  expected_number numeric;
  expected integer;
  fingerprint text;
  result jsonb;
  b public.service_bookings%rowtype;
  d public.booking_deposits%rowtype;
  prior_sweep integer;
  was_late boolean := false;
  next_booking text;
  event_name text;
  actor_kind text;
  aid uuid;
  event_at timestamptz;
begin
  if jsonb_typeof(req) is distinct from 'object'
    or req - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
    or req->>'command' is distinct from p_scope
    or coalesce(req->>'request_id', '') !~* uuid_pattern
    or coalesce(req->>'idempotency_key', '') !~* uuid_pattern
    or coalesce(req->>'aggregate_id', '') !~* uuid_pattern
    or jsonb_typeof(req->'expected_version') is distinct from 'number'
    or jsonb_typeof(payload) is distinct from 'object'
  then perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMAND_ENVELOPE'); end if;
  expected_number := (req->>'expected_version')::numeric;
  if expected_number < 1 or expected_number > 2147483647 or expected_number <> trunc(expected_number) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPECTED_VERSION');
  end if;
  if target_event is null or (
    p_scope = 'booking.depositEvent' and (
      target_event not in ('INSTRUCTIONS_SHOWN','MARKED_SENT','VERIFIED_MANUALLY','FAILED_OR_DISPUTED')
      or payload - array['event','reference'] <> '{}'::jsonb
      or (payload ? 'reference' and (target_event <> 'MARKED_SENT'
        or jsonb_typeof(payload->'reference') is distinct from 'string'
        or char_length(payload->>'reference') > 60))
    )
  ) or (
    p_scope = 'booking.refundEvent' and (
      target_event not in ('REFUND_PENDING','REFUNDED')
      or payload - array['event','dispute_id'] <> '{}'::jsonb
      or (payload ? 'dispute_id' and coalesce(payload->>'dispute_id', '') !~* uuid_pattern)
    )
  ) then perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_PAYMENT_EVENT'); end if;

  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  target := (req->>'aggregate_id')::uuid;
  dispute := (payload->>'dispute_id')::uuid;
  expected := expected_number::integer;
  fingerprint := encode(sha256(convert_to(jsonb_build_object(
    'aggregate_id', target, 'expected_version', expected, 'payload', payload)::text, 'UTF8')), 'hex');
  result := command._idempotency_begin(actor, p_scope, idem, fingerprint);
  perform 1 from public.profiles where user_id = actor for no key update;
  perform command._assert_active_actor(actor);
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  select * into b from public.service_bookings where id = target;
  if not found then perform public.raise_command_error('NOT_FOUND', 'BOOKING_NOT_FOUND'); end if;

  if target_event = 'REFUNDED' and dispute is not null then
    perform command._require_admin(p_scope, 'MODERATION_DECIDE', false);
    actor_kind := 'ADMIN';
  elsif target_event in ('INSTRUCTIONS_SHOWN','MARKED_SENT')
    or (target_event in ('FAILED_OR_DISPUTED','REFUNDED') and b.client_user_id = actor)
  then
    if b.client_user_id is distinct from actor then
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'BOOKING_CLIENT_REQUIRED');
    end if;
    actor_kind := 'CLIENT';
  else
    perform command._lock_media_authorization(actor, 'BRAND', b.brand_id);
    if not command._catalog_can(actor, b.brand_id, b.branch_id, 'DEPOSITS_VERIFY') then
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'DEPOSITS_VERIFY_REQUIRED');
    end if;
    actor_kind := 'BRAND';
  end if;
  if result is not null then return result; end if;

  select * into strict b from public.service_bookings where id = target for update;
  select * into strict d from public.booking_deposits where booking_id = b.id for update;
  if b.booking_status = 'EXPIRED' and target_event = 'VERIFIED_MANUALLY' then
    select e.prior_version into prior_sweep from private.booking_deposit_expiries e
      where e.booking_id = b.id;
  end if;
  if b.version <> expected and not coalesce(prior_sweep = expected and b.version - prior_sweep = 1, false) then
    perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
  end if;
  next_booking := b.booking_status;

  case target_event
    when 'INSTRUCTIONS_SHOWN', 'MARKED_SENT' then
      if b.booking_status <> 'AWAITING_DEPOSIT' or d.deposit_status <> 'REQUIRED'
        and not (d.deposit_status = 'INSTRUCTIONS_SHOWN' and target_event = 'MARKED_SENT')
      then perform public.raise_command_error('ILLEGAL_TRANSITION', 'INVALID_DEPOSIT_STATE'); end if;
      if b.deposit_hold_expires_at <= clock_timestamp() then
        perform public.raise_command_error('HOLD_EXPIRED', 'HOLD_EXPIRED');
      end if;
    when 'VERIFIED_MANUALLY' then
      if d.deposit_status not in ('REQUIRED','INSTRUCTIONS_SHOWN','MARKED_SENT')
        or (b.booking_status <> 'AWAITING_DEPOSIT' and prior_sweep is null)
      then perform public.raise_command_error('ILLEGAL_TRANSITION', 'INVALID_DEPOSIT_STATE'); end if;
      if b.booking_status = 'AWAITING_DEPOSIT' then
        next_booking := command._confirm_deposit_hold(b);
        if next_booking is null then
          b.version := command._expire_booking_deposit_hold(b, false);
          next_booking := 'EXPIRED';
        else
          insert into public.booking_events
            (booking_id, event_type, from_status, to_status, actor_user_id, actor_kind, request_id)
          values (b.id, 'BOOKING_CONFIRMED', b.booking_status, next_booking, actor, actor_kind, rid);
          perform command._outbox('booking.confirmed', 'booking', b.id,
            jsonb_build_object('booking_id', b.id, 'brand_id', b.brand_id, 'status', next_booking));
        end if;
      end if;
      was_late := next_booking = 'EXPIRED';
    when 'FAILED_OR_DISPUTED' then
      if d.deposit_status <> 'MARKED_SENT' then
        perform public.raise_command_error('ILLEGAL_TRANSITION', 'INVALID_DEPOSIT_STATE');
      end if;
      insert into public.booking_disputes (booking_id, opened_by, dispute_status, reason_code)
        values (b.id, actor, 'OPEN', 'DEPOSIT_DISPUTED') returning id into dispute;
    when 'REFUND_PENDING' then
      if d.deposit_status not in ('VERIFIED_MANUALLY','FAILED_OR_DISPUTED') then
        perform public.raise_command_error('ILLEGAL_TRANSITION', 'INVALID_DEPOSIT_STATE');
      end if;
      if dispute is null then
        perform 1 from public.policies p
          where p.id = b.policy_id and p.version = b.policy_version
            and b.booking_status in ('CANCELLED_BY_CLIENT','CANCELLED_BY_BUSINESS')
            and p.refund_rules #> array['on_cancellation', b.booking_status] = 'true'::jsonb;
        if not found then perform public.raise_command_error('ILLEGAL_TRANSITION', 'REFUND_NOT_DUE'); end if;
      end if;
    when 'REFUNDED' then
      if d.deposit_status <> 'REFUND_PENDING' then
        perform public.raise_command_error('ILLEGAL_TRANSITION', 'INVALID_DEPOSIT_STATE');
      end if;
      if actor_kind = 'ADMIN' and d.refund_dispute_id is distinct from dispute then
        perform public.raise_command_error('FORBIDDEN_SCOPE', 'REFUND_DISPUTE_REQUIRED');
      end if;
  end case;
  if p_scope = 'booking.refundEvent' and dispute is not null then
    perform 1 from public.booking_disputes bd
      where bd.id = dispute and bd.booking_id = b.id and bd.dispute_status = 'RESOLVED'
        and bd.resolution_code = 'REFUND_DUE' and bd.resolved_by is not null and bd.resolved_at is not null
      for share;
    if not found then perform public.raise_command_error('ILLEGAL_TRANSITION', 'REFUND_NOT_DUE'); end if;
  end if;

  event_at := clock_timestamp();
  event_name := case target_event
    when 'REFUND_PENDING' then 'REFUND_PENDING'
    when 'REFUNDED' then case actor_kind when 'BRAND' then 'REFUND_MARKED_SENT'
      when 'CLIENT' then 'REFUND_ACKNOWLEDGED' else 'REFUND_CLOSED_BY_MODERATION' end
    else 'DEPOSIT_' || target_event end;
  update public.booking_deposits set
    deposit_status = target_event, version = version + 1,
    marked_sent_at = case when target_event = 'MARKED_SENT' then event_at else marked_sent_at end,
    payment_reference = case when target_event = 'MARKED_SENT' then payload->>'reference' else payment_reference end,
    verified_by = case when target_event = 'VERIFIED_MANUALLY' then actor else verified_by end,
    verified_at = case when target_event = 'VERIFIED_MANUALLY' then event_at else verified_at end,
    refund_dispute_id = case when target_event = 'REFUND_PENDING' then dispute else refund_dispute_id end
  where booking_id = b.id;
  update public.service_bookings set booking_status = next_booking, version = version + 1,
    review_eligible_at = case when target_event = 'FAILED_OR_DISPUTED' then null else review_eligible_at end
  where id = b.id;
  insert into public.booking_events
    (booking_id, event_type, from_status, to_status, actor_user_id, actor_kind, request_id)
  values (b.id, event_name, d.deposit_status, target_event, actor, actor_kind, rid);
  aid := command._audit(rid, actor, case when actor_kind = 'ADMIN' then 'ADMIN' else 'USER' end,
    event_name, 'booking', b.id, null, null, jsonb_build_object('state', d.deposit_status, 'version', b.version),
    jsonb_build_object('state', target_event, 'booking_status', next_booking, 'version', b.version + 1));
  perform command._outbox('booking.' || lower(event_name), 'booking', b.id,
    jsonb_build_object('booking_id', b.id, 'brand_id', b.brand_id, 'deposit_status', target_event, 'status', next_booking));
  result := case when was_late then jsonb_build_object(
    'error', jsonb_build_object('code','HOLD_EXPIRED','message_key','HOLD_EXPIRED','retryable',false),
    'next_action','REBOOK_OR_REFUND')
  else jsonb_build_object('request_id', rid, 'entity_id', b.id, 'state', target_event,
    'version', b.version + 1, 'next_action', null, 'audit_event_id', aid) end;
  perform command._idempotency_end(actor, p_scope, idem, result);
  return result;
end $$;

create function command.booking_deposit_event(req jsonb) returns jsonb
language sql security definer set search_path = '' as $$
  select command._booking_payment_event(req, 'booking.depositEvent')
$$;
create function command.booking_refund_event(req jsonb) returns jsonb
language sql security definer set search_path = '' as $$
  select command._booking_payment_event(req, 'booking.refundEvent')
$$;
revoke all on function private.set_booking_deposit_deadline(),
  command._expire_booking_deposit_hold(public.service_bookings,boolean), command.expire_due_booking_holds(),
  command._confirm_deposit_hold(public.service_bookings), command._booking_payment_event(jsonb,text),
  command.booking_deposit_event(jsonb), command.booking_refund_event(jsonb)
  from public, anon, authenticated, service_role, edge_command;
grant execute on function command.booking_deposit_event(jsonb), command.booking_refund_event(jsonb) to edge_command;
