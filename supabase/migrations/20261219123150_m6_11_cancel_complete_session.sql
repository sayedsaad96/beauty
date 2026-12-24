-- M6-11 lifecycle commands.  Cancellation is deliberately append-only from a
-- business perspective: confirmation/version/fulfillment history remains, but
-- capacity is released only when no confirmed or disputed agreement still owns
-- the session.  The session command refuses to paper over an open dispute.
create function command._collaboration_lifecycle_request(
  req jsonb, p_command text, p_payload_keys text[], p_empty_payload boolean default false
) returns table(actor uuid, target_id uuid, expected_version integer, request_id uuid, replay_key uuid, payload jsonb)
language plpgsql security definer set search_path = '' as $$
declare
  required_fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  expected numeric;
begin
  actor := command._require_authenticated_actor(p_command);
  if jsonb_typeof(req) is distinct from 'object' or not (req ?& required_fields)
    or req - required_fields <> '{}'::jsonb or req->>'command' is distinct from p_command
    or coalesce(req->>'request_id','') !~* uuid_pattern or coalesce(req->>'idempotency_key','') !~* uuid_pattern
    or coalesce(req->>'aggregate_id','') !~* uuid_pattern or jsonb_typeof(req->'expected_version') <> 'number'
    or jsonb_typeof(req->'payload') <> 'object'
    or (p_empty_payload and req->'payload' <> '{}'::jsonb)
    or (not p_empty_payload and ((req->'payload') - p_payload_keys <> '{}'::jsonb or not (req->'payload' ?& p_payload_keys))) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
  end if;
  if not p_empty_payload and (coalesce(req->'payload'->>'reason_code','') !~ '^[A-Z][A-Z0-9_]{0,63}$'
    or btrim(coalesce(req->'payload'->>'reason_text','')) = '' or char_length(req->'payload'->>'reason_text') > 1000) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CANCELLATION_REASON');
  end if;
  expected := (req->>'expected_version')::numeric;
  if expected not between 1 and 2147483647 or expected <> trunc(expected) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION');
  end if;
  target_id := (req->>'aggregate_id')::uuid;
  expected_version := expected::integer;
  request_id := (req->>'request_id')::uuid;
  replay_key := (req->>'idempotency_key')::uuid;
  payload := req->'payload';
  return next;
end;
$$;

