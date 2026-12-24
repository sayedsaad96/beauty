alter table public.booking_disputes
  add column review_started_at timestamptz,
  add column resolution_reason text;

create index booking_active_disputes_idx on public.booking_disputes(booking_id,created_at,id)
  where dispute_status in ('OPEN','UNDER_REVIEW');
create index collaboration_active_disputes_idx on public.agreement_disputes(created_at,id)
  where dispute_status in ('OPEN','UNDER_REVIEW');

-- Only role labels leave this projection. Contact info, external delivery
-- links and payment references stay in their existing access paths.
create function private.admin_dispute_cases()
returns table(kind text,id uuid,aggregate_id uuid,status text,aggregate_status text,version integer,
  opened_by_party text,reason_code text,resolution_code text,resolution_reason text,
  created_at timestamptz,review_started_at timestamptz,resolved_at timestamptz)
language sql stable set search_path='' as $$
  select 'BOOKING',d.id,b.id,d.dispute_status,b.booking_status,b.version,
    case when d.opened_by=b.client_user_id then 'CLIENT' else 'BRAND' end,
    d.reason_code,d.resolution_code,d.resolution_reason,d.created_at,d.review_started_at,d.resolved_at
  from public.booking_disputes d join public.service_bookings b on b.id=d.booking_id
  union all
  select 'COLLABORATION',d.id,a.id,d.dispute_status::text,a.agreement_status::text,a.version,
    case when d.opened_by=a.model_user_id then 'MODEL' else 'BRAND' end,
    d.reason_code,d.resolution_code,d.resolution_reason,d.created_at,d.review_started_at,d.resolved_at
  from public.agreement_disputes d join public.collaboration_agreements a on a.id=d.agreement_id;
$$;

create function authz._admin_disputes()
returns table(kind text,id uuid,aggregate_id uuid,status text,aggregate_status text,version integer,
  opened_by_party text,reason_code text,created_at timestamptz,age_seconds bigint,
  escalation_at timestamptz,escalation_due boolean)
language sql stable security definer set search_path='' as $$
  select d.kind,d.id,d.aggregate_id,d.status,d.aggregate_status,d.version,d.opened_by_party,d.reason_code,
    d.created_at,greatest(0,floor(extract(epoch from statement_timestamp()-d.created_at)))::bigint,
    deadline.at,coalesce(deadline.at<=statement_timestamp(),false)
  from private.admin_dispute_cases() d
  cross join lateral (select case when d.kind='COLLABORATION' then
    d.created_at+make_interval(days=>command._brand_trust_config('collab_dispute_escalation_days',30,0)) end as at) deadline
  where d.status in ('OPEN','UNDER_REVIEW')
    and (select authz.auth_admin_can('MODERATION_DECIDE') and authz.auth_is_active());
$$;
create view public.v_admin_disputes with (security_invoker=true) as
select * from authz._admin_disputes();

create function authz._admin_dispute_detail(p_kind text,p_dispute_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  dispute record;
  payments jsonb;
  deliverables jsonb := '[]';
  timeline jsonb;
  payment_status text;
  fulfillment_status text;
begin
  if not (authz.auth_admin_can('MODERATION_DECIDE') and authz.auth_is_active()) then return null; end if;
  select * into dispute from private.admin_dispute_cases() d where d.kind=p_kind and d.id=p_dispute_id;
  if not found then return null; end if;
  if p_kind='BOOKING' then
    select d.deposit_status into payment_status from public.booking_deposits d where d.booking_id=dispute.aggregate_id;
    select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at,e.id),'[]') into payments from (
      select e.id,e.event_type,e.to_status,e.actor_kind,e.created_at
      from public.booking_events e where e.booking_id=dispute.aggregate_id
        and (starts_with(e.event_type,'DEPOSIT_') or starts_with(e.event_type,'REFUND_'))
      order by e.created_at desc,e.id desc limit 100
    ) e;
    select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at,e.id),'[]') into timeline from (
      select e.id,e.event_type,e.from_status,e.to_status,e.actor_kind,e.reason_code,e.created_at
      from public.booking_events e where e.booking_id=dispute.aggregate_id
      order by e.created_at desc,e.id desc limit 100
    ) e;
  else
    select p.payment_status::text into payment_status from public.agreement_payment_summaries p
    where p.agreement_id=dispute.aggregate_id;
    select f.fulfillment_status::text into fulfillment_status from public.agreement_fulfillments f
    where f.agreement_id=dispute.aggregate_id;
    select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at,e.id),'[]') into payments from (
      select e.id,e.event_type,e.installment_no,e.amount,e.created_at
      from public.agreement_payment_events e where e.agreement_id=dispute.aggregate_id
      order by e.created_at desc,e.id desc limit 100
    ) e;
    select coalesce(jsonb_agg(to_jsonb(d) order by d.due_at,d.id),'[]') into deliverables from (
      select d.id,d.deliverable_type,d.quantity,d.owed_by,d.deliverable_status,d.due_at,d.submitted_at,d.received_at
      from public.collaboration_deliverables d where d.agreement_id=dispute.aggregate_id
      order by d.due_at,d.id limit 100
    ) d;
    select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at,e.id),'[]') into timeline from (
      select e.id,e.event_type,e.created_at
      from public.fulfillment_events e where e.agreement_id=dispute.aggregate_id
      order by e.created_at desc,e.id desc limit 100
    ) e;
  end if;
  return to_jsonb(dispute) || jsonb_build_object(
    'parties',case when p_kind='BOOKING' then jsonb_build_array('CLIENT','BRAND') else jsonb_build_array('MODEL','BRAND') end,
    'payments',payments,'payment_status',payment_status,'fulfillment_status',fulfillment_status,
    'deliverables',deliverables,'timeline',timeline);
