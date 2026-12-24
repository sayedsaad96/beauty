-- The M6-08 version writer is also used for an invitation's optional unsigned proposal.
create index casting_applications_invite_quota_idx
  on public.casting_applications(casting_id, created_at) where origin = 'INVITED';

create function command._execute_casting_application(req jsonb, scope text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  actor uuid := command._require_authenticated_actor(scope);
  payload jsonb := req->'payload';
  request_id uuid;
  replay_key uuid;
  c public.castings%rowtype;
  s public.collaboration_sessions%rowtype;
  a public.casting_applications%rowtype;
  agreement_id uuid;
  active_version_id uuid;
  casting_id uuid;
  model_id uuid;
  target uuid;
  expected numeric;
  action text;
  next_state public.application_status;
  previous_state public.application_status;
  directory_error text;
  audit_id uuid;
  result jsonb;
  start_of_day timestamptz :=
    (statement_timestamp() at time zone 'Africa/Cairo')::date::timestamp at time zone 'Africa/Cairo';
  envelope_fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
  if jsonb_typeof(req) is distinct from 'object' or not(req ?& envelope_fields)
    or req - envelope_fields <> '{}'::jsonb or req->>'command' is distinct from scope
    or coalesce(req->>'request_id','') !~* uuid_pattern or coalesce(req->>'idempotency_key','') !~* uuid_pattern
    or jsonb_typeof(payload) is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
  end if;

  if scope = 'casting.respondToApplication' then
    action := payload->>'action';
    if coalesce(action,'') not in ('SHORTLIST','DECLINE','WITHDRAW') or payload - 'action' <> '{}'::jsonb
      or coalesce(req->>'aggregate_id','') !~* uuid_pattern
      or jsonb_typeof(req->'expected_version') is distinct from 'number' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_APPLICATION_RESPONSE');
    end if;
    target := (req->>'aggregate_id')::uuid;
    expected := (req->>'expected_version')::numeric;
    if expected not between 1 and 2147483647 or expected <> trunc(expected) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION');
    end if;
  else
    if req->'aggregate_id' <> 'null'::jsonb or req->'expected_version' <> 'null'::jsonb
      or coalesce(payload->>'casting_id','') !~* uuid_pattern then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_APPLICATION_TARGET');
    end if;
    casting_id := (payload->>'casting_id')::uuid;
    if scope = 'casting.apply' then
      model_id := actor;
      if payload - array['casting_id','note'] <> '{}'::jsonb or
        (payload ? 'note' and (jsonb_typeof(payload->'note') not in ('string','null') or char_length(payload->>'note') > 300)) then
        perform public.raise_command_error('VALIDATION_ERROR','INVALID_APPLICATION_NOTE');
      end if;
    else
      if coalesce(payload->>'model_user_id','') !~* uuid_pattern
        or payload - array['casting_id','model_user_id','terms'] <> '{}'::jsonb
        or (payload ? 'terms' and jsonb_typeof(payload->'terms') <> 'object') then
        perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODEL_INVITATION');
      end if;
      model_id := (payload->>'model_user_id')::uuid;
    end if;
  end if;

  request_id := (req->>'request_id')::uuid;
  replay_key := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,scope,replay_key,encode(sha256(convert_to(
    jsonb_build_array(target,expected::integer,payload)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  perform 1 from public.profiles p where p.user_id = actor for no key update;
  perform command._assert_active_actor(actor);
  -- Membership/trust changes and casting writes share this lock.
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  if target is not null then
    select ca.casting_id into casting_id from public.casting_applications ca where ca.id = target;
  end if;
  select * into c from public.castings where id = casting_id for update;
  if not found then perform public.raise_command_error('NOT_FOUND','CASTING_APPLICATION_TARGET_NOT_FOUND'); end if;
  select * into s from public.collaboration_sessions where collaboration_sessions.casting_id = c.id for update;

  if target is null then
    if scope = 'casting.apply' then
      if not command._casting_model_visible(actor,c.id) then
        perform public.raise_command_error('NOT_FOUND','CASTING_NOT_VISIBLE');
      end if;
    else
      directory_error := command._directory_brand_error(actor,c.brand_id);
      if directory_error is not null then perform public.raise_command_error(directory_error,'DIRECTORY_ACCESS_DENIED'); end if;
      if not command._casting_can_write(actor,c.brand_id,c.branch_id) then
        perform public.raise_command_error('FORBIDDEN_SCOPE','CASTING_PERMISSION_REQUIRED');
      end if;
      if not command._casting_access_open(actor,c.brand_id) then
        perform public.raise_command_error('NOT_TRUSTED','CASTING_ACCESS_REQUIRED');
      end if;
      if model_id = actor or command._directory_blocked(actor,c.brand_id,model_id)
        or command._directory_blocked(c.created_by,c.brand_id,model_id)
        or not exists (select 1 from private.v_model_directory m where m.user_id = model_id) then
        perform public.raise_command_error('NOT_FOUND','DIRECTORY_MODEL_NOT_FOUND');
      end if;
    end if;
    if c.casting_status <> 'PUBLISHED' or c.starts_at <= statement_timestamp()
      or s.session_status is distinct from 'SCHEDULED'
      or (c.review_required and not exists (
        select 1 from private.casting_revision_reviews r where r.casting_id = c.id
          and r.revision = c.revision and r.decision = 'APPROVED'
      )) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_APPLICATIONS_CLOSED');
    end if;

    select ca.* into a from public.casting_applications ca
      where ca.casting_id = c.id and ca.model_user_id = model_id for update;
    if found then
      if scope = 'casting.inviteModel' and a.origin <> 'INVITED' then
        perform public.raise_command_error('ILLEGAL_TRANSITION','MODEL_ALREADY_APPLIED');
      end if;
      if scope = 'casting.inviteModel' then
        select ag.id,ag.active_version_id into agreement_id,active_version_id
          from public.collaboration_agreements ag where ag.application_id = a.id;
      end if;
      result := jsonb_build_object('request_id',request_id,'entity_id',a.id,'state',a.application_status,
        'version',a.version,'next_action',case when agreement_id is not null then
          jsonb_build_object('agreement_id',agreement_id,'active_version_id',active_version_id)::text end,'audit_event_id','');
      perform command._idempotency_end(actor,scope,replay_key,result);
      return result;
    end if;

    if scope = 'casting.apply' then
      if (select count(*) from public.casting_applications ca
          where ca.model_user_id = actor and ca.origin = 'APPLIED' and ca.created_at >= start_of_day)
          >= command._brand_trust_config('applications_per_model_per_day',20,0) then
        perform public.raise_command_error('RATE_LIMITED','DAILY_APPLICATION_LIMIT');
      end if;
      insert into public.casting_applications(casting_id,model_user_id,origin,note)
        values (c.id,actor,'APPLIED',payload->>'note') returning * into a;
    else
      if (select count(*) from public.casting_applications ca join public.castings bc on bc.id = ca.casting_id
          where bc.brand_id = c.brand_id and ca.origin = 'INVITED' and ca.created_at >= start_of_day)
          >= command._brand_professional_invite_limit(c.brand_id) then
        perform public.raise_command_error('RATE_LIMITED','DAILY_MODEL_INVITE_LIMIT');
      end if;
      insert into public.casting_applications(casting_id,model_user_id,origin,application_status)
        values (c.id,model_id,'INVITED','OFFERED') returning * into a;
      if payload ? 'terms' then
        insert into public.collaboration_agreements(session_id,casting_id,application_id,model_user_id,brand_id)
          values (s.id,c.id,a.id,model_id,c.brand_id) returning id into agreement_id;
        active_version_id := command._collaboration_write_version(agreement_id,actor,payload->'terms');
      end if;
    end if;
  else
    select * into a from public.casting_applications where id = target for update;
    if a.model_user_id <> actor then
      if action = 'WITHDRAW' or not command._casting_can_write(actor,c.brand_id,c.branch_id) then
        perform public.raise_command_error('FORBIDDEN_SCOPE','APPLICATION_PERMISSION_REQUIRED');
      end if;
      if command._directory_blocked(actor,c.brand_id,a.model_user_id)
        or command._directory_blocked(c.created_by,c.brand_id,a.model_user_id) then
        perform public.raise_command_error('FORBIDDEN_SCOPE','APPLICATION_PAIR_BLOCKED');
      end if;
    end if;
    if a.version <> expected then
      perform public.raise_command_error('VERSION_CONFLICT','APPLICATION_VERSION_CHANGED');
    end if;
    previous_state := a.application_status;
    if a.model_user_id = actor then
      if action = 'WITHDRAW' and previous_state in ('SUBMITTED','SHORTLISTED','OFFERED','COUNTER_PROPOSED') then
        next_state := 'WITHDRAWN';
      elsif action = 'DECLINE' and previous_state = 'OFFERED' then
        next_state := 'DECLINED';
      end if;
    elsif previous_state = 'SUBMITTED' then
      if action = 'SHORTLIST' then next_state := 'SHORTLISTED'; end if;
      if action = 'DECLINE' then next_state := 'DECLINED'; end if;
    elsif previous_state = 'SHORTLISTED' and action = 'DECLINE' then
      next_state := 'DECLINED';
    end if;
    if next_state is null then perform public.raise_command_error('ILLEGAL_TRANSITION','APPLICATION_STATE_INVALID'); end if;
    update public.casting_applications set application_status = next_state,version = version + 1
      where id = target returning * into a;
    if next_state in ('DECLINED','WITHDRAWN') then
      update public.collaboration_agreements set agreement_status = 'CANCELLED',version = version + 1
      where application_id = a.id and confirmed_version_id is null and agreement_status <> 'CANCELLED';
    end if;
  end if;

  audit_id := command._audit(request_id,actor,'USER',scope,'casting_application',a.id,null,null,
    jsonb_build_object('state',previous_state),jsonb_build_object('state',a.application_status,'version',a.version));
  perform command._outbox('casting.application_changed','casting_application',a.id,
    jsonb_build_object('audit_event_id',audit_id,'state',a.application_status));
  result := jsonb_build_object('request_id',request_id,'entity_id',a.id,'state',a.application_status,
    'version',a.version,'next_action',case when agreement_id is not null then
      jsonb_build_object('agreement_id',agreement_id,'active_version_id',active_version_id)::text end,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,replay_key,result);
  return result;
end;
$$;

create function command.casting_apply(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting_application($1,'casting.apply') $$;
create function command.casting_invite_model(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting_application($1,'casting.inviteModel') $$;
create function command.casting_respond_to_application(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting_application($1,'casting.respondToApplication') $$;

revoke all on function command._execute_casting_application(jsonb,text),command.casting_apply(jsonb),
  command.casting_invite_model(jsonb),command.casting_respond_to_application(jsonb)
  from public,anon,authenticated,service_role,edge_command;
grant execute on function command.casting_apply(jsonb),command.casting_invite_model(jsonb),
  command.casting_respond_to_application(jsonb) to edge_command;

create function authz._model_casting_applications() returns setof public.casting_applications
language sql stable security definer set search_path = '' as $$
  select a.* from public.casting_applications a
  where (select authz.auth_is_active()) and a.model_user_id = (select auth.uid());
$$;

create function authz._brand_casting_applications() returns setof public.casting_applications
language sql stable security definer set search_path = '' as $$
  select a.* from public.casting_applications a join public.castings c on c.id = a.casting_id
  where authz.auth_brand_can(c.brand_id,c.branch_id,'COLLAB_CASTING_WRITE')
    or authz.auth_brand_can(c.brand_id,c.branch_id,'SIGN_COLLABORATION');
$$;

revoke all on function authz._model_casting_applications(),authz._brand_casting_applications()
  from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._model_casting_applications(),authz._brand_casting_applications() to authenticated;

create view public.v_model_casting_applications with (security_invoker = true) as
select * from authz._model_casting_applications();
create view public.v_brand_casting_applications with (security_invoker = true) as
select * from authz._brand_casting_applications();
revoke all on public.v_model_casting_applications,public.v_brand_casting_applications
  from public,anon,authenticated,service_role,edge_command;
grant select on public.v_model_casting_applications,public.v_brand_casting_applications to authenticated;

-- An invitation may appear in the casting feed before its proposal has been sent.
-- The proposal and all of its children stay private to the brand until signing.
create function authz._agreement_was_sent(p_agreement uuid) returns boolean
language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.agreement_versions v join public.agreement_signatures sig on sig.agreement_version_id = v.id
    where v.agreement_id = p_agreement
  );
$$;
revoke all on function authz._agreement_was_sent(uuid) from public,anon,authenticated,service_role,edge_command;

create or replace function authz._agreement_reader(p_agreement uuid, p_permission text default 'COLLAB_CASTING_WRITE')
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select authz.auth_is_active()),false) and exists (
    select 1 from public.collaboration_agreements a
    join public.collaboration_sessions s on s.id = a.session_id
    where a.id = p_agreement and (
      (a.model_user_id = (select auth.uid()) and authz._agreement_was_sent(a.id))
      or authz.auth_brand_can(a.brand_id,s.branch_id,p_permission)
      or (p_permission = 'COLLAB_CASTING_WRITE' and authz.auth_brand_can(a.brand_id,s.branch_id,'SIGN_COLLABORATION'))
    )
  );
$$;

create or replace function authz._model_agreements()
returns setof public.collaboration_agreements language sql stable security definer set search_path = '' as $$
  select a.* from public.collaboration_agreements a
  where (select authz.auth_is_active()) and a.model_user_id = (select auth.uid()) and authz._agreement_was_sent(a.id);
$$;

create or replace function authz._session_shared()
returns table(session_id uuid, agreement_id uuid, brand_id uuid, starts_at timestamptz, ends_at timestamptz,
  venue_type public.venue_type, venue_name text, venue_address_text text, area_id uuid, session_status public.session_status, own_slot tstzrange)
language sql stable security definer set search_path = '' as $$
  select s.id,a.id,s.brand_id,s.starts_at,s.ends_at,c.venue_type,c.venue_name,c.venue_address_text,c.area_id,s.session_status,
    (select b.period from public.model_busy_slots b where b.agreement_id = a.id and b.model_user_id = a.model_user_id and b.status = 'ACTIVE')
  from authz._model_agreements() a join public.collaboration_sessions s on s.id = a.session_id
  join public.castings c on c.id = s.casting_id;
$$;

create function authz._agreement_version_reader(p_agreement uuid,p_version uuid) returns boolean
language sql stable set search_path = '' as $$
  select authz._agreement_reader(p_agreement) and exists (
    select 1 from public.collaboration_agreements a join public.collaboration_sessions s on s.id = a.session_id
    where a.id = p_agreement and (
      authz.auth_brand_can(a.brand_id,s.branch_id,'COLLAB_CASTING_WRITE')
      or authz.auth_brand_can(a.brand_id,s.branch_id,'SIGN_COLLABORATION')
      or (a.model_user_id = (select auth.uid()) and
        exists (select 1 from public.agreement_signatures sig where sig.agreement_version_id = p_version))
    )
  );
$$;
revoke all on function authz._agreement_version_reader(uuid,uuid) from public,anon,authenticated,service_role,edge_command;

create or replace function authz._agreement_versions()
returns table(id uuid,agreement_id uuid,version_no integer,terms jsonb,created_by uuid,created_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select v.id,v.agreement_id,v.version_no,
    case when authz._agreement_finance_reader(v.agreement_id) then v.terms end,v.created_by,v.created_at
  from public.agreement_versions v where authz._agreement_version_reader(v.agreement_id,v.id);
$$;

create or replace function authz._agreement_rights()
returns setof public.agreement_rights language sql stable security definer set search_path = '' as $$
  select t.* from public.agreement_rights t
  join public.agreement_versions v on v.id = t.agreement_version_id
  where authz._agreement_version_reader(v.agreement_id,v.id);
$$;
