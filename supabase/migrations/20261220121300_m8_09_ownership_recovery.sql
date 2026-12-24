alter table public.brand_ownership_recovery_requests
  add column case_id uuid unique references public.moderation_cases(id),
  add column owner_at_submission uuid references auth.users(id),
  add column first_recommendation text check (first_recommendation in ('APPROVE','REJECT')),
  add column version integer not null default 1 check (version>0);
create unique index recovery_one_open_request_per_actor on public.brand_ownership_recovery_requests(brand_id,requester_user_id)
where status in ('SUBMITTED','IN_REVIEW','PENDING_SECOND_REVIEW');

-- Send only the requester's state through the ordinary user API.
revoke select on public.brand_ownership_recovery_requests from authenticated;
create function authz._my_brand_recovery_requests()
returns table(id uuid,brand_id uuid,status text,created_at timestamptz,decided_at timestamptz,version integer)
language sql stable security definer set search_path='' as $$
  select r.id,r.brand_id,r.status,r.created_at,r.decided_at,r.version
  from public.brand_ownership_recovery_requests r where r.requester_user_id=(select auth.uid());
$$;
revoke all on function authz._my_brand_recovery_requests() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._my_brand_recovery_requests() to authenticated;
create view public.v_my_brand_recovery_requests with (security_invoker=true) as
select * from authz._my_brand_recovery_requests();

create function authz._admin_brand_recovery_requests()
returns table(id uuid,case_id uuid,brand_id uuid,requester_user_id uuid,owner_at_submission uuid,
  phone_last_two text,evidence_refs jsonb,status text,first_reviewer_id uuid,first_recommendation text,
  second_reviewer_id uuid,created_at timestamptz,decided_at timestamptz,version integer)
language sql stable security definer set search_path='' as $$
  select r.id,r.case_id,r.brand_id,r.requester_user_id,r.owner_at_submission,right(r.claimed_new_phone,2),
    r.evidence_refs,r.status,r.first_reviewer_id,r.first_recommendation,r.second_reviewer_id,r.created_at,r.decided_at,r.version
  from public.brand_ownership_recovery_requests r where (select authz.auth_admin_can('RECOVERY_REVIEW'));
$$;
revoke all on function authz._admin_brand_recovery_requests() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_brand_recovery_requests() to authenticated;
create view public.v_admin_brand_recovery_requests with (security_invoker=true) as
select * from authz._admin_brand_recovery_requests();
revoke all on public.v_my_brand_recovery_requests,public.v_admin_brand_recovery_requests from public,anon,authenticated,service_role,edge_command;
grant select on public.v_my_brand_recovery_requests,public.v_admin_brand_recovery_requests to authenticated;

create function command._recovery_verified_phone(p_actor uuid)
returns text language plpgsql set search_path='' as $$
declare phone_e164 text;
begin
  select private.auth_phone_e164(u.phone) into phone_e164
  from auth.users u where u.id=p_actor and u.phone_confirmed_at is not null and u.deleted_at is null for share;
  if phone_e164 is null then perform public.raise_command_error('FORBIDDEN_SCOPE','RECOVERY_VERIFIED_PHONE_REQUIRED'); end if;
  perform 1 from public.profiles where user_id=p_actor for no key update;
  perform command._assert_active_actor(p_actor);
  return phone_e164;
end;
$$;

