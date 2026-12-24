-- M6-10. A confirmation is the one-way conversion of fully approved terms
-- into an occupied casting seat.  The casting/session locks serialize capacity
-- decisions, while the reservation core serializes resource capacity globally.
-- Keep M6-09's strict provider/latest-result predicate but make the instant
-- explicit: a blocked confirmation must not resurrect an expiry while waiting.
create function command._collaboration_ready_to_confirm_at(p_model uuid, p_at timestamptz)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.model_profiles m join public.verification_checks v on v.subject_user_id=m.user_id
    where m.user_id=p_model and m.status='ACTIVE' and m.eligibility_state='ELIGIBLE'
      and v.result='PASSED' and v.checked_at <= p_at and v.expires_at > p_at
      and v.reference_media_version=m.profile_photo_version
      and v.provider='FAKE_LOCAL'
      and current_setting('beauty.seed_environment',true)='local'
      and exists(select 1 from private.local_verification_subjects s where s.user_id=m.user_id)
      and not exists (
        select 1 from public.verification_checks newer
        where newer.subject_user_id=v.subject_user_id and newer.reference_media_version=v.reference_media_version
          and newer.result in ('PASSED','FAILED','EXPIRED')
          and (coalesce(newer.checked_at,newer.created_at),newer.id) >
            (coalesce(v.checked_at,v.created_at),v.id)
      )
  );
$$;
create or replace function command._collaboration_ready_to_confirm(p_model uuid)
returns boolean language sql stable set search_path = '' as $$
  select command._collaboration_ready_to_confirm_at(p_model,statement_timestamp());
$$;

