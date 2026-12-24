-- The source link is separate from the new agreement's terms and approval history.
alter table public.rebook_source_links
  add constraint rebook_new_agreement_fk foreign key (new_agreement_id) references public.collaboration_agreements(id),
  add constraint rebook_agreement_source_kind check ((source_type = 'AGREEMENT') = (new_agreement_id is not null));
create unique index rebook_new_agreement_idx on public.rebook_source_links(new_agreement_id)
where new_agreement_id is not null;

-- The cohort worker can consume these domain facts later without identity data.
alter table public.profiles add column is_test boolean not null default false;

create function authz.can_read_collaboration_rebook(p_new uuid,p_source uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select authz.auth_is_active()),false) and exists (
    select 1 from public.collaboration_agreements a
    join public.collaboration_agreements src on src.id = p_source
      and src.brand_id = a.brand_id and src.model_user_id = a.model_user_id
    join public.castings c on c.id = a.casting_id
    where a.id = p_new and authz._agreement_reader(src.id)
      and (authz._agreement_reader(a.id) or (a.model_user_id = (select auth.uid())
        and (exists (select 1 from public.agreement_versions v where v.agreement_id = a.id
          and v.version_no = 1 and v.created_by = a.model_user_id)
          or command._casting_model_visible(a.model_user_id,c.id))))
  );