create function command.collaboration_cancel_agreement(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r record; replay jsonb; a public.collaboration_agreements%rowtype; c public.castings%rowtype; casting_id uuid;
  s public.collaboration_sessions%rowtype; audit_id uuid; slots_released integer := 0;
  reservations_released integer := 0; before_state public.agreement_status; before_version integer;
begin
  select * into r from command._collaboration_lifecycle_request(req,'collaboration.cancelAgreement',array['reason_code','reason_text']);
  perform 1 from public.profiles where user_id=r.actor for no key update;
  perform command._assert_active_actor(r.actor);
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  select ca.casting_id into casting_id from public.collaboration_agreements ca where ca.id=r.target_id;
  if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
  select * into c from public.castings where id=casting_id for update;
  select cs.* into s from public.collaboration_sessions cs where cs.casting_id=c.id for update;
  select * into a from public.collaboration_agreements where id=r.target_id for update;
  if not command._collaboration_can_sign(r.actor,a) then perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_CANCELLATION_PERMISSION_REQUIRED'); end if;
  replay := command._idempotency_begin(r.actor,'collaboration.cancelAgreement',r.replay_key,
    encode(sha256(convert_to(jsonb_build_array(r.target_id,r.expected_version,r.payload)::text,'UTF8')),'hex'));
  if replay is not null then return replay; end if;
  if a.version <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if s.session_status <> 'SCHEDULED' or a.agreement_status in ('CANCELLED','DISPUTED') then
    perform public.raise_command_error('ILLEGAL_TRANSITION','AGREEMENT_CANNOT_BE_CANCELLED');
  end if;
  before_state := a.agreement_status; before_version := a.version;
  update public.collaboration_agreements set agreement_status='CANCELLED',version=version+1 where id=a.id returning * into a;
  if before_state='CONFIRMED' then
    update public.model_busy_slots set status='RELEASED' where agreement_id=a.id and status='ACTIVE';
    get diagnostics slots_released = row_count;
    -- DISPUTED (and any conservative historical seat) keeps the shared hold.
    if not exists(select 1 from public.collaboration_agreements other where other.session_id=s.id and command._agreement_occupies_seat(other)) then
      reservations_released := command._release_reservations('SESSION_REQUIREMENT',s.id,'RELEASED');
    end if;
  end if;
  audit_id := command._audit(r.request_id,r.actor,'USER','collaboration.cancelAgreement','collaboration_agreement',a.id,null,null,
    jsonb_build_object('version',before_version,'agreement_status',before_state),
    jsonb_build_object('version',a.version,'agreement_status',a.agreement_status,'reason_code',r.payload->>'reason_code','reason_text',btrim(r.payload->>'reason_text')));
  perform command._outbox('collaboration.agreement_cancelled','collaboration_agreement',a.id,
    jsonb_build_object('audit_event_id',audit_id,'session_id',s.id,'reason_code',r.payload->>'reason_code'));
  replay := jsonb_build_object('request_id',r.request_id,'entity_id',a.id,'state','CANCELLED','version',a.version,
    'next_action',jsonb_build_object('session_id',s.id,'seat_released',slots_released>0,'shared_reservation_released',reservations_released>0)::text,
    'audit_event_id',audit_id);
  perform command._idempotency_end(r.actor,'collaboration.cancelAgreement',r.replay_key,replay);
  return replay;
end;
$$;

create function command.collaboration_cancel_session(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r record; replay jsonb; s public.collaboration_sessions%rowtype; c public.castings%rowtype; casting_id uuid; audit_id uuid;
  cancelled_ids uuid[]; slots_released integer := 0; reservations_released integer := 0; before_version integer;
begin
  select * into r from command._collaboration_lifecycle_request(req,'collaboration.cancelSession',array['reason_code','reason_text']);
  perform 1 from public.profiles where user_id=r.actor for no key update;
  perform command._assert_active_actor(r.actor);
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  select cs.casting_id into casting_id from public.collaboration_sessions cs where cs.id=r.target_id;
  if not found then perform public.raise_command_error('NOT_FOUND','COLLABORATION_SESSION_NOT_FOUND'); end if;
  select * into c from public.castings where id=casting_id for update;
  select * into s from public.collaboration_sessions where id=r.target_id for update;
  -- Cancelling the entire session is a signing action, not ordinary casting
  -- editing: it requires a verified phone and branch-scoped SIGN_COLLABORATION.
  if not exists (
    select 1 from auth.users u join public.brand_memberships m on m.user_id=u.id and m.brand_id=s.brand_id
    where u.id=r.actor and u.deleted_at is null and nullif(u.phone,'') is not null and u.phone_confirmed_at is not null
      and m.status='ACTIVE' and (m.member_role='OWNER' or (
        (s.branch_id is null or exists(select 1 from public.branches b where b.id=s.branch_id and b.brand_id=s.brand_id and b.status='ACTIVE'))
        and exists(select 1 from public.branch_permissions bp where bp.membership_id=m.id and bp.permission='SIGN_COLLABORATION'
          and (bp.branch_id is null or bp.branch_id=s.branch_id))
      ))
  ) then perform public.raise_command_error('FORBIDDEN_SCOPE','SESSION_CANCELLATION_PERMISSION_REQUIRED'); end if;
  replay := command._idempotency_begin(r.actor,'collaboration.cancelSession',r.replay_key,
    encode(sha256(convert_to(jsonb_build_array(r.target_id,r.expected_version,r.payload)::text,'UTF8')),'hex'));
  if replay is not null then return replay; end if;
  if s.version <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if s.session_status <> 'SCHEDULED' then perform public.raise_command_error('ILLEGAL_TRANSITION','SESSION_CANNOT_BE_CANCELLED'); end if;
  perform 1 from public.collaboration_agreements where session_id=s.id order by id for update;
  if exists(select 1 from public.collaboration_agreements where session_id=s.id and agreement_status='DISPUTED') then
    perform public.raise_command_error('ILLEGAL_TRANSITION','SESSION_DISPUTE_OPEN');
  end if;
  select coalesce(array_agg(id order by id),'{}'::uuid[]) into cancelled_ids from public.collaboration_agreements
    where session_id=s.id and agreement_status <> 'CANCELLED';
  update public.collaboration_agreements set agreement_status='CANCELLED',version=version+1
    where session_id=s.id and agreement_status <> 'CANCELLED';
  update public.model_busy_slots b set status='RELEASED' from public.collaboration_agreements a
    where a.id=b.agreement_id and a.session_id=s.id and b.status='ACTIVE';
  get diagnostics slots_released = row_count;
  reservations_released := command._release_reservations('SESSION_REQUIREMENT',s.id,'RELEASED');
  before_version := s.version;
  update public.collaboration_sessions set session_status='CANCELLED',version=version+1 where id=s.id returning * into s;
  -- A cancelled session cannot remain discoverable/invitable through its
  -- casting.  Keep terminal applications and all agreement history intact.
  update public.casting_applications app set application_status='EXPIRED',version=app.version+1
    where app.casting_id=c.id and app.application_status in ('SUBMITTED','SHORTLISTED','OFFERED','COUNTER_PROPOSED');
  update public.castings set casting_status='CANCELLED',closed_at=clock_timestamp(),version=version+1
    where id=c.id and casting_status <> 'CANCELLED';
  audit_id := command._audit(r.request_id,r.actor,'USER','collaboration.cancelSession','collaboration_session',s.id,null,null,
    jsonb_build_object('version',before_version,'session_status','SCHEDULED'),
    jsonb_build_object('version',s.version,'session_status',s.session_status,'reason_code',r.payload->>'reason_code','reason_text',btrim(r.payload->>'reason_text'),'cancelled_agreement_ids',to_jsonb(cancelled_ids)));
  perform command._outbox('collaboration.session_cancelled','collaboration_session',s.id,
    jsonb_build_object('audit_event_id',audit_id,'reason_code',r.payload->>'reason_code','cancelled_agreement_ids',to_jsonb(cancelled_ids)));
  replay := jsonb_build_object('request_id',r.request_id,'entity_id',s.id,'state','CANCELLED','version',s.version,
    'next_action',jsonb_build_object('cancelled_agreement_ids',to_jsonb(cancelled_ids),'seats_released',slots_released,'shared_reservations_released',reservations_released)::text,'audit_event_id',audit_id);
  perform command._idempotency_end(r.actor,'collaboration.cancelSession',r.replay_key,replay);
  return replay;
end;
$$;

create function command.collaboration_complete_session(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r record; replay jsonb; s public.collaboration_sessions%rowtype; c public.castings%rowtype; casting_id uuid; audit_id uuid;
  before_version integer; delivery_pending integer := 0;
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
  update public.agreement_fulfillments f set fulfillment_status='DELIVERY_PENDING',version=f.version+1
    from public.collaboration_agreements a
    where a.id=f.agreement_id and a.session_id=s.id and a.agreement_status in ('CONFIRMED','DISPUTED')
      and f.fulfillment_status='OPEN' and exists(select 1 from public.collaboration_deliverables d where d.agreement_id=a.id and d.deliverable_status not in ('RECEIVED','WAIVED'));
  get diagnostics delivery_pending = row_count;
  before_version := s.version;
  update public.collaboration_sessions set session_status='SESSION_COMPLETED',version=version+1 where id=s.id returning * into s;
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

revoke all on function command._collaboration_lifecycle_request(jsonb,text,text[],boolean),
  command.collaboration_cancel_agreement(jsonb), command.collaboration_cancel_session(jsonb),
  command.collaboration_complete_session(jsonb) from public, anon, authenticated, service_role, edge_command;
grant execute on function command.collaboration_cancel_agreement(jsonb), command.collaboration_cancel_session(jsonb),
  command.collaboration_complete_session(jsonb) to edge_command;

-- Versioned lifecycle reads are deliberately narrow.  They make the optimistic
-- concurrency token available to either party, without exposing raw agreement
-- terms or reservation rows.
create function authz._collaboration_session_lifecycle()
returns table(id uuid, casting_id uuid, brand_id uuid, branch_id uuid, starts_at timestamptz, ends_at timestamptz,
  session_status public.session_status, version integer)
language sql stable security definer set search_path = '' as $$
  select s.id,s.casting_id,s.brand_id,s.branch_id,s.starts_at,s.ends_at,s.session_status,s.version
  from public.collaboration_sessions s
  where (select authz.auth_is_active()) and (
    exists (select 1 from public.collaboration_agreements a where a.session_id=s.id and a.model_user_id=(select auth.uid()) and authz._agreement_was_sent(a.id))
    or authz.auth_brand_can(s.brand_id,s.branch_id,'COLLAB_CASTING_WRITE')
    or authz.auth_brand_can(s.brand_id,s.branch_id,'SIGN_COLLABORATION')
  );
$$;
create view public.v_collaboration_session_lifecycle with (security_invoker = true) as
  select * from authz._collaboration_session_lifecycle();
revoke all on function authz._collaboration_session_lifecycle() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._collaboration_session_lifecycle() to authenticated;
revoke all on public.v_collaboration_session_lifecycle from public, anon, authenticated, service_role, edge_command;
grant select on public.v_collaboration_session_lifecycle to authenticated;