create function command.collaboration_confirm_agreement(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid;
  agreement_id uuid;
  casting_id uuid;
  request_id uuid;
  replay_key uuid;
  expected numeric;
  replay jsonb;
  a public.collaboration_agreements%rowtype;
  c public.castings%rowtype;
  s public.collaboration_sessions%rowtype;
  application public.casting_applications%rowtype;
  model public.model_profiles%rowtype;
  terms jsonb;
  supplied_version uuid;
  allocations jsonb;
  reservations jsonb := '[]'::jsonb;
  audit_id uuid;
  payment_state public.payment_status;
  has_existing_occupant boolean;
  has_session_reservation boolean;
  before_state public.agreement_status;
  before_version integer;
  fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
  actor := command._require_authenticated_actor('collaboration.confirmAgreement');
  if jsonb_typeof(req) is distinct from 'object' or not(req ?& fields) or req - fields <> '{}'::jsonb
    or req->>'command' is distinct from 'collaboration.confirmAgreement'
    or coalesce(req->>'request_id','') !~* uuid_pattern
    or coalesce(req->>'idempotency_key','') !~* uuid_pattern
    or coalesce(req->>'aggregate_id','') !~* uuid_pattern
    or jsonb_typeof(req->'expected_version') <> 'number'
    or jsonb_typeof(req->'payload') <> 'object'
    or (req->'payload') - array['agreement_version_id'] <> '{}'::jsonb
    or coalesce(req->'payload'->>'agreement_version_id','') !~* uuid_pattern then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CONFIRMATION_REQUEST');
  end if;
  expected := (req->>'expected_version')::numeric;
  if expected not between 1 and 2147483647 or expected <> trunc(expected) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION');
  end if;
  agreement_id := (req->>'aggregate_id')::uuid;
  request_id := (req->>'request_id')::uuid;
  replay_key := (req->>'idempotency_key')::uuid;
  supplied_version := (req->'payload'->>'agreement_version_id')::uuid;

  -- Preserve the global order shared with verification callbacks: the actor
  -- profile is first, then the verification interlock, then mutable business
  -- rows.  The shared lock allows confirmations to run concurrently but never
  -- observe a callback halfway through changing readiness.
  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);

  -- Locate only; mutable rows are locked in casting -> session -> application
  -- -> agreement order below.
  select ca.casting_id into casting_id from public.collaboration_agreements ca where ca.id=agreement_id;
  if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
  select * into c from public.castings where id=casting_id for update;
  select * into s from public.collaboration_sessions cs where cs.casting_id=c.id for update;
  if not found then perform public.raise_command_error('NOT_FOUND','COLLABORATION_SESSION_NOT_FOUND'); end if;
  select * into a from public.collaboration_agreements where id=agreement_id;
  select * into application from public.casting_applications where id=a.application_id for update;
  perform 1 from public.model_profiles where user_id=a.model_user_id for no key update;
  select * into model from public.model_profiles where user_id=a.model_user_id;
  select * into a from public.collaboration_agreements where id=a.id for update;
  if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;

  replay := command._idempotency_begin(actor,'collaboration.confirmAgreement',replay_key,
    encode(sha256(convert_to(jsonb_build_array((req->>'aggregate_id')::uuid,expected::integer,req->'payload')::text,'UTF8')),'hex'));
  if replay is not null then return replay; end if;

  if not authz.auth_brand_trusted(c.brand_id) then
    perform public.raise_command_error('NOT_TRUSTED','CASTING_TRUST_REQUIRED');
  end if;
  -- Confirmation is a brand-signing authority, never a model-only action.
  if actor=a.model_user_id or not command._collaboration_can_sign(actor,a) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_CONFIRMATION_PERMISSION_REQUIRED');
  end if;
  if c.casting_status not in ('PUBLISHED','CLOSED') or s.session_status <> 'SCHEDULED'
    or s.starts_at <= statement_timestamp() then
    perform public.raise_command_error('ILLEGAL_TRANSITION','AGREEMENT_CANNOT_BE_CONFIRMED');
  end if;
  if a.active_version_id is distinct from supplied_version
    or not exists (select 1 from public.agreement_signatures sig where sig.agreement_version_id=a.active_version_id
      group by sig.agreement_version_id having count(distinct sig.party)=2) then
    perform public.raise_command_error('TERMS_VERSION_CHANGED','TERMS_VERSION_CHANGED');
  end if;
  if a.version <> expected::integer then
    perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
  end if;
  if application.application_status <> 'ACCEPTED'
    or a.agreement_status not in ('AWAITING_VERIFICATION','READY_TO_CONFIRM')
    or a.confirmed_version_id is not null then
    perform public.raise_command_error('ILLEGAL_TRANSITION','AGREEMENT_CANNOT_BE_CONFIRMED');
  end if;
  select v.terms into terms from public.agreement_versions v where v.id=a.active_version_id and v.agreement_id=a.id;
  if not found
    or (terms #>> '{model_window,starts_at}')::timestamptz < s.starts_at
    or (terms #>> '{model_window,ends_at}')::timestamptz > s.ends_at
    or terms #>> '{venue,type}' is distinct from c.venue_type::text
    or terms #>> '{venue,name}' is distinct from c.venue_name
    or terms #>> '{venue,address_text}' is distinct from c.venue_address_text then
    perform public.raise_command_error('TERMS_VERSION_CHANGED','TERMS_VERSION_CHANGED');
  end if;
  if model.status <> 'ACTIVE' or model.eligibility_state <> 'ELIGIBLE' then
    perform public.raise_command_error('ELIGIBILITY_PENDING','MODEL_ELIGIBILITY_PENDING');
  end if;
  if current_setting('beauty.seed_environment',true) is distinct from 'local'
    or not exists(select 1 from private.local_verification_subjects where user_id=a.model_user_id) then
    perform public.raise_command_error('CONFIRMATION_BLOCKED','VERIFICATION_PROVIDER_NOT_APPROVED');
  end if;
  if not command._collaboration_ready_to_confirm_at(a.model_user_id,clock_timestamp()) then
    -- Edge maps this stable key to error.next_action=START_VERIFICATION.
    perform public.raise_command_error('CONFIRMATION_BLOCKED','VERIFICATION_REQUIRED');
  end if;
  if command._casting_occupied_seats(c.id) >= c.model_slots then
    perform public.raise_command_error('CASTING_FULL','CASTING_FULL');
  end if;

  -- The exclusion constraint is the final arbiter for a model accepted into
  -- overlapping castings.  Map it to the public domain code without leaving a
  -- partial slot behind.
  begin
    insert into public.model_busy_slots(agreement_id,model_user_id,period)
    values(a.id,a.model_user_id,tstzrange((terms #>> '{model_window,starts_at}')::timestamptz,
      (terms #>> '{model_window,ends_at}')::timestamptz,'[)'));
  exception when exclusion_violation then
    perform public.raise_command_error('SLOT_UNAVAILABLE','MODEL_BUSY');
  end;

  select exists(select 1 from public.collaboration_agreements other
    where other.session_id=s.id and other.id<>a.id and command._agreement_occupies_seat(other)) into has_existing_occupant;
  select coalesce(jsonb_agg(jsonb_build_object('resource_id',r.resource_id,'units',r.units,
    'start_at',s.starts_at,'end_at',s.ends_at) order by r.resource_id),'[]'::jsonb)
  into allocations from public.session_resource_requirements r where r.session_id=s.id;
  select exists(select 1 from public.resource_reservations r where r.source_type='SESSION_REQUIREMENT'
    and r.source_id=s.id and r.reservation_kind='CONFIRMED_SESSION' and r.reservation_status='ACTIVE') into has_session_reservation;
  if has_existing_occupant then
    -- A historical broken occupant must never let a new confirmation bypass
    -- shared capacity.  M6-11 owns repair/release of these source reservations.
    if jsonb_array_length(allocations)>0 and (
      not has_session_reservation or exists (
        select 1 from jsonb_to_recordset(allocations) wanted(resource_id uuid,units integer,start_at timestamptz,end_at timestamptz)
        where not exists (select 1 from public.resource_reservations actual
          where actual.source_type='SESSION_REQUIREMENT' and actual.source_id=s.id
            and actual.reservation_kind='CONFIRMED_SESSION' and actual.reservation_status='ACTIVE'
            and actual.resource_id=wanted.resource_id and actual.units=wanted.units
            and actual.start_at=wanted.start_at and actual.end_at=wanted.end_at)
      )
    ) then
      perform public.raise_command_error('SLOT_UNAVAILABLE','SESSION_RESERVATION_MISSING');
    end if;
  elsif jsonb_array_length(allocations)>0 then
    if has_session_reservation then
      perform public.raise_command_error('SLOT_UNAVAILABLE','SESSION_RESERVATION_CONFLICT');
    end if;
    reservations := command._reserve_resources(allocations,'CONFIRMED_SESSION',null,'SESSION_REQUIREMENT',s.id);
  end if;

  -- `_reserve_resources` may wait on a competing booking, so validate expiry
  -- again at the commit-sensitive point.  Raising rolls back busy/reservations.
  if not command._collaboration_ready_to_confirm_at(a.model_user_id,clock_timestamp()) then
    perform public.raise_command_error('CONFIRMATION_BLOCKED','VERIFICATION_REQUIRED');
  end if;
  if s.starts_at <= clock_timestamp() then
    perform public.raise_command_error('ILLEGAL_TRANSITION','AGREEMENT_CANNOT_BE_CONFIRMED');
  end if;

  before_state := a.agreement_status;
  before_version := a.version;
  update public.collaboration_agreements set agreement_status='CONFIRMED',confirmed_version_id=active_version_id,
    confirmed_at=clock_timestamp(),version=version+1 where id=a.id returning * into a;
  insert into public.collaboration_deliverables(agreement_id,deliverable_type,quantity,due_at,owed_by)
  select a.id,item->>'type',(item->>'quantity')::numeric::integer,
    case when item->'due_at'='null'::jsonb then null else (item->>'due_at')::timestamptz end,item->>'owed_by'
  from jsonb_array_elements(terms->'deliverables') item;
  insert into public.agreement_fulfillments(agreement_id,fulfillment_status,due_at)
  values(a.id,'OPEN',case when terms #> '{compensation,due_at}'='null'::jsonb then null
    else (terms #>> '{compensation,due_at}')::timestamptz end);
  payment_state := case when terms #>> '{compensation,type}'='TFP'
    and terms #> '{compensation,amount}'='null'::jsonb then 'NOT_APPLICABLE'::public.payment_status
    else 'AWAITING_PAYMENT'::public.payment_status end;
  insert into public.agreement_payment_summaries(agreement_id,payment_status) values(a.id,payment_state);
  audit_id := command._audit(request_id,actor,'USER','collaboration.confirmAgreement','collaboration_agreement',a.id,
    null,null,jsonb_build_object('version',before_version,'agreement_status',before_state),
    jsonb_build_object('version',a.version,'agreement_status',a.agreement_status,'reservation_count',jsonb_array_length(reservations)));
  perform command._outbox('collaboration.agreement_confirmed','collaboration_agreement',a.id,
    jsonb_build_object('audit_event_id',audit_id,'agreement_version_id',a.confirmed_version_id,'session_id',s.id));
  replay := jsonb_build_object('request_id',request_id,'entity_id',a.id,'state','CONFIRMED','version',a.version,
    'next_action',jsonb_build_object('payment_status',payment_state,'fulfillment_status','OPEN')::text,
    'audit_event_id',audit_id);
  perform command._idempotency_end(actor,'collaboration.confirmAgreement',replay_key,replay);
  return replay;
end;
$$;

revoke all on function command._collaboration_ready_to_confirm_at(uuid,timestamptz),
  command._collaboration_ready_to_confirm(uuid), command.collaboration_confirm_agreement(jsonb)
from public, anon, authenticated, service_role, edge_command;
grant execute on function command.collaboration_confirm_agreement(jsonb) to edge_command;