create function command.brand_request_ownership_recovery(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'brand.requestOwnershipRecovery';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  brand uuid;
  old_owner uuid;
  new_phone text;
  case_id uuid;
  target uuid;
  audit_id uuid;
  idem uuid;
  request_id uuid;
  result jsonb;
begin
  perform command._share_envelope(req,scope);
  if p-array['brand_slug','evidence_refs']<>'{}'::jsonb
    or coalesce(p->>'brand_slug','') !~ '^[a-z0-9][a-z0-9-]{1,78}[a-z0-9]$'
    or jsonb_typeof(p->'evidence_refs') is distinct from 'array' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RECOVERY_REQUEST');
  end if;
  if jsonb_array_length(p->'evidence_refs') not between 2 and 3
    or exists (
      select 1 from jsonb_array_elements(p->'evidence_refs') e
      where jsonb_typeof(e)<>'object' or e-array['type','reference']<>'{}'::jsonb
        or coalesce(e->>'type','') not in ('BRAND_OWNERSHIP','PREVIOUS_BRAND_CONTROL','ADDITIONAL_REFERENCE')
        or jsonb_typeof(e->'reference') is distinct from 'string'
        or char_length(btrim(e->>'reference')) not between 3 and 160
    ) or not (p->'evidence_refs' @> '[{"type":"BRAND_OWNERSHIP"},{"type":"PREVIOUS_BRAND_CONTROL"}]'::jsonb)
    or exists(select 1 from jsonb_array_elements(p->'evidence_refs') e group by e->>'type' having count(*)>1)
    or (select count(distinct lower(btrim(e->>'reference'))) from jsonb_array_elements(p->'evidence_refs') e)
      <>jsonb_array_length(p->'evidence_refs') then
    perform public.raise_command_error('VALIDATION_ERROR','RECOVERY_EVIDENCE_CHECKLIST_REQUIRED');
  end if;

  idem := (req->>'idempotency_key')::uuid;
  request_id := (req->>'request_id')::uuid;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(p::text,'UTF8')),'hex'));
  new_phone := command._recovery_verified_phone(actor);
  if result is not null then return result; end if;
  perform pg_advisory_xact_lock_shared(73024002);
  select b.id,m.user_id into brand,old_owner
  from public.brands b join public.brand_memberships m on m.brand_id=b.id and m.member_role='OWNER' and m.status='ACTIVE'
  where b.slug=p->>'brand_slug';
  if brand is null then perform public.raise_command_error('NOT_FOUND','RECOVERY_BRAND_NOT_FOUND'); end if;
  if old_owner=actor then perform public.raise_command_error('VALIDATION_ERROR','RECOVERY_CURRENT_OWNER'); end if;
  if exists(select 1 from public.brand_memberships m where m.user_id=actor and m.member_role='OWNER' and m.status='ACTIVE') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','RECOVERY_REQUESTER_OWNS_BRAND');
  end if;
  perform command._rate_limit(scope || ':' || actor::text,86400,3);
  if exists(select 1 from public.brand_ownership_recovery_requests r where r.brand_id=brand and r.requester_user_id=actor
    and r.status in ('SUBMITTED','IN_REVIEW','PENDING_SECOND_REVIEW')) then
    perform public.raise_command_error('VERSION_CONFLICT','RECOVERY_REQUEST_ALREADY_PENDING');
  end if;

  insert into public.moderation_cases(case_code,category,severity,target_type,target_id,subject_user_id)
  values ('RCV-' || gen_random_uuid(),'OWNERSHIP_RECOVERY','HIGH','BRAND',brand,actor)
  returning id into case_id;
  insert into public.brand_ownership_recovery_requests(brand_id,requester_user_id,claimed_new_phone,evidence_refs,
    owner_at_submission,case_id)
  values (brand,actor,new_phone,p->'evidence_refs',old_owner,case_id) returning id into target;
  audit_id := command._audit(request_id,actor,'USER',scope,'brand_ownership_recovery',target,
    null,null,null,jsonb_build_object('brand_id',brand,'state','SUBMITTED'));
  result := jsonb_build_object('request_id',request_id,'entity_id',target,'state','SUBMITTED',
    'version',1,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
end;
$$;

create function command.admin_review_recovery(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.reviewRecovery';
  actor uuid := command._require_admin(scope,'RECOVERY_REVIEW',true);
  p jsonb := req->'payload';
  review_step text := p->>'step';
  decision text := p->>'decision';
  reason text := p->>'reason_code';
  target uuid;
  expected integer;
  request_id uuid;
  idem uuid;
  audit_id uuid;
  event_id uuid;
  owner_now uuid;
  recovery public.brand_ownership_recovery_requests%rowtype;
  state text;
  result jsonb;
begin
  if not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
    or req->>'command' is distinct from scope or jsonb_typeof(p) is distinct from 'object'
    or p-array['step','decision','reason_code']<>'{}'::jsonb
    or coalesce(review_step,'') not in ('FIRST','SECOND') or coalesce(decision,'') not in ('APPROVE','REJECT')
    or (decision='APPROVE' and reason is distinct from 'EVIDENCE_VERIFIED')
    or (decision='REJECT' and coalesce(reason,'') not in ('INSUFFICIENT_EVIDENCE','IDENTITY_UNCONFIRMED','OWNER_CHANGED'))
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'expected_version') is distinct from 'number'
    or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,9}$'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RECOVERY_REVIEW');
  end if;
  target := (req->>'aggregate_id')::uuid;
  expected := (req->>'expected_version')::int;
  request_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;
  select * into recovery from public.brand_ownership_recovery_requests r where r.id=target for update;
  if not found or recovery.case_id is null or recovery.owner_at_submission is null then
    perform public.raise_command_error('NOT_FOUND','RECOVERY_REQUEST_NOT_FOUND');
  end if;
  if recovery.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','RECOVERY_VERSION_CHANGED'); end if;
  if actor in (recovery.requester_user_id,recovery.owner_at_submission)
    or (review_step='SECOND' and actor=recovery.first_reviewer_id) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','RECOVERY_REVIEWER_CONFLICT');
  end if;
  if review_step='SECOND' and decision='APPROVE'
    and command._recovery_verified_phone(recovery.requester_user_id) is distinct from recovery.claimed_new_phone then
    perform public.raise_command_error('FORBIDDEN_SCOPE','RECOVERY_PHONE_CHANGED');
  end if;
  perform pg_advisory_xact_lock(73024002);
  select m.user_id into owner_now from public.brand_memberships m
  where m.brand_id=recovery.brand_id and m.member_role='OWNER' and m.status='ACTIVE' for update;
  if actor=owner_now then perform public.raise_command_error('FORBIDDEN_SCOPE','RECOVERY_REVIEWER_CONFLICT'); end if;

  if review_step='FIRST' then
    if recovery.status not in ('SUBMITTED','IN_REVIEW') or recovery.first_reviewer_id is not null then
      perform public.raise_command_error('ILLEGAL_TRANSITION','RECOVERY_FIRST_REVIEW_UNAVAILABLE');
    end if;
    state := 'PENDING_SECOND_REVIEW';
    update public.brand_ownership_recovery_requests r set status=state,first_reviewer_id=actor,
      first_recommendation=decision,version=r.version+1 where r.id=target returning * into recovery;
    update public.moderation_cases set case_status='PENDING_SECOND_REVIEW',assigned_to=actor,version=version+1 where id=recovery.case_id;
  else
    if recovery.status<>'PENDING_SECOND_REVIEW' or recovery.first_reviewer_id is null then
      perform public.raise_command_error('ILLEGAL_TRANSITION','RECOVERY_FIRST_REVIEW_REQUIRED');
    end if;
    if decision='APPROVE' then
      if recovery.first_recommendation is distinct from 'APPROVE' then
        perform public.raise_command_error('FORBIDDEN_SCOPE','RECOVERY_TWO_APPROVALS_REQUIRED');
      end if;
      if owner_now is distinct from recovery.owner_at_submission then
        perform public.raise_command_error('VERSION_CONFLICT','RECOVERY_OWNER_CHANGED');
      end if;
      if exists(select 1 from public.brand_memberships m where m.user_id=recovery.requester_user_id
        and m.member_role='OWNER' and m.status='ACTIVE') then
        perform public.raise_command_error('FORBIDDEN_SCOPE','RECOVERY_REQUESTER_OWNS_BRAND');
      end if;
      update public.brand_memberships m set status='REVOKED'
      where m.brand_id=recovery.brand_id and m.user_id=owner_now and m.member_role='OWNER' and m.status='ACTIVE';
      insert into public.brand_memberships(brand_id,user_id,member_role,status,accepted_at)
      values (recovery.brand_id,recovery.requester_user_id,'OWNER','ACTIVE',clock_timestamp())
      on conflict (brand_id,user_id) do update
      set member_role='OWNER',status='ACTIVE',accepted_at=excluded.accepted_at,invite_token_hash=null,invite_expires_at=null;
      state := 'APPROVED';
      event_id := command._outbox('brand.ownership_recovered','brand_ownership_recovery',target,'{}');
      insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
      select recipient,event_id,'SAFETY_ALERT','brand_ownership_recovery_completed','brand',recovery.brand_id
      from unnest(array[owner_now,recovery.requester_user_id]) as participant(recipient);
    else
      state := 'REJECTED';
    end if;

    update public.brand_ownership_recovery_requests r set status=state,second_reviewer_id=actor,
      decided_at=clock_timestamp(),version=r.version+1 where r.id=target returning * into recovery;
    update public.moderation_cases c set case_status='DECIDED',decision_code=state,decision_reason=reason,
      decided_by=actor,second_reviewer_id=actor,decided_at=clock_timestamp(),version=c.version+1 where c.id=recovery.case_id;
  end if;

  audit_id := command._audit(request_id,actor,'ADMIN',scope,'brand_ownership_recovery',target,
    reason,null,null,jsonb_build_object('brand_id',recovery.brand_id,'state',state,'step',review_step,'decision',decision));
  result := jsonb_build_object('request_id',request_id,'entity_id',target,'state',state,
    'version',recovery.version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_RECOVERY_REVIEW');
  return null;
end;
$$;

revoke all on function command._recovery_verified_phone(uuid),command.brand_request_ownership_recovery(jsonb),
  command.admin_review_recovery(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.brand_request_ownership_recovery(jsonb),command.admin_review_recovery(jsonb) to edge_command;
