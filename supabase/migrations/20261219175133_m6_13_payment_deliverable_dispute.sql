alter table public.agreement_disputes
  add column affects_capacity boolean not null default false,
  add column reason_text text,
  add column deliverable_id uuid references public.collaboration_deliverables(id),
  add column review_started_by uuid references auth.users(id),
  add column review_started_at timestamptz,
  add column resolution_reason text;

create or replace function authz._agreement_disputes()
returns setof public.agreement_disputes language sql stable security definer set search_path = '' as $$
  select d.* from public.agreement_disputes d
  where authz._agreement_reader(d.agreement_id)
    or (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
create or replace view public.v_agreement_disputes with (security_invoker = true)
as select * from authz._agreement_disputes();

create function command._recompute_fulfillment(
  p_agreement uuid, p_session public.session_status, p_actor uuid, p_closed_dispute boolean default false
) returns public.fulfillment_status language plpgsql set search_path = '' as $$
declare
  before_state public.fulfillment_status;
  next_state public.fulfillment_status;
begin
  select f.fulfillment_status into before_state
  from public.agreement_fulfillments f where f.agreement_id = p_agreement for update;
  if not found then return null; end if;
  next_state := before_state;
  if exists (select 1 from public.agreement_disputes d where d.agreement_id = p_agreement
    and d.dispute_status in ('OPEN','UNDER_REVIEW')) then
    next_state := 'DISPUTED';
  elsif p_closed_dispute then
    next_state := 'CLOSED_BY_RESOLUTION';
  elsif p_session = 'SESSION_COMPLETED' and before_state in ('OPEN','DELIVERY_PENDING') then
    if exists (select 1 from public.collaboration_deliverables d where d.agreement_id = p_agreement
      and d.deliverable_status not in ('RECEIVED','WAIVED')) then
      next_state := 'DELIVERY_PENDING';
    elsif exists (select 1 from public.agreement_payment_summaries p where p.agreement_id = p_agreement
      and p.payment_status in ('RECEIVED_CONFIRMED','NOT_APPLICABLE')) then
      next_state := 'FULFILLED';
    end if;
  end if;
  if next_state <> before_state then
    update public.agreement_fulfillments
    set fulfillment_status = next_state, version = version + 1 where agreement_id = p_agreement;
    insert into public.fulfillment_events(agreement_id,event_type,actor_user_id)
    values (p_agreement,next_state::text,p_actor);
  end if;
  return next_state;
end;
$$;

create function command._collaboration_obligation_party(
  p_actor uuid, a public.collaboration_agreements, p_branch uuid, p_permission text
) returns text language sql stable set search_path = '' as $$
  select case
    when a.model_user_id = p_actor then 'MODEL'
    when exists (
      select 1 from public.brand_memberships m
      where m.user_id = p_actor and m.brand_id = a.brand_id and m.status = 'ACTIVE'
        and (m.member_role = 'OWNER' or (
          (p_branch is null or exists (select 1 from public.branches b
            where b.id = p_branch and b.brand_id = a.brand_id and b.status = 'ACTIVE'))
          and exists (select 1 from public.branch_permissions bp
            where bp.membership_id = m.id and (bp.branch_id is null or bp.branch_id = p_branch)
              and bp.permission::text = p_permission)
        ))
    ) then 'BRAND' end;
$$;

create function command._collaboration_obligation_request(req jsonb, p_scope text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  p jsonb := req->'payload';
  accepted_keys text[];
  key_name text;
  event_name text := p->>'event';
  decision text := p->>'decision';
  action text := p->>'action';
begin
  case p_scope
    when 'collaboration.paymentEvent' then accepted_keys := array['event','reason_text'];
    when 'collaboration.submitDeliverable' then accepted_keys := array['deliverable_id','url'];
    when 'collaboration.acknowledgeDeliverable' then accepted_keys := array['deliverable_id','decision','revision_note'];
    when 'collaboration.openDispute' then accepted_keys := array['reason_code','reason_text','affects_reviews','affects_capacity','deliverable_id'];
    when 'admin.resolveDispute' then accepted_keys := array['dispute_id','action','reason_text','resolution_code','agreement_outcome','request_refund'];
  end case;
  if jsonb_typeof(p) is distinct from 'object' or p - accepted_keys <> '{}'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_OBLIGATION_PAYLOAD');
  end if;
  foreach key_name in array array['reason_text','revision_note'] loop
    if p ? key_name and (jsonb_typeof(p->key_name) <> 'string'
      or p->>key_name !~ '[^[:space:]]' or char_length(p->>key_name) > 1000) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_OBLIGATION_REASON');
    end if;
  end loop;
  foreach key_name in array array['deliverable_id','dispute_id'] loop
    if p ? key_name and coalesce(p->>key_name,'') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_OBLIGATION_REFERENCE');
    end if;
  end loop;
  if p_scope = 'collaboration.paymentEvent' then
    if coalesce(event_name,'') not in ('MARKED_SENT','RECEIVED_CONFIRMED','DISPUTED','REFUNDED')
      or (event_name = 'DISPUTED' and not p ? 'reason_text') then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_PAYMENT_EVENT');
    end if;
  elsif p_scope = 'collaboration.submitDeliverable' then
    if not p ? 'deliverable_id' or char_length(coalesce(p->>'url','')) > 2048
      or coalesce(p->>'url','') !~ '^https://(\[[0-9A-Fa-f:]+\]|[A-Za-z0-9.-]+)(:[0-9]{1,5})?([/?#][^[:space:]\\]*)?$' then
      perform public.raise_command_error('VALIDATION_ERROR','HTTPS_DELIVERABLE_URL_REQUIRED');
    end if;
  elsif p_scope = 'collaboration.acknowledgeDeliverable' then
    if not p ? 'deliverable_id' or coalesce(decision,'') not in ('RECEIVED','REVISION_REQUESTED','WAIVED')
      or (decision = 'REVISION_REQUESTED' and not p ? 'revision_note') then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_DELIVERABLE_DECISION');
    end if;
  elsif p_scope = 'collaboration.openDispute' then
    if coalesce(p->>'reason_code','') !~ '^[A-Z][A-Z0-9_]{0,63}$'
      or p->>'reason_code' = 'PAYMENT_DISPUTED' or not p ? 'reason_text'
      or jsonb_typeof(p->'affects_reviews') is distinct from 'boolean'
      or jsonb_typeof(p->'affects_capacity') is distinct from 'boolean' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_DISPUTE_REASON');
    end if;
  elsif not p ? 'dispute_id' or coalesce(action,'') not in ('START_REVIEW','RESOLVE')
    or (action = 'START_REVIEW' and p - array['dispute_id','action'] <> '{}'::jsonb)
    or (action = 'RESOLVE' and (
      coalesce(p->>'resolution_code','') not in ('UPHELD_BRAND','UPHELD_MODEL','MUTUAL','WITHDRAWN','INSUFFICIENT_EVIDENCE')
      or not p ? 'reason_text' or (p ? 'agreement_outcome' and coalesce(p->>'agreement_outcome','') not in ('KEEP','CANCEL'))
      or (p ? 'request_refund' and jsonb_typeof(p->'request_refund') <> 'boolean')
    )) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_DISPUTE_RESOLUTION');
  end if;
  return p;
end;
$$;

create function command._collaboration_obligation(req jsonb, p_scope text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  r record;
  a public.collaboration_agreements%rowtype;
  s public.collaboration_sessions%rowtype;
  d public.collaboration_deliverables%rowtype;
  dispute public.agreement_disputes%rowtype;
  payment public.payment_status;
  fulfillment public.fulfillment_status;
  actor_party text;
  terms jsonb;
  p jsonb;
  state text;
  event_name text;
  reference_id uuid;
  audit_id uuid;
  receipt jsonb;
  is_staff boolean := p_scope = 'admin.resolveDispute';
  is_payment boolean := p_scope = 'collaboration.paymentEvent';
  opened_dispute boolean := false;
  closed_dispute boolean := false;
  cancel_agreement boolean;
  other_open_capacity boolean;
begin
  select * into r from command._collaboration_lifecycle_request(
    jsonb_set(req,'{payload}','{}',false),p_scope,array[]::text[],true
  );
  p := command._collaboration_obligation_request(req,p_scope);
  event_name := p->>'event';
  perform 1 from public.profiles where user_id = r.actor for no key update;
  if is_staff then
    perform command._require_admin(p_scope,'MODERATION_DECIDE',true);
  else
    perform command._assert_active_actor(r.actor);
  end if;
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  select * into a from public.collaboration_agreements where id = r.target_id;
  if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
  -- Match confirmation and M6-11: casting, session, agreement, then child rows.
  perform 1 from public.castings where id = a.casting_id for update;
  select * into strict s from public.collaboration_sessions where id = a.session_id for update;
  select * into strict a from public.collaboration_agreements where id = r.target_id for update;

  if is_staff then
    select * into dispute from public.agreement_disputes x where x.id = (p->>'dispute_id')::uuid and x.agreement_id = a.id;
    if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_DISPUTE_NOT_FOUND'); end if;
    if dispute.opened_by = r.actor then
      perform public.raise_command_error('FORBIDDEN_SCOPE','DISPUTE_REPORTER_CANNOT_DECIDE');
    end if;
  else
    actor_party := command._collaboration_obligation_party(r.actor,a,s.branch_id,
      case when is_payment then 'COLLAB_FINANCE_ACK' else 'COLLAB_CASTING_WRITE' end);
    if actor_party is null then perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_OBLIGATION_PERMISSION_REQUIRED'); end if;
    if is_payment then
      select v.terms->'compensation' into terms from public.agreement_versions v where v.id = a.confirmed_version_id;
      if actor_party is distinct from (terms->>(case when event_name in ('MARKED_SENT','REFUNDED') then 'payer' else 'payee' end)) then
        perform public.raise_command_error('FORBIDDEN_SCOPE','PAYMENT_PARTY_REQUIRED');
      end if;
    end if;
  end if;
  receipt := command._idempotency_begin(r.actor,p_scope,r.replay_key,
    encode(sha256(convert_to(jsonb_build_array(a.id,r.expected_version,p)::text,'UTF8')),'hex'));
  if receipt is not null then return receipt; end if;
  if a.version <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if a.confirmed_version_id is null or (a.agreement_status not in ('CONFIRMED','DISPUTED')
    and not (is_payment and event_name = 'REFUNDED')) then
    perform public.raise_command_error('ILLEGAL_TRANSITION','CONFIRMED_AGREEMENT_REQUIRED');
  end if;

  if is_payment then
    select payment_status into payment from public.agreement_payment_summaries where agreement_id = a.id;
    if (case event_name when 'MARKED_SENT' then payment is distinct from 'AWAITING_PAYMENT'
      when 'REFUNDED' then payment is distinct from 'REFUND_PENDING'
      else payment is distinct from 'MARKED_SENT' end) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','PAYMENT_TRANSITION_NOT_ALLOWED');
    end if;
    if event_name = 'DISPUTED' then
      insert into public.agreement_disputes(agreement_id,opened_by,reason_code,reason_text,affects_reviews)
      values (a.id,r.actor,'PAYMENT_DISPUTED',btrim(p->>'reason_text'),true) returning * into dispute;
      reference_id := dispute.id;
      opened_dispute := true;
    end if;
    insert into public.agreement_payment_events(agreement_id,event_type,amount,actor_user_id)
    values (a.id,event_name,(terms->>'amount')::numeric,r.actor);
    update public.agreement_payment_summaries
    set payment_status = event_name::public.payment_status, version = version + 1 where agreement_id = a.id;
    state := event_name;
  elsif p_scope in ('collaboration.submitDeliverable','collaboration.acknowledgeDeliverable') then
    select * into d from public.collaboration_deliverables
    where id = (p->>'deliverable_id')::uuid and agreement_id = a.id;
    if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_DELIVERABLE_NOT_FOUND'); end if;
    reference_id := d.id;
    if p_scope = 'collaboration.submitDeliverable' then
      if actor_party <> d.owed_by then perform public.raise_command_error('FORBIDDEN_SCOPE','DELIVERY_OWING_PARTY_REQUIRED'); end if;
      if d.deliverable_status not in ('AWAITING_DELIVERY','REVISION_REQUESTED') then
        perform public.raise_command_error('ILLEGAL_TRANSITION','DELIVERY_SUBMISSION_NOT_ALLOWED');
      end if;
      state := 'LINK_SUBMITTED';
      update public.collaboration_deliverables
      set deliverable_status = 'LINK_SUBMITTED', external_url = p->>'url', submitted_at = clock_timestamp(),
        revision_note = null, version = version + 1 where id = d.id;
    else
      if actor_party = d.owed_by then perform public.raise_command_error('FORBIDDEN_SCOPE','DELIVERY_RECEIVING_PARTY_REQUIRED'); end if;
      state := p->>'decision';
      if (state = 'WAIVED' and d.deliverable_status <> 'AWAITING_DELIVERY')
        or (state <> 'WAIVED' and d.deliverable_status <> 'LINK_SUBMITTED') then
        perform public.raise_command_error('ILLEGAL_TRANSITION','DELIVERY_DECISION_NOT_ALLOWED');
      end if;
      update public.collaboration_deliverables set deliverable_status = state::public.deliverable_status,
        received_at = case when state = 'RECEIVED' then clock_timestamp() end,
        revision_note = case when state = 'REVISION_REQUESTED' then btrim(p->>'revision_note') end,
        version = version + 1 where id = d.id;
    end if;
  elsif p_scope = 'collaboration.openDispute' then
    if p ? 'deliverable_id' then
      update public.collaboration_deliverables set deliverable_status = 'DISPUTED',version = version + 1
      where id = (p->>'deliverable_id')::uuid and agreement_id = a.id and deliverable_status <> 'DISPUTED' returning * into d;
      if not found then perform public.raise_command_error('ILLEGAL_TRANSITION','DELIVERABLE_DISPUTE_NOT_ALLOWED'); end if;
    end if;
    if exists (select 1 from public.agreement_disputes x where x.agreement_id = a.id
      and x.dispute_status in ('OPEN','UNDER_REVIEW') and x.reason_code = p->>'reason_code'
      and x.deliverable_id is not distinct from d.id) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','DISPUTE_ALREADY_OPEN');
    end if;
    insert into public.agreement_disputes(agreement_id,opened_by,reason_code,reason_text,
      affects_reviews,affects_capacity,deliverable_id)
    values (a.id,r.actor,p->>'reason_code',btrim(p->>'reason_text'),(p->>'affects_reviews')::boolean,
      (p->>'affects_capacity')::boolean,d.id) returning * into dispute;
    reference_id := dispute.id;
    opened_dispute := true;
    state := 'OPEN';
    if dispute.affects_capacity then a.agreement_status := 'DISPUTED'; end if;
  elsif p->>'action' = 'START_REVIEW' then
    if dispute.dispute_status <> 'OPEN' then
      perform public.raise_command_error('ILLEGAL_TRANSITION','DISPUTE_NOT_OPEN');
    end if;
    update public.agreement_disputes set dispute_status = 'UNDER_REVIEW',
      review_started_by = r.actor, review_started_at = clock_timestamp() where id = dispute.id;
    state := 'UNDER_REVIEW';
    reference_id := dispute.id;
  else
    if dispute.dispute_status <> 'UNDER_REVIEW' then
      perform public.raise_command_error('ILLEGAL_TRANSITION','DISPUTE_NOT_UNDER_REVIEW');
    end if;
    cancel_agreement := coalesce(p->>'agreement_outcome','KEEP') = 'CANCEL';
    if cancel_agreement and (not dispute.affects_capacity or p->>'resolution_code' = 'INSUFFICIENT_EVIDENCE'
      or exists (select 1 from public.agreement_disputes x where x.agreement_id = a.id and x.id <> dispute.id
        and x.dispute_status in ('OPEN','UNDER_REVIEW'))) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','DISPUTE_CANCELLATION_NOT_ALLOWED');
    end if;
    if coalesce((p->>'request_refund')::boolean,false) then
      if p->>'resolution_code' = 'INSUFFICIENT_EVIDENCE' then
        perform public.raise_command_error('ILLEGAL_TRANSITION','DISPUTE_REFUND_NOT_ALLOWED');
      end if;
      update public.agreement_payment_summaries set payment_status = 'REFUND_PENDING', version = version + 1
      where agreement_id = a.id and (payment_status = 'RECEIVED_CONFIRMED'
        or (payment_status = 'DISPUTED' and dispute.reason_code = 'PAYMENT_DISPUTED'));
      if not found then perform public.raise_command_error('ILLEGAL_TRANSITION','DISPUTE_REFUND_NOT_ALLOWED'); end if;
      insert into public.agreement_payment_events(agreement_id,event_type,amount,actor_user_id)
      select a.id,'REFUND_PENDING',(v.terms#>>'{compensation,amount}')::numeric,r.actor
      from public.agreement_versions v where v.id = a.confirmed_version_id;
    end if;
    state := case when p->>'resolution_code' = 'INSUFFICIENT_EVIDENCE' then 'REJECTED' else 'RESOLVED' end;
    update public.agreement_disputes set dispute_status = state::public.dispute_status,
      resolution_code = p->>'resolution_code', resolved_by = r.actor, resolved_at = clock_timestamp(),
      resolution_reason = btrim(p->>'reason_text') where id = dispute.id;
    reference_id := dispute.id;
    closed_dispute := true;
    select exists (select 1 from public.agreement_disputes x where x.agreement_id = a.id and x.affects_capacity
      and x.dispute_status in ('OPEN','UNDER_REVIEW')) into other_open_capacity;
    if cancel_agreement then
      a.agreement_status := 'CANCELLED';
      update public.model_busy_slots set status = 'RELEASED' where agreement_id = a.id and status = 'ACTIVE';
      if not exists (select 1 from public.collaboration_agreements x where x.session_id = s.id and x.id <> a.id
        and command._agreement_occupies_seat(x)) then
        perform command._release_reservations('SESSION_REQUIREMENT',s.id,'RELEASED');
      end if;
    elsif dispute.affects_capacity and a.agreement_status = 'DISPUTED' and not other_open_capacity then
      a.agreement_status := 'CONFIRMED';
    end if;
  end if;

  update public.collaboration_agreements set agreement_status = a.agreement_status,version = version + 1
  where id = a.id returning * into a;
  fulfillment := command._recompute_fulfillment(a.id,s.session_status,r.actor,closed_dispute);
  audit_id := command._audit(r.request_id,r.actor,case when is_staff then 'ADMIN' else 'USER' end,
    p_scope,'collaboration_agreement',a.id,null,null,null,jsonb_build_object(
      'version',a.version,'state',state,'reference_id',reference_id,'fulfillment_status',fulfillment,
      'agreement_status',a.agreement_status,'resolution_code',p->>'resolution_code'));
  if opened_dispute or closed_dispute then
    perform command._outbox(case when opened_dispute then 'collaboration.dispute_opened' else 'collaboration.dispute_resolved' end,
      'collaboration_agreement',a.id,jsonb_build_object('audit_event_id',audit_id,'dispute_id',reference_id));
  end if;
  receipt := jsonb_build_object('request_id',r.request_id,'entity_id',a.id,'state',state,'version',a.version,
    'next_action',jsonb_strip_nulls(jsonb_build_object('reference_id',reference_id,'fulfillment_status',fulfillment,
      'payment_wording',case when is_payment then 'إقرار يدوي' end))::text,'audit_event_id',audit_id);
  perform command._idempotency_end(r.actor,p_scope,r.replay_key,receipt);
  return receipt;
end;
$$;

create function command.collaboration_payment_event(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collaboration_obligation($1,'collaboration.paymentEvent') $$;
create function command.collaboration_submit_deliverable(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collaboration_obligation($1,'collaboration.submitDeliverable') $$;
create function command.collaboration_acknowledge_deliverable(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collaboration_obligation($1,'collaboration.acknowledgeDeliverable') $$;
create function command.collaboration_open_dispute(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collaboration_obligation($1,'collaboration.openDispute') $$;
create function command.admin_resolve_dispute(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collaboration_obligation($1,'admin.resolveDispute') $$;

revoke all on function command._recompute_fulfillment(uuid,public.session_status,uuid,boolean),
  command._collaboration_obligation_party(uuid,public.collaboration_agreements,uuid,text),
  command._collaboration_obligation_request(jsonb,text), command._collaboration_obligation(jsonb,text),
  command.collaboration_payment_event(jsonb), command.collaboration_submit_deliverable(jsonb),
  command.collaboration_acknowledge_deliverable(jsonb), command.collaboration_open_dispute(jsonb),
  command.admin_resolve_dispute(jsonb) from public,anon,authenticated,service_role,edge_command,edge_verification;
grant execute on function command.collaboration_payment_event(jsonb), command.collaboration_submit_deliverable(jsonb),
  command.collaboration_acknowledge_deliverable(jsonb), command.collaboration_open_dispute(jsonb),
  command.admin_resolve_dispute(jsonb) to edge_command;

create or replace function command.collaboration_complete_session(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r record; replay jsonb; s public.collaboration_sessions%rowtype; c public.castings%rowtype; casting_id uuid; audit_id uuid;
  before_version integer; delivery_pending integer := 0; agreement_id uuid;
begin
  select * into r from command._collaboration_lifecycle_request(req,'collaboration.completeSession',array[]::text[],true);
  perform 1 from public.profiles where user_id=r.actor for no key update;
  perform command._assert_active_actor(r.actor);
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  select cs.casting_id into casting_id from public.collaboration_sessions cs where cs.id=r.target_id;
  if not found then perform public.raise_command_error('NOT_FOUND','COLLABORATION_SESSION_NOT_FOUND'); end if;
  select * into c from public.castings where id=casting_id for update;
  select * into s from public.collaboration_sessions where id=r.target_id for update;
  if not command._casting_can_write(r.actor,s.brand_id,s.branch_id) then perform public.raise_command_error('FORBIDDEN_SCOPE','SESSION_COMPLETION_PERMISSION_REQUIRED'); end if;
  replay := command._idempotency_begin(r.actor,'collaboration.completeSession',r.replay_key,
    encode(sha256(convert_to(jsonb_build_array(r.target_id,r.expected_version,r.payload)::text,'UTF8')),'hex'));
  if replay is not null then return replay; end if;
  if s.version <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if s.session_status <> 'SCHEDULED' or s.ends_at > clock_timestamp() then perform public.raise_command_error('ILLEGAL_TRANSITION','SESSION_CANNOT_BE_COMPLETED'); end if;
  before_version := s.version;
  update public.collaboration_sessions set session_status='SESSION_COMPLETED',version=version+1 where id=s.id returning * into s;
  for agreement_id in
    select a.id from public.collaboration_agreements a
    where a.session_id = s.id and a.agreement_status in ('CONFIRMED','DISPUTED')
    order by a.id for update
  loop
    if command._recompute_fulfillment(agreement_id,s.session_status,r.actor) = 'DELIVERY_PENDING' then
      delivery_pending := delivery_pending + 1;
    end if;
  end loop;
  audit_id := command._audit(r.request_id,r.actor,'USER','collaboration.completeSession','collaboration_session',s.id,null,null,
    jsonb_build_object('version',before_version,'session_status','SCHEDULED'),
    jsonb_build_object('version',s.version,'session_status',s.session_status,'fulfillments_delivery_pending',delivery_pending));
  perform command._outbox('collaboration.session_completed','collaboration_session',s.id,
    jsonb_build_object('audit_event_id',audit_id,'fulfillments_delivery_pending',delivery_pending));
  replay := jsonb_build_object('request_id',r.request_id,'entity_id',s.id,'state','SESSION_COMPLETED','version',s.version,
    'next_action',jsonb_build_object('fulfillments_delivery_pending',delivery_pending)::text,'audit_event_id',audit_id);
  perform command._idempotency_end(r.actor,'collaboration.completeSession',r.replay_key,replay);
  return replay;
end;
$$;