end;
$$;
create function public.admin_dispute_detail(p_kind text,p_dispute_id uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select authz._admin_dispute_detail(p_kind,p_dispute_id);
$$;
revoke all on function private.admin_dispute_cases(),authz._admin_disputes(),
  authz._admin_dispute_detail(text,uuid),public.admin_dispute_detail(text,uuid)
  from public,anon,authenticated,service_role,edge_command;
revoke all on public.v_admin_disputes from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_disputes(),authz._admin_dispute_detail(text,uuid),public.admin_dispute_detail(text,uuid)
  to authenticated;
grant select on public.v_admin_disputes to authenticated;

create function command.admin_resolve_booking_dispute(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.resolveBookingDispute';
  actor uuid := command._require_admin(scope,'MODERATION_DECIDE',true);
  p jsonb := req->'payload';
  action text := p->>'action';
  reason text := btrim(p->>'reason_text');
  resolution text := p->>'resolution_code';
  target uuid;
  dispute_id uuid;
  req_id uuid;
  idem uuid;
  expected integer;
  booking public.service_bookings%rowtype;
  dispute public.booking_disputes%rowtype;
  state text;
  event_name text;
  checked_at timestamptz;
  review_eligible_at timestamptz;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from scope or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or jsonb_typeof(req->'expected_version') is distinct from 'number'
    or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,9}$'
    or p-array['dispute_id','action','reason_text','resolution_code']<>'{}'
    or jsonb_typeof(p->'dispute_id') is distinct from 'string'
    or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(reason) not between 1 and 1000
    or coalesce(action,'') not in ('START_REVIEW','RESOLVE')
    or (action='START_REVIEW' and p ? 'resolution_code')
    or (action='RESOLVE' and coalesce(resolution,'') not in
      ('UPHELD_CLIENT','UPHELD_BRAND','MUTUAL','WITHDRAWN','INSUFFICIENT_EVIDENCE','REFUND_DUE')) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING_DISPUTE_REQUEST');
  end if;
  target := (req->>'aggregate_id')::uuid;
  dispute_id := (p->>'dispute_id')::uuid;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  expected := (req->>'expected_version')::integer;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));

  -- Match the existing booking lifecycle and payment commands' lock order.
  perform pg_advisory_xact_lock_shared(73024002);
  select * into booking from public.service_bookings b where b.id=target for update;
  if not found then perform public.raise_command_error('NOT_FOUND','BOOKING_NOT_FOUND'); end if;
  select * into dispute from public.booking_disputes d where d.booking_id=target and d.id=dispute_id for update;
  if not found then perform public.raise_command_error('NOT_FOUND','BOOKING_DISPUTE_NOT_FOUND'); end if;
  if actor in (dispute.opened_by,booking.client_user_id,booking.created_by_user_id)
    or exists (select 1 from public.brand_memberships m where m.brand_id=booking.brand_id and m.user_id=actor and m.status='ACTIVE') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','DISPUTE_PARTY_CANNOT_DECIDE');
  end if;
  if result is not null then return result; end if;
  if booking.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  checked_at := clock_timestamp();
  if action='START_REVIEW' then
    if dispute.dispute_status<>'OPEN' then
      perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_DISPUTE_NOT_OPEN');
    end if;
    state := 'UNDER_REVIEW';
    event_name := 'BOOKING_DISPUTE_REVIEW_STARTED';
    update public.booking_disputes set dispute_status=state,review_started_at=checked_at
    where id=dispute.id;
  else
    if dispute.dispute_status<>'UNDER_REVIEW' then
      perform public.raise_command_error('ILLEGAL_TRANSITION','BOOKING_DISPUTE_NOT_UNDER_REVIEW');
    end if;
    if resolution='REFUND_DUE' then
      perform 1 from public.booking_deposits d where d.booking_id=booking.id and d.amount_snapshot>0
        and d.deposit_status in ('VERIFIED_MANUALLY','FAILED_OR_DISPUTED') for share;
      if not found then perform public.raise_command_error('ILLEGAL_TRANSITION','REFUND_NOT_DUE'); end if;
    end if;
    state := case when resolution='INSUFFICIENT_EVIDENCE' then 'REJECTED' else 'RESOLVED' end;
    event_name := 'BOOKING_DISPUTE_RESOLVED';
    update public.booking_disputes set dispute_status=state,resolution_code=resolution,resolution_reason=reason,
      resolved_by=actor,resolved_at=checked_at where id=dispute.id;
  end if;

  update public.service_bookings b set version=b.version+1 where b.id=booking.id;
  review_eligible_at := command._recompute_review_eligibility(booking.id);
  insert into public.booking_events(booking_id,event_type,from_status,to_status,actor_user_id,actor_kind,
    reason_code,request_id,created_at)
  values (booking.id,event_name,dispute.dispute_status,state,actor,'ADMIN',resolution,req_id,checked_at);
  audit_id := command._audit(req_id,actor,'ADMIN',scope,'booking',booking.id,resolution,reason,
    jsonb_build_object('dispute_id',dispute.id,'state',dispute.dispute_status,'version',booking.version),
    jsonb_strip_nulls(jsonb_build_object('dispute_id',dispute.id,'state',state,'version',booking.version+1,
      'review_eligible_at',review_eligible_at)));
  if action='RESOLVE' then
    perform command._outbox('booking.dispute_resolved','booking',booking.id,jsonb_build_object(
      'booking_id',booking.id,'brand_id',booking.brand_id,'status',booking.booking_status,
      'dispute_id',dispute.id,'resolution_code',resolution));
  end if;
  result := jsonb_build_object('request_id',req_id,'entity_id',booking.id,'state',state,'version',booking.version+1,
    'next_action',jsonb_strip_nulls(jsonb_build_object('dispute_id',dispute.id,
      'refund_suggested',case when state='RESOLVED' then resolution='REFUND_DUE' end))::text,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_BOOKING_DISPUTE_REQUEST');
  return null;
end;
$$;
revoke all on function command.admin_resolve_booking_dispute(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_resolve_booking_dispute(jsonb) to edge_command;

create or replace function command.admin_resolve_dispute(jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid := command._require_admin('admin.resolveDispute','MODERATION_DECIDE',true);
  target uuid;
begin
  if pg_input_is_valid($1->>'aggregate_id','uuid') then target := ($1->>'aggregate_id')::uuid; end if;
  if exists (
    select 1 from public.collaboration_agreements a join public.agreement_disputes d on d.agreement_id=a.id
    where a.id=target and d.id::text=lower($1->'payload'->>'dispute_id') and d.opened_by<>actor
      and (a.model_user_id=actor or exists (
        select 1 from public.brand_memberships m where m.brand_id=a.brand_id and m.user_id=actor and m.status='ACTIVE'
      ))
  ) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','DISPUTE_PARTY_CANNOT_DECIDE');
  end if;
  return command._collaboration_obligation($1,'admin.resolveDispute');
end;
$$;

-- The collaboration command already stores the reason with its outcome.
-- Include that reason in the append-only audit event in the same transaction.
create function private.audit_collaboration_dispute_reason()
returns trigger language plpgsql set search_path='' as $$
begin
  select d.resolution_code,d.resolution_reason into new.reason_code,new.reason_text
  from public.agreement_disputes d
  where d.id=(new.after->>'reference_id')::uuid and d.agreement_id=new.target_id and d.resolved_by=new.actor_user_id;
  return new;
end;
$$;
create trigger audit_collaboration_dispute_reason before insert on public.audit_events for each row
when (new.actor_kind='ADMIN' and new.action_code='admin.resolveDispute'
  and new.target_type='collaboration_agreement' and new.after->>'state' in ('RESOLVED','REJECTED'))
execute function private.audit_collaboration_dispute_reason();
revoke all on function private.audit_collaboration_dispute_reason() from public,anon,authenticated,service_role,edge_command;
