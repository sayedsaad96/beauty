-- M6-08. Material changes produce a new immutable agreement version.
-- Command callers hold the agreement row lock before calling the write helper.
create function command._collaboration_normalize_terms(p_agreement uuid, p_terms jsonb)
returns jsonb language plpgsql stable set search_path = '' as $$
declare
  s public.collaboration_sessions%rowtype;
  c public.castings%rowtype;
  model_start timestamptz;
  model_end timestamptz;
  compensation jsonb;
  rights jsonb;
  item jsonb;
  normalized jsonb;
  seen text[] := '{}';
  scope text;
  timestamp_pattern constant text :=
    '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$';
begin
  select * into s from public.collaboration_sessions where id = (
    select session_id from public.collaboration_agreements where id = p_agreement
  );
  if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
  select * into c from public.castings where id=s.casting_id;

  if jsonb_typeof(p_terms) is distinct from 'object'
    or not (p_terms ?& array['model_window','venue','compensation','deliverables','responsibilities','rights'])
    or p_terms - array['model_window','venue','compensation','deliverables','responsibilities','rights'] <> '{}'::jsonb
    or jsonb_typeof(p_terms->'model_window') <> 'object'
    or not (p_terms->'model_window' ?& array['starts_at','ends_at'])
    or (p_terms->'model_window') - array['starts_at','ends_at'] <> '{}'::jsonb
    or jsonb_typeof(p_terms->'venue') <> 'object'
    or not (p_terms->'venue' ?& array['type','name','address_text'])
    or (p_terms->'venue') - array['type','name','address_text'] <> '{}'::jsonb
    or jsonb_typeof(p_terms->'compensation') <> 'object'
    or not (p_terms->'compensation' ?& array['type','payer','payee','amount','currency','due_at'])
    or (p_terms->'compensation') - array['type','payer','payee','amount','currency','due_at'] <> '{}'::jsonb
    or jsonb_typeof(p_terms->'deliverables') <> 'array'
    or jsonb_typeof(p_terms->'responsibilities') <> 'object'
    or not (p_terms->'responsibilities' ?& array['brand','model'])
    or (p_terms->'responsibilities') - array['brand','model'] <> '{}'::jsonb
    or jsonb_typeof(p_terms->'responsibilities'->'brand') <> 'array'
    or jsonb_typeof(p_terms->'responsibilities'->'model') <> 'array'
    or jsonb_typeof(p_terms->'rights') <> 'array' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_AGREEMENT_TERMS');
  end if;
  if coalesce(p_terms #>> '{model_window,starts_at}','') !~ timestamp_pattern
    or coalesce(p_terms #>> '{model_window,ends_at}','') !~ timestamp_pattern then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODEL_WINDOW');
  end if;
  begin
    model_start := (p_terms #>> '{model_window,starts_at}')::timestamptz;
    model_end := (p_terms #>> '{model_window,ends_at}')::timestamptz;
  exception when invalid_datetime_format or datetime_field_overflow then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODEL_WINDOW');
  end;
  if model_start < s.starts_at or model_end > s.ends_at or model_end <= model_start then
    perform public.raise_command_error('VALIDATION_ERROR','MODEL_WINDOW_OUTSIDE_SESSION');
  end if;
  if coalesce(p_terms #>> '{venue,type}','') not in ('STUDIO','SALON_PREMISES','PROFESSIONAL_VENUE')
    or jsonb_typeof(p_terms #> '{venue,name}') <> 'string' or length(btrim(p_terms #>> '{venue,name}')) not between 1 and 500
    or jsonb_typeof(p_terms #> '{venue,address_text}') <> 'string' or length(btrim(p_terms #>> '{venue,address_text}')) not between 1 and 2000 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_AGREEMENT_VENUE');
  end if;
  if p_terms #>> '{venue,type}' is distinct from c.venue_type::text
    or p_terms #>> '{venue,name}' is distinct from c.venue_name
    or p_terms #>> '{venue,address_text}' is distinct from c.venue_address_text then
    perform public.raise_command_error('VALIDATION_ERROR','AGREEMENT_VENUE_MISMATCH');
  end if;
  compensation := p_terms->'compensation';
  if coalesce(compensation->>'type','') not in ('PAID','TFP','NEGOTIABLE') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMPENSATION');
  end if;
  if compensation->>'type' = 'PAID' or compensation->'amount' <> 'null'::jsonb then
    if compensation->>'type' = 'NEGOTIABLE'
      or coalesce(compensation->>'payer','') not in ('BRAND','MODEL')
      or coalesce(compensation->>'payee','') not in ('BRAND','MODEL')
      or compensation->>'payer'=compensation->>'payee'
      or (case when jsonb_typeof(compensation->'amount') = 'number'
        then (compensation->>'amount')::numeric <= 0 else true end)
      or coalesce(compensation->>'currency','') !~ '^[A-Z]{3}$'
      or coalesce(compensation->>'due_at','') !~ timestamp_pattern then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMPENSATION');
    end if;
    begin perform (compensation->>'due_at')::timestamptz;
    exception when invalid_datetime_format or datetime_field_overflow then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMPENSATION');
    end;
  elsif compensation->'currency' <> 'null'::jsonb or compensation->'due_at' <> 'null'::jsonb
    or (compensation->>'type' = 'NEGOTIABLE' and
      (compensation->'payer' <> 'null'::jsonb or compensation->'payee' <> 'null'::jsonb))
    or ((compensation->'payer' <> 'null'::jsonb or compensation->'payee' <> 'null'::jsonb) and (
      coalesce(compensation->>'payer','') not in ('BRAND','MODEL')
      or coalesce(compensation->>'payee','') not in ('BRAND','MODEL')
      or compensation->>'payer'=compensation->>'payee')) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMPENSATION');
  end if;
  if compensation->>'type' = 'TFP' and jsonb_array_length(p_terms->'deliverables') = 0 then
    perform public.raise_command_error('VALIDATION_ERROR','TFP_DELIVERABLES_REQUIRED');
  end if;
  if jsonb_array_length(p_terms->'deliverables') > 100
    or jsonb_array_length(p_terms #> '{responsibilities,brand}') > 100
    or jsonb_array_length(p_terms #> '{responsibilities,model}') > 100
    or jsonb_array_length(p_terms->'rights') > 4 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_AGREEMENT_TERMS');
  end if;
  for item in select value from jsonb_array_elements(p_terms->'deliverables') loop
    if jsonb_typeof(item) <> 'object' or not (item ?& array['type','quantity','owed_by','due_at']) or item - array['type','quantity','owed_by','due_at'] <> '{}'::jsonb
      or jsonb_typeof(item->'type') <> 'string' or length(btrim(item->>'type')) not between 1 and 100
      or (case when jsonb_typeof(item->'quantity') = 'number' then
        (item->>'quantity')::numeric not between 1 and 2147483647
        or (item->>'quantity')::numeric <> trunc((item->>'quantity')::numeric) else true end)
      or coalesce(item->>'owed_by','') not in ('BRAND','MODEL')
      or (item->'due_at' <> 'null'::jsonb and coalesce(item->>'due_at','') !~ timestamp_pattern) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_DELIVERABLE');
    end if;
    if item->'due_at' <> 'null'::jsonb then
      begin perform (item->>'due_at')::timestamptz;
      exception when invalid_datetime_format or datetime_field_overflow then
        perform public.raise_command_error('VALIDATION_ERROR','INVALID_DELIVERABLE');
      end;
    end if;
  end loop;
  for item in select value from jsonb_array_elements(p_terms->'responsibilities'->'brand')
    union all select value from jsonb_array_elements(p_terms->'responsibilities'->'model') loop
    if jsonb_typeof(item) <> 'string' or length(btrim(item #>> '{}')) = 0 or length(item #>> '{}') > 1000 then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESPONSIBILITIES');
    end if;
  end loop;
  for item in select value from jsonb_array_elements(p_terms->'rights') loop
    scope := item->>'scope';
    if jsonb_typeof(item) <> 'object' or not (item ?& array['scope','allowed','limits']) or item - array['scope','allowed','limits'] <> '{}'::jsonb
      or coalesce(scope,'') not in ('PORTFOLIO','SOCIAL_MEDIA','PAID_ADVERTISING','OTHER_COMMERCIAL')
      or scope = any(seen) or jsonb_typeof(item->'allowed') <> 'boolean' or jsonb_typeof(item->'limits') <> 'object' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS');
    end if;
    seen := array_append(seen,scope);
  end loop;
  select jsonb_agg(coalesce(entry.item,jsonb_build_object('scope',r.scope,'allowed',false,'limits','{}'::jsonb)) order by r.scope)
    into rights
  from unnest(enum_range(null::public.rights_scope)) r(scope)
  left join lateral (select e.item from jsonb_array_elements(p_terms->'rights') e(item)
    where e.item->>'scope'=r.scope::text) entry on true;
  normalized := p_terms || jsonb_build_object('rights',rights,
    'model_window',jsonb_build_object('starts_at',model_start,'ends_at',model_end));
  return normalized;
end;
$$;

create function command._collaboration_write_version(p_agreement uuid, p_actor uuid, p_terms jsonb)
returns uuid language plpgsql set search_path = '' as $$
declare normalized jsonb; version_id uuid; version_no integer;
begin
  normalized := command._collaboration_normalize_terms(p_agreement,p_terms);
  select coalesce(max(v.version_no),0) + 1 into version_no from public.agreement_versions v where v.agreement_id = p_agreement;
  insert into public.agreement_versions(agreement_id,version_no,terms,created_by)
  values(p_agreement,version_no,normalized,p_actor) returning id into version_id;
  insert into public.agreement_rights(agreement_version_id,scope,allowed,limits)
  select version_id,(item->>'scope')::public.rights_scope,(item->>'allowed')::boolean,item->'limits'
  from jsonb_array_elements(normalized->'rights') item;
  update public.collaboration_agreements set active_version_id = version_id, version = version + 1 where id = p_agreement;
  return version_id;
end;
$$;

create function command._collaboration_can_sign(p_actor uuid, a public.collaboration_agreements)
returns boolean language sql stable set search_path = '' as $$
  select a.model_user_id = p_actor or (
    exists (select 1 from auth.users u where u.id = p_actor and u.deleted_at is null
      and nullif(u.phone,'') is not null and u.phone_confirmed_at is not null)
    and exists (
      select 1 from public.collaboration_sessions s join public.brand_memberships m on m.brand_id = a.brand_id
      where s.id = a.session_id and m.user_id = p_actor and m.status = 'ACTIVE'
        and (m.member_role = 'OWNER' or (
          (s.branch_id is null or exists (select 1 from public.branches b
            where b.id=s.branch_id and b.brand_id=a.brand_id and b.status='ACTIVE'))
          and exists (select 1 from public.branch_permissions bp
            where bp.membership_id=m.id and bp.permission='SIGN_COLLABORATION'
              and (bp.branch_id is null or bp.branch_id=s.branch_id))
        ))
    )
  );
$$;

create function command._collaboration_offer_authorized(p_actor uuid, a public.collaboration_agreements)
returns boolean language sql stable set search_path = '' as $$
  select a.model_user_id = p_actor or exists (
    select 1 from public.collaboration_sessions s
    where s.id = a.session_id and command._casting_can_write(p_actor,a.brand_id,s.branch_id)
  );
$$;

create function command._collaboration_ready_to_confirm(p_model uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.model_profiles m join public.verification_checks v on v.subject_user_id=m.user_id
    where m.user_id=p_model and m.status='ACTIVE' and m.eligibility_state='ELIGIBLE'
      and v.result='PASSED' and v.checked_at <= statement_timestamp() and v.expires_at > statement_timestamp()
      and v.reference_media_version=m.profile_photo_version
  );
$$;

create function command._execute_collaboration_terms(req jsonb, p_scope text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  actor uuid; p jsonb := req->'payload'; a public.collaboration_agreements%rowtype; application public.casting_applications%rowtype;
  casting public.castings%rowtype; session public.collaboration_sessions%rowtype; target_is_application boolean := false; agreement_exists boolean := false;
  version_id uuid; result jsonb; rid uuid; replay_key uuid; expected numeric; target uuid;
  audit_id uuid;
  can_sign boolean;
  signing_party text;
  fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
  actor := command._require_authenticated_actor(p_scope);
  if jsonb_typeof(req) is distinct from 'object' or not(req ?& fields) or req - fields <> '{}'::jsonb
    or req->>'command' is distinct from p_scope or coalesce(req->>'request_id','') !~* uuid_pattern
    or coalesce(req->>'idempotency_key','') !~* uuid_pattern or coalesce(req->>'aggregate_id','') !~* uuid_pattern
    or jsonb_typeof(req->'expected_version') <> 'number' or jsonb_typeof(p) <> 'object' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
  end if;
  if p_scope = 'collaboration.offerOrCounter' then
    if p - 'terms' <> '{}'::jsonb or jsonb_typeof(p->'terms') is distinct from 'object' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_OFFER_REQUEST');
    end if;
  else
    if not(p ? 'agreement_version_id') or p - array['agreement_version_id'] <> '{}'::jsonb
      or coalesce(p->>'agreement_version_id','') !~* uuid_pattern then perform public.raise_command_error('VALIDATION_ERROR','INVALID_APPROVAL_REQUEST'); end if;
  end if;
  target := (req->>'aggregate_id')::uuid; expected := (req->>'expected_version')::numeric;
  if expected not between 1 and 2147483647 or expected <> trunc(expected) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION');
  end if;
  rid := (req->>'request_id')::uuid; replay_key := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,p_scope,replay_key,encode(sha256(convert_to(jsonb_build_array(target,expected::integer,p)::text,'UTF8')),'hex'));
  perform 1 from public.profiles where user_id = actor for no key update; perform command._assert_active_actor(actor);
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  -- The application locator supports the first offer. Every path then locks
  -- casting, session, application and agreement in the same order.
  select * into application from public.casting_applications where id = target;
  if found and p_scope = 'collaboration.offerOrCounter' then
    target_is_application := true;
  elsif found then
    perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND');
  else
    select ca.* into application from public.casting_applications ca join public.collaboration_agreements ag on ag.application_id=ca.id
      where ag.id=target;
    if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
  end if;
  select * into casting from public.castings where id=application.casting_id for update;
  select * into session from public.collaboration_sessions where casting_id=casting.id for update;
  select * into application from public.casting_applications where id=application.id for update;
  select * into a from public.collaboration_agreements where application_id=application.id for update;
  agreement_exists := found;
  if not agreement_exists and not target_is_application then
    perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND');
  end if;
  if session.id is null then perform public.raise_command_error('NOT_FOUND','COLLABORATION_SESSION_NOT_FOUND'); end if;
  if not agreement_exists then
    a.session_id := session.id;
    a.model_user_id := application.model_user_id;
    a.brand_id := casting.brand_id;
    a.agreement_status := 'DRAFT';
  end if;
  can_sign := command._collaboration_can_sign(actor,a);
  signing_party := case when actor=a.model_user_id then 'MODEL' else 'BRAND' end;
  if (p_scope='collaboration.offerOrCounter' and not command._collaboration_offer_authorized(actor,a)
      and not (agreement_exists and a.agreement_status='DRAFT' and can_sign))
    or (p_scope='collaboration.approveTerms' and not can_sign) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_PERMISSION_REQUIRED');
  end if;
  if result is not null then return result; end if;
  if target_is_application and agreement_exists then
    perform public.raise_command_error('VERSION_CONFLICT','OFFER_AGREEMENT_TARGET_REQUIRED');
  end if;
  if p_scope='collaboration.approveTerms' then
    version_id := (p->>'agreement_version_id')::uuid;
    if a.active_version_id is distinct from version_id then
      perform public.raise_command_error('TERMS_VERSION_CHANGED','TERMS_VERSION_CHANGED');
    end if;
  end if;
  if (target_is_application and application.version <> expected) or (not target_is_application and a.version <> expected) then
    perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
  end if;
  if not authz.auth_brand_trusted(casting.brand_id) then
    perform public.raise_command_error('NOT_TRUSTED','CASTING_TRUST_REQUIRED');
  end if;
  if command._directory_blocked(actor,casting.brand_id,a.model_user_id)
    or command._directory_blocked(casting.created_by,casting.brand_id,a.model_user_id)
    or not exists (select 1 from public.model_profiles m join public.profiles pr on pr.user_id=m.user_id
      where m.user_id=a.model_user_id and m.status='ACTIVE' and pr.account_status='ACTIVE') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_PARTIES_UNAVAILABLE');
  end if;
  if casting.casting_status <> 'PUBLISHED' or session.session_status <> 'SCHEDULED'
    or session.starts_at <= statement_timestamp()
    or application.application_status not in ('SUBMITTED','SHORTLISTED','OFFERED','COUNTER_PROPOSED') then
    perform public.raise_command_error('ILLEGAL_TRANSITION','AGREEMENT_CANNOT_BE_OFFERED');
  end if;
  if p_scope = 'collaboration.offerOrCounter' then
    if a.agreement_status not in ('DRAFT','AWAITING_APPROVALS') or a.confirmed_version_id is not null then
      perform public.raise_command_error('ILLEGAL_TRANSITION','AGREEMENT_CANNOT_BE_OFFERED');
    end if;
    if actor = a.model_user_id and (a.active_version_id is null or a.agreement_status <> 'AWAITING_APPROVALS'
      or not exists (select 1 from public.agreement_signatures s join public.agreement_versions v on v.id=s.agreement_version_id where v.id=a.active_version_id and s.party='BRAND')) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','SIGNED_OFFER_REQUIRED_FOR_COUNTER');
    end if;
    if a.agreement_status <> 'DRAFT' and not can_sign then
      perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_SIGNATURE_REQUIRED');
    end if;
    if not agreement_exists then
      insert into public.collaboration_agreements(session_id,casting_id,application_id,model_user_id,brand_id)
      values(session.id,casting.id,application.id,application.model_user_id,casting.brand_id) returning * into a;
    end if;
    -- An invited proposal already owns draft version 1. Sending the exact
    -- proposal must not manufacture a second version or agreement.
    if a.agreement_status = 'DRAFT' and a.active_version_id is not null
      and (select v.terms from public.agreement_versions v where v.id = a.active_version_id)
          = command._collaboration_normalize_terms(a.id,p->'terms') then
      version_id := a.active_version_id;
    else
      version_id := command._collaboration_write_version(a.id,actor,p->'terms');
    end if;
    if can_sign then
      insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
      values(version_id,signing_party,actor);
      update public.collaboration_agreements set agreement_status='AWAITING_APPROVALS',version=version+1 where id=a.id;
      update public.casting_applications set application_status=case when actor=a.model_user_id then 'COUNTER_PROPOSED'::public.application_status else 'OFFERED'::public.application_status end,version=version+1 where id=application.id;
    end if;
  else
    if a.agreement_status <> 'AWAITING_APPROVALS' then
      perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_SIGNATURE_REQUIRED');
    end if;
    if exists (select 1 from public.agreement_signatures sig where sig.agreement_version_id=version_id
      and (sig.actor_user_id=actor or sig.party=signing_party)) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','SIGNATURE_PARTY_DUPLICATE');
    end if;
    if not exists (select 1 from public.agreement_signatures sig
      where sig.agreement_version_id=version_id and sig.party<>signing_party) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','COUNTERPARTY_SIGNATURE_REQUIRED');
    end if;
    insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
    values(version_id,signing_party,actor);
    update public.collaboration_agreements set agreement_status=case when command._collaboration_ready_to_confirm(a.model_user_id)
      then 'READY_TO_CONFIRM'::public.agreement_status else 'AWAITING_VERIFICATION'::public.agreement_status end,
      version=version+1 where id=a.id;
    update public.casting_applications set application_status='ACCEPTED',version=version+1 where id=application.id;
  end if;
  select * into a from public.collaboration_agreements where id=a.id;
  audit_id := command._audit(rid,actor,'USER',p_scope,'collaboration_agreement',a.id,null,null,
    jsonb_build_object('version',expected::integer),jsonb_build_object('version',a.version,'agreement_status',a.agreement_status));
  if a.agreement_status <> 'DRAFT' then
    perform command._outbox('collaboration.terms_changed','collaboration_agreement',a.id,
      jsonb_build_object('audit_event_id',audit_id,'state',a.agreement_status,'agreement_version_id',version_id));
  end if;
  result := jsonb_build_object('request_id',rid,'entity_id',a.id,'state',a.agreement_status,'version',a.version,
    'next_action',jsonb_build_object('agreement_version_id',version_id)::text,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,p_scope,replay_key,result);
  return result;
end;
$$;

create function command.collaboration_offer_or_counter(jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select command._execute_collaboration_terms($1,'collaboration.offerOrCounter');
$$;
create function command.collaboration_approve_terms(jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select command._execute_collaboration_terms($1,'collaboration.approveTerms');
$$;

revoke all on function command._collaboration_normalize_terms(uuid,jsonb), command._collaboration_write_version(uuid,uuid,jsonb),
  command._collaboration_can_sign(uuid,public.collaboration_agreements), command._collaboration_offer_authorized(uuid,public.collaboration_agreements),
  command._collaboration_ready_to_confirm(uuid),
  command._execute_collaboration_terms(jsonb,text), command.collaboration_offer_or_counter(jsonb), command.collaboration_approve_terms(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function command.collaboration_offer_or_counter(jsonb), command.collaboration_approve_terms(jsonb) to edge_command;