$$;
revoke all on function authz.can_read_collaboration_rebook(uuid,uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function authz.can_read_collaboration_rebook(uuid,uuid) to authenticated;
create policy collaboration_rebook_read on public.rebook_source_links for select to authenticated
using (source_type = 'AGREEMENT' and authz.can_read_collaboration_rebook(new_agreement_id,source_id));

create function command._rebook_model_available(p_model uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.model_profiles m
    join public.profiles p on p.user_id = m.user_id and p.account_status = 'ACTIVE'
    join auth.users u on u.id = m.user_id and u.deleted_at is null
    where m.user_id = p_model and m.status = 'ACTIVE' and m.eligibility_state = 'ELIGIBLE'
      and not exists (
        select 1 from public.account_restrictions r where r.subject_type = 'USER' and r.subject_id = p_model
        and r.scope in ('ACCOUNT','MODEL_DIRECTORY','COLLAB_CONFIRM') and r.starts_at <= statement_timestamp()
        and (r.ends_at is null or r.ends_at > statement_timestamp())
      )
  );
$$;

create function command._rebook_require_available(
  p_model uuid,p_brand uuid,p_actor uuid,p_creator uuid,p_source_version uuid
) returns void language plpgsql stable set search_path = '' as $$
declare source_signer uuid;
begin
  if not command._casting_access_open(p_actor,p_brand) then
    perform public.raise_command_error('NOT_TRUSTED','CASTING_TRUST_REQUIRED');
  end if;
  select sig.actor_user_id into source_signer from public.agreement_signatures sig
  where sig.agreement_version_id = p_source_version and sig.party = 'BRAND';
  if command._directory_blocked(p_actor,p_brand,p_model)
    or command._directory_blocked(p_creator,p_brand,p_model)
    or command._directory_blocked(source_signer,p_brand,p_model) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','REBOOK_PAIR_BLOCKED');
  end if;
  if not command._rebook_model_available(p_model) then
    perform public.raise_command_error('ELIGIBILITY_PENDING','MODEL_ELIGIBILITY_PENDING');
  end if;
end;
$$;

create function command._rebook_draft_terms(p_terms jsonb,p_old_end timestamptz,c public.castings)
returns jsonb language plpgsql stable set search_path = '' as $$
declare
  compensation jsonb := p_terms->'compensation';
  deliverables jsonb;
  responsibilities jsonb := p_terms->'responsibilities';
  timestamp_format constant text := 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"';
begin
  -- Preserve suggestions for amount and turnaround, not old absolute dates.
  select coalesce(jsonb_agg(
    case when d.value->>'due_at' is null then d.value
    else jsonb_set(d.value,'{due_at}',to_jsonb(to_char((c.ends_at +
      greatest(interval '0',(d.value->>'due_at')::timestamptz - p_old_end)) at time zone 'UTC',timestamp_format))) end
    order by d.ordinality),'[]'::jsonb) into deliverables
  from jsonb_array_elements(case when jsonb_typeof(p_terms->'deliverables') = 'array'
    then p_terms->'deliverables' else '[]'::jsonb end) with ordinality d(value,ordinality);
  if jsonb_typeof(compensation) is distinct from 'object'
    or not (compensation ?& array['type','payer','payee','amount','currency','due_at'])
    or (compensation->>'type' = 'TFP' and deliverables = '[]'::jsonb) then
    compensation := jsonb_build_object('type','NEGOTIABLE','payer',null,'payee',null,
      'amount',null,'currency',null,'due_at',null);
  elsif compensation->>'due_at' is not null then
    compensation := jsonb_set(compensation,'{due_at}',to_jsonb(to_char((c.ends_at +
      greatest(interval '0',(compensation->>'due_at')::timestamptz - p_old_end)) at time zone 'UTC',timestamp_format)));
  end if;
  if jsonb_typeof(responsibilities->'brand') is distinct from 'array'
    or jsonb_typeof(responsibilities->'model') is distinct from 'array' then
    responsibilities := '{"brand":[],"model":[]}'::jsonb;
  end if;
  return jsonb_build_object('model_window',jsonb_build_object(
    'starts_at',to_char(c.starts_at at time zone 'UTC',timestamp_format),
    'ends_at',to_char(c.ends_at at time zone 'UTC',timestamp_format)),
    'venue',jsonb_build_object('type',c.venue_type,'name',c.venue_name,'address_text',c.venue_address_text),
    'compensation',compensation,'deliverables',deliverables,'responsibilities',responsibilities,
    'rights','[]'::jsonb);
end;
$$;

create function command._brand_daily_model_invites(p_brand uuid,p_start_of_day timestamptz)
returns bigint language sql stable set search_path = '' as $$
  select count(*) from public.casting_applications app
  join public.castings c on c.id = app.casting_id and c.brand_id = p_brand
  left join public.collaboration_agreements a on a.application_id = app.id
  left join public.rebook_source_links l on l.new_agreement_id = a.id
  where app.origin = 'INVITED'
    and case when l.id is null then app.created_at >= p_start_of_day else c.published_at >= p_start_of_day end;
$$;

create function command._emit_rebook_collaboration_fact(p_event text,a public.collaboration_agreements)
returns void language plpgsql set search_path = '' as $$
declare initiator uuid;
begin
  select created_by into initiator from public.agreement_versions where agreement_id = a.id and version_no = 1;
  if not exists (select 1 from public.profiles p
    where p.user_id in (initiator,a.model_user_id) and p.is_test)
    and not exists (select 1 from private.local_verification_subjects t
      where t.user_id in (initiator,a.model_user_id)) then
    perform command._outbox(p_event,'collaboration_agreement',a.id,
      jsonb_build_object('initiator_role',case when initiator = a.model_user_id then 'MODEL' else 'BRAND' end));
  end if;
end;
$$;

create function command.retention_rebook_collaboration(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'retention.rebookCollaboration';
  timestamp_pattern constant text := '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$';
  r record;
  p jsonb := req->'payload';
  source public.collaboration_agreements%rowtype;
  source_session public.collaboration_sessions%rowtype;
  source_terms jsonb;
  new_casting public.castings%rowtype;
  new_agreement public.collaboration_agreements%rowtype;
  new_session_id uuid;
  application_id uuid;
  proposal_id uuid;
  starts_at timestamptz;
  ends_at timestamptz;
  model_initiated boolean;
  state text := 'DRAFT';
  audit_id uuid;
  receipt jsonb;
begin
  select * into r from command._collaboration_lifecycle_request(
    jsonb_set(req,'{payload}','{}',false),scope,array[]::text[],true);
  if jsonb_typeof(p) is distinct from 'object' or not (p ?& array['starts_at','ends_at'])
    or p - array['starts_at','ends_at'] <> '{}'::jsonb
    or coalesce(p->>'starts_at','') !~ timestamp_pattern or coalesce(p->>'ends_at','') !~ timestamp_pattern then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_WINDOW');
  end if;
  begin
    starts_at := (p->>'starts_at')::timestamptz;
    ends_at := (p->>'ends_at')::timestamptz;
  exception when data_exception then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_WINDOW');
  end;
  if ends_at <= starts_at then perform public.raise_command_error('VALIDATION_ERROR','INVALID_REBOOK_WINDOW'); end if;

  perform 1 from public.profiles where user_id = r.actor for no key update;
  perform command._assert_active_actor(r.actor);
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  select * into source from public.collaboration_agreements where id = r.target_id;
  if not found then perform public.raise_command_error('NOT_FOUND','REBOOK_SOURCE_NOT_FOUND'); end if;
  select * into strict source_session from public.collaboration_sessions where id = source.session_id;
  model_initiated := r.actor = source.model_user_id;
  if not model_initiated and not command._casting_can_write(r.actor,source.brand_id,source_session.branch_id) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','REBOOK_PARTICIPANT_REQUIRED');
  end if;
  receipt := command._idempotency_begin(r.actor,scope,r.replay_key,encode(sha256(convert_to(
    jsonb_build_array(source.id,r.expected_version,p)::text,'UTF8')),'hex'));
  if receipt is not null then return receipt; end if;
  if source.version <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if source.agreement_status <> 'CONFIRMED' or source.confirmed_version_id is null or source.confirmed_at is null
    or source_session.session_status = 'CANCELLED'
    or not exists (select 1 from public.agreement_signatures s where s.agreement_version_id = source.confirmed_version_id
      and s.party = 'MODEL' and s.actor_user_id = source.model_user_id)
    or not exists (select 1 from public.agreement_signatures s where s.agreement_version_id = source.confirmed_version_id and s.party = 'BRAND') then
    perform public.raise_command_error('ILLEGAL_TRANSITION','REBOOK_SOURCE_NOT_CONFIRMED');
  end if;
  select * into strict new_casting from public.castings where id = source.casting_id;
  perform command._rebook_require_available(source.model_user_id,source.brand_id,r.actor,
    new_casting.created_by,source.confirmed_version_id);
  perform command._rate_limit(scope||':'||r.actor::text,10,3600);
  perform 1 from public.brands where id = source.brand_id for update;

  new_casting.starts_at := starts_at;
  new_casting.ends_at := ends_at;
  new_casting.resource_requirements := '[]'::jsonb;
  perform command._casting_check_publishable(new_casting);
  insert into public.castings(brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
    venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility)
  values (source.brand_id,source_session.branch_id,r.actor,new_casting.title,new_casting.description,new_casting.work_type,
    new_casting.venue_type,new_casting.venue_name,new_casting.venue_address_text,new_casting.area_id,
    starts_at,ends_at,1,new_casting.compensation_type,new_casting.compensation_summary,'INVITE_ONLY') returning * into new_casting;
  insert into public.collaboration_sessions(casting_id,brand_id,branch_id,starts_at,ends_at)
  values (new_casting.id,source.brand_id,source_session.branch_id,starts_at,ends_at) returning id into new_session_id;
  insert into public.casting_applications(casting_id,model_user_id,origin,application_status)
  values (new_casting.id,source.model_user_id,'INVITED','OFFERED') returning id into application_id;
  insert into public.collaboration_agreements(session_id,casting_id,application_id,model_user_id,brand_id)
  values (new_session_id,new_casting.id,application_id,source.model_user_id,source.brand_id) returning * into new_agreement;
  insert into public.rebook_source_links(new_agreement_id,source_type,source_id)
  values (new_agreement.id,'AGREEMENT',source.id);
  select terms into strict source_terms from public.agreement_versions where id = source.confirmed_version_id;
  proposal_id := command._collaboration_write_version(new_agreement.id,r.actor,
    command._rebook_draft_terms(source_terms,source_session.ends_at,new_casting));
  select * into new_agreement from public.collaboration_agreements where id = new_agreement.id;

  -- A model starts a request. Only a currently authorized brand actor can
  -- expose it to the invited model or submit the brand's casting for review.
  if not model_initiated then
    if command._casting_needs_review(new_casting) then
      perform command._casting_open_review(new_casting);
      state := 'PENDING_REVIEW';
    else
      perform command._casting_publish_approved(new_casting);
      state := 'INVITED';
    end if;
  end if;
  audit_id := command._audit(r.request_id,r.actor,'USER',scope,'collaboration_agreement',new_agreement.id,
    null,null,null,jsonb_build_object('source_agreement_id',source.id,'casting_id',new_casting.id,'state',state));
  perform command._emit_rebook_collaboration_fact('rebook_collab_started',new_agreement);
  if state = 'INVITED' then
    perform command._outbox('casting.published','casting',new_casting.id,jsonb_build_object('audit_event_id',audit_id));
  end if;
  receipt := jsonb_build_object('request_id',r.request_id,'entity_id',new_agreement.id,'version',new_agreement.version,
    'state',state,'next_action',jsonb_build_object('casting_id',new_casting.id,'session_id',new_session_id,
      'application_id',application_id,'agreement_version_id',proposal_id)::text,'audit_event_id',audit_id);
  perform command._idempotency_end(r.actor,scope,r.replay_key,receipt);
  return receipt;
end;
$$;

revoke all on function command._rebook_model_available(uuid),command._rebook_require_available(uuid,uuid,uuid,uuid,uuid),
  command._rebook_draft_terms(jsonb,timestamptz,public.castings),command._brand_daily_model_invites(uuid,timestamptz),
  command._emit_rebook_collaboration_fact(text,public.collaboration_agreements),command.retention_rebook_collaboration(jsonb)
from public,anon,authenticated,service_role,edge_command,edge_verification;
grant execute on function command.retention_rebook_collaboration(jsonb) to edge_command;

create or replace function authz._model_casting_applications()
returns setof public.casting_applications language sql stable security definer set search_path = '' as $$
  select a.* from public.casting_applications a
  join public.castings c on c.id = a.casting_id
  where (select authz.auth_is_active()) and a.model_user_id = (select auth.uid())
    and (c.published_at is not null or not exists (
      select 1 from public.collaboration_agreements ag join public.rebook_source_links l on l.new_agreement_id = ag.id
      where ag.application_id = a.id
    ));
$$;

create function command._rebook_source_for_casting(p_casting uuid)
returns public.collaboration_agreements language sql stable set search_path = '' as $$
  select src.* from public.rebook_source_links l
  join public.collaboration_agreements a on a.id = l.new_agreement_id
  join public.collaboration_agreements src on src.id = l.source_id
  where a.casting_id = p_casting and l.source_type = 'AGREEMENT';
$$;

create function command._rebook_check_brand_publication(c public.castings,p_source public.collaboration_agreements)
returns uuid language plpgsql set search_path = '' as $$
declare
  ctx jsonb := current_setting('beauty.command_context')::jsonb;
  actor uuid := (ctx->>'actor_id')::uuid;
  brand_writer uuid := case when ctx->>'scope' = 'admin.reviewCasting' then c.created_by else actor end;
  app public.casting_applications%rowtype;
  prior_creator uuid;
begin
  if brand_writer = p_source.model_user_id or not command._casting_can_write(brand_writer,c.brand_id,c.branch_id) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','REBOOK_BRAND_PUBLICATION_REQUIRED');
  end if;
  select created_by into strict prior_creator from public.castings where id = p_source.casting_id;
  perform command._rebook_require_available(p_source.model_user_id,c.brand_id,brand_writer,
    prior_creator,p_source.confirmed_version_id);
  select * into app from public.casting_applications where casting_id = c.id and model_user_id = p_source.model_user_id;
  if not found or app.origin <> 'INVITED' or app.application_status <> 'OFFERED' then
    perform public.raise_command_error('ILLEGAL_TRANSITION','REBOOK_INVITATION_CLOSED');
  end if;
  return brand_writer;
end;
$$;

create or replace function command._casting_open_review(c public.castings)
returns void language plpgsql set search_path = '' as $$
declare
  moderation_id uuid;
  source public.collaboration_agreements := command._rebook_source_for_casting(c.id);
  submitter uuid := c.created_by;
begin
  if source.id is not null then submitter := command._rebook_check_brand_publication(c,source); end if;
  insert into public.moderation_cases(case_code,category,severity,target_type,target_id,subject_user_id)
  values ('CAST-'||gen_random_uuid(),'FIRST_CASTING_REVIEW','NORMAL','CASTING',c.id,submitter)
  returning id into moderation_id;
  insert into private.casting_revision_reviews(casting_id,revision,case_id,decision)
  values (c.id,c.revision,moderation_id,'PENDING');
  update public.castings set created_by = submitter, review_required = true,version = version + 1 where id = c.id;
end;
$$;

create or replace function command._casting_publish_approved(c public.castings)
returns void language plpgsql set search_path = '' as $$
declare
  session_id uuid;
  session public.collaboration_sessions%rowtype;
  source public.collaboration_agreements := command._rebook_source_for_casting(c.id);
  publisher uuid := c.created_by;
  start_of_day timestamptz := (statement_timestamp() at time zone 'Africa/Cairo')::date::timestamp at time zone 'Africa/Cairo';
begin
  if source.id is not null then
    publisher := command._rebook_check_brand_publication(c,source);
    if command._brand_daily_model_invites(c.brand_id,start_of_day) >= command._brand_professional_invite_limit(c.brand_id) then
      perform public.raise_command_error('RATE_LIMITED','DAILY_MODEL_INVITE_LIMIT');
    end if;
    select * into session from public.collaboration_sessions where casting_id = c.id for update;
    if not found or session.session_status <> 'SCHEDULED'
      or (session.brand_id,session.branch_id,session.starts_at,session.ends_at)
        is distinct from (c.brand_id,c.branch_id,c.starts_at,c.ends_at) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','REBOOK_SESSION_NOT_PUBLISHABLE');
    end if;
    session_id := session.id;
  else
    insert into public.collaboration_sessions(casting_id,brand_id,branch_id,starts_at,ends_at)
    values (c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at) returning id into session_id;
  end if;
  update public.castings set casting_status = 'PUBLISHED',created_by = publisher,
    published_at = coalesce(published_at,clock_timestamp()),version = version + 1 where id = c.id;
  insert into public.session_resource_requirements(session_id,brand_id,branch_id,resource_id,units)
  select session_id,c.brand_id,c.branch_id,(item->>'resource_id')::uuid,(item->>'units')::integer
  from jsonb_array_elements(c.resource_requirements) item;
end;
$$;

create function private.guard_collaboration_rebook_casting()
returns trigger language plpgsql set search_path = '' as $$
begin
  if (new.visibility <> 'INVITE_ONLY' or new.model_slots <> 1
    or (old.casting_status = 'DRAFT' and (old.branch_id,old.starts_at,old.ends_at,old.venue_type,
        old.venue_name,old.venue_address_text,old.area_id) is distinct from (new.branch_id,new.starts_at,new.ends_at,
        new.venue_type,new.venue_name,new.venue_address_text,new.area_id)))
    and (command._rebook_source_for_casting(old.id)).id is not null then
    perform public.raise_command_error('ILLEGAL_TRANSITION','REBOOK_CASTING_STRUCTURE_LOCKED');
  end if;
  return new;
end;
$$;
create trigger guard_collaboration_rebook_casting
before update of visibility,model_slots,branch_id,starts_at,ends_at,venue_type,venue_name,venue_address_text,area_id
on public.castings for each row execute function private.guard_collaboration_rebook_casting();

create function private.guard_collaboration_rebook_application()
returns trigger language plpgsql set search_path = '' as $$
begin
  if (command._rebook_source_for_casting(new.casting_id)).id is not null then
    perform public.raise_command_error('FORBIDDEN_SCOPE','REBOOK_INVITEE_FIXED');
  end if;
  return new;
end;
$$;
create trigger guard_collaboration_rebook_application
before insert on public.casting_applications for each row execute function private.guard_collaboration_rebook_application();

create function private.guard_collaboration_rebook_confirmation()
returns trigger language plpgsql set search_path = '' as $$
declare
  source public.collaboration_agreements := command._rebook_source_for_casting(new.casting_id);
  casting_creator uuid;
  actor uuid;
begin
  if source.id is not null then
    actor := command._require_authenticated_actor('collaboration.confirmAgreement');
    select created_by into strict casting_creator from public.castings where id = new.casting_id;
    perform command._rebook_require_available(new.model_user_id,new.brand_id,actor,casting_creator,source.confirmed_version_id);
    if exists (select 1 from public.agreement_signatures sig
      where sig.agreement_version_id = new.confirmed_version_id and sig.party = 'BRAND'
        and command._directory_blocked(sig.actor_user_id,new.brand_id,new.model_user_id)) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','REBOOK_PAIR_BLOCKED');
    end if;
    if not exists (select 1 from public.profiles p where p.user_id = actor and p.is_test) then
      perform command._emit_rebook_collaboration_fact('rebook_collab_confirmed',new);
    end if;
  end if;
  return new;
end;
$$;
create trigger guard_collaboration_rebook_confirmation
before update of confirmed_version_id on public.collaboration_agreements for each row
when (old.confirmed_version_id is null and new.confirmed_version_id is not null and new.agreement_status = 'CONFIRMED')
execute function private.guard_collaboration_rebook_confirmation();

revoke all on function command._rebook_source_for_casting(uuid),
  command._rebook_check_brand_publication(public.castings,public.collaboration_agreements),
  private.guard_collaboration_rebook_casting(),private.guard_collaboration_rebook_application(),
  private.guard_collaboration_rebook_confirmation()
from public,anon,authenticated,service_role,edge_command,edge_verification;

-- Direct invitations and published rebooks share the daily brand quota.
create or replace function command._execute_casting_application(req jsonb, scope text)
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
      if command._brand_daily_model_invites(c.brand_id,start_of_day)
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
