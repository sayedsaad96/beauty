-- M6-11 amendments deliberately keep the confirmed version and allocations
-- authoritative until every affected party has signed and one transaction can
-- replace every allocation.  Proposal rows are private implementation state:
-- clients learn only the version that they themselves are allowed to sign.
create table private.collaboration_agreement_amendments (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  agreement_version_id uuid not null unique,
  base_confirmed_version_id uuid not null,
  status text not null default 'AWAITING_APPROVALS' check (status in ('AWAITING_APPROVALS','APPLIED','SUPERSEDED')),
  created_by uuid not null references auth.users(id), created_at timestamptz not null default clock_timestamp(),
  applied_at timestamptz,
  foreign key (agreement_id,agreement_version_id) references public.agreement_versions(agreement_id,id),
  foreign key (agreement_id,base_confirmed_version_id) references public.agreement_versions(agreement_id,id)
);
create unique index collaboration_one_pending_agreement_amendment on private.collaboration_agreement_amendments(agreement_id)
  where status='AWAITING_APPROVALS';
create table private.collaboration_session_amendments (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.collaboration_sessions(id),
  starts_at timestamptz not null, ends_at timestamptz not null, status text not null default 'AWAITING_APPROVALS'
    check (status in ('AWAITING_APPROVALS','APPLIED','SUPERSEDED')),
  created_by uuid not null references auth.users(id), created_at timestamptz not null default clock_timestamp(), applied_at timestamptz,
  check (ends_at > starts_at)
);
create unique index collaboration_one_pending_session_amendment on private.collaboration_session_amendments(session_id)
  where status='AWAITING_APPROVALS';
create table private.collaboration_session_amendment_agreements (
  amendment_id uuid not null references private.collaboration_session_amendments(id) on delete cascade,
  agreement_id uuid not null references public.collaboration_agreements(id),
  agreement_version_id uuid not null unique,
  base_confirmed_version_id uuid not null,
  primary key (amendment_id,agreement_id),
  foreign key (agreement_id,agreement_version_id) references public.agreement_versions(agreement_id,id),
  foreign key (agreement_id,base_confirmed_version_id) references public.agreement_versions(agreement_id,id)
);
revoke all on private.collaboration_agreement_amendments, private.collaboration_session_amendments,
  private.collaboration_session_amendment_agreements from public,anon,authenticated,service_role,edge_command;
alter table private.collaboration_agreement_amendments enable row level security;
alter table private.collaboration_session_amendments enable row level security;
alter table private.collaboration_session_amendment_agreements enable row level security;

create function command._collaboration_write_amendment_version(p_agreement uuid,p_actor uuid,p_terms jsonb)
returns uuid language plpgsql set search_path='' as $$
declare normalized jsonb; version_id uuid; version_no integer;
begin
  normalized:=command._collaboration_normalize_terms(p_agreement,p_terms);
  select coalesce(max(v.version_no),0)+1 into version_no from public.agreement_versions v where v.agreement_id=p_agreement;
  insert into public.agreement_versions(agreement_id,version_no,terms,created_by) values(p_agreement,version_no,normalized,p_actor) returning id into version_id;
  insert into public.agreement_rights(agreement_version_id,scope,allowed,limits)
    select version_id,(x->>'scope')::public.rights_scope,(x->>'allowed')::boolean,x->'limits' from jsonb_array_elements(normalized->'rights') x;
  return version_id;
end $$;

create function command._collaboration_amendment_party(p_actor uuid,a public.collaboration_agreements)
returns text language plpgsql stable set search_path='' as $$
begin
  if p_actor=a.model_user_id then return 'MODEL'; end if;
  if command._collaboration_can_sign(p_actor,a) then return 'BRAND'; end if;
  perform public.raise_command_error('FORBIDDEN_SCOPE','AGREEMENT_AMENDMENT_PERMISSION_REQUIRED');
  return null;
end $$;

-- A started fulfillment/payment is historical evidence.  Rewriting its source
-- terms would make the ledger ambiguous, so material amendments are allowed
-- only while every derived obligation is still untouched.
create function command._collaboration_amendment_obligations_pristine(p_agreement uuid)
returns boolean language sql stable set search_path='' as $$
 select not exists(select 1 from public.agreement_payment_events where agreement_id=p_agreement)
    and not exists(select 1 from public.agreement_payment_summaries where agreement_id=p_agreement
      and payment_status not in ('NOT_APPLICABLE','AWAITING_PAYMENT'))
    and not exists(select 1 from public.collaboration_deliverables where agreement_id=p_agreement and deliverable_status<>'AWAITING_DELIVERY')
    and coalesce((select fulfillment_status='OPEN' from public.agreement_fulfillments where agreement_id=p_agreement),true)
$$;

create function command._collaboration_replace_obligations(p_agreement uuid,p_previous jsonb,p_terms jsonb)
returns void language plpgsql set search_path='' as $$
begin
  if p_terms->'deliverables' is distinct from p_previous->'deliverables' then
    delete from public.collaboration_deliverables where agreement_id=p_agreement and deliverable_status='AWAITING_DELIVERY';
    insert into public.collaboration_deliverables(agreement_id,deliverable_type,quantity,due_at,owed_by)
      select p_agreement,x->>'type',(x->>'quantity')::numeric::integer,
        (x->>'due_at')::timestamptz,x->>'owed_by'
      from jsonb_array_elements(p_terms->'deliverables') x;
  end if;
  if p_terms->'compensation' is distinct from p_previous->'compensation' then
    update public.agreement_payment_summaries
    set payment_status=case when p_terms#>>'{compensation,type}'='TFP' and p_terms#>>'{compensation,amount}' is null
      then 'NOT_APPLICABLE'::public.payment_status else 'AWAITING_PAYMENT'::public.payment_status end,
      version=version+1 where agreement_id=p_agreement;
    update public.agreement_fulfillments set due_at=(p_terms#>>'{compensation,due_at}')::timestamptz,
      version=version+1 where agreement_id=p_agreement;
  end if;
end $$;

create function command._collaboration_copy_shifted_amendment_version(p_agreement uuid,p_actor uuid,p_base uuid,p_delta interval)
returns uuid language plpgsql set search_path='' as $$
declare out_id uuid; next_no integer; t jsonb;
begin
 select v.terms into t from public.agreement_versions v where v.id=p_base and v.agreement_id=p_agreement;
 if not found then perform public.raise_command_error('TERMS_VERSION_CHANGED','AMENDMENT_BASE_VERSION_CHANGED'); end if;
 t:=jsonb_set(t,'{model_window}',jsonb_build_object('starts_at',((t#>>'{model_window,starts_at}')::timestamptz+p_delta),'ends_at',((t#>>'{model_window,ends_at}')::timestamptz+p_delta)));
 select coalesce(max(v.version_no),0)+1 into next_no from public.agreement_versions v where v.agreement_id=p_agreement;
 insert into public.agreement_versions(agreement_id,version_no,terms,created_by) values(p_agreement,next_no,t,p_actor) returning id into out_id;
 insert into public.agreement_rights(agreement_version_id,scope,allowed,limits)
   select out_id,scope,allowed,limits from public.agreement_rights where agreement_version_id=p_base;
 return out_id;
end $$;

create function command.collaboration_amend_agreement(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid; aid uuid; expected integer; request_id uuid; replay_key uuid; replay jsonb; a public.collaboration_agreements%rowtype;
  s public.collaboration_sessions%rowtype; c public.castings%rowtype; app public.casting_applications%rowtype; amendment private.collaboration_agreement_amendments%rowtype;
  proposed uuid; signing_party text; terms jsonb; previous_terms jsonb; audit_id uuid;
  swapped boolean:=false; fields text[]:=array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
begin
 actor:=command._require_authenticated_actor('collaboration.amendAgreement');
 if jsonb_typeof(req)<>'object' or not(req ?& fields) or req-fields<>'{}'::jsonb or req->>'command'<>'collaboration.amendAgreement'
   or jsonb_typeof(req->'expected_version')<>'number' or jsonb_typeof(req->'payload')<>'object'
   or not ((req->'payload')-array['terms']='{}'::jsonb or (req->'payload')-array['agreement_version_id']='{}'::jsonb) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_AMENDMENT_REQUEST'); end if;
 aid:=(req->>'aggregate_id')::uuid; expected:=(req->>'expected_version')::integer; request_id:=(req->>'request_id')::uuid; replay_key:=(req->>'idempotency_key')::uuid;
 perform 1 from public.profiles where user_id=actor for no key update; perform command._assert_active_actor(actor); perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
 select * into a from public.collaboration_agreements where id=aid; if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
 select * into c from public.castings where id=a.casting_id for update; select * into s from public.collaboration_sessions where id=a.session_id for update;
 select * into app from public.casting_applications where id=a.application_id for update; perform 1 from public.model_profiles where user_id=a.model_user_id for no key update;
 select * into a from public.collaboration_agreements where id=aid for update;
 replay:=command._idempotency_begin(actor,'collaboration.amendAgreement',replay_key,encode(sha256(convert_to(jsonb_build_array(aid,expected,req->'payload')::text,'UTF8')),'hex')); if replay is not null then return replay; end if;
 signing_party:=command._collaboration_amendment_party(actor,a);
 if a.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
 if s.session_status<>'SCHEDULED' or a.agreement_status<>'CONFIRMED' or a.confirmed_version_id is null
   or s.starts_at<=clock_timestamp() then perform public.raise_command_error('ILLEGAL_TRANSITION','AGREEMENT_CANNOT_BE_AMENDED'); end if;
 if req->'payload' ? 'terms' then
   update private.collaboration_agreement_amendments set status='SUPERSEDED' where agreement_id=a.id and status='AWAITING_APPROVALS';
   proposed:=command._collaboration_write_amendment_version(a.id,actor,req->'payload'->'terms');
   insert into private.collaboration_agreement_amendments(agreement_id,agreement_version_id,base_confirmed_version_id,created_by) values(a.id,proposed,a.confirmed_version_id,actor) returning * into amendment;
 else
   proposed:=(req->'payload'->>'agreement_version_id')::uuid;
   select * into amendment from private.collaboration_agreement_amendments where agreement_id=a.id and agreement_version_id=proposed and status='AWAITING_APPROVALS' for update;
   if not found then perform public.raise_command_error('TERMS_VERSION_CHANGED','AMENDMENT_VERSION_CHANGED'); end if;
 end if;
 insert into public.agreement_signatures(agreement_version_id,party,actor_user_id) values(proposed,signing_party,actor) on conflict(agreement_version_id,party) do nothing;
 if exists(select 1 from public.agreement_signatures z where z.agreement_version_id=proposed group by z.agreement_version_id having count(distinct z.party)=2 and count(distinct z.actor_user_id)=2) then
   if a.confirmed_version_id is distinct from amendment.base_confirmed_version_id then
     perform public.raise_command_error('TERMS_VERSION_CHANGED','AMENDMENT_BASE_VERSION_CHANGED');
   end if;
   select v.terms into terms from public.agreement_versions v where v.id=proposed;
   select v.terms into previous_terms from public.agreement_versions v where v.id=a.confirmed_version_id;
   if (terms->'compensation' is distinct from previous_terms->'compensation'
     or terms->'deliverables' is distinct from previous_terms->'deliverables')
     and not command._collaboration_amendment_obligations_pristine(a.id) then
     perform public.raise_command_error('ILLEGAL_TRANSITION','AMENDMENT_OBLIGATIONS_STARTED');
   end if;
   begin
     update public.model_busy_slots set status='RELEASED' where agreement_id=a.id and status='ACTIVE';
     insert into public.model_busy_slots(agreement_id,model_user_id,period) values(a.id,a.model_user_id,tstzrange((terms#>>'{model_window,starts_at}')::timestamptz,(terms#>>'{model_window,ends_at}')::timestamptz,'[)'));
     perform command._collaboration_replace_obligations(a.id,previous_terms,terms);
     update public.collaboration_agreements set active_version_id=proposed,confirmed_version_id=proposed,version=version+1 where id=a.id returning * into a;
     update private.collaboration_agreement_amendments set status='APPLIED',applied_at=clock_timestamp()
       where id=amendment.id returning * into amendment;
     swapped:=true;
   exception when exclusion_violation then
     perform public.raise_command_error('SLOT_UNAVAILABLE','AMENDMENT_SLOT_UNAVAILABLE');
   end;
 end if;
 audit_id:=command._audit(request_id,actor,'USER','collaboration.amendAgreement','collaboration_agreement',a.id,null,null,'{}'::jsonb,jsonb_build_object('amendment_id',amendment.id,'applied',swapped));
 replay:=jsonb_build_object('request_id',request_id,'entity_id',a.id,'state',case when swapped then 'CONFIRMED' else 'AWAITING_APPROVALS' end,'version',a.version,'next_action',jsonb_build_object('amendment_id',amendment.id,'agreement_version_id',proposed,'status',amendment.status)::text,'audit_event_id',audit_id);
 perform command._outbox('collaboration.agreement_amendment_'||case when swapped then 'applied' else 'proposed' end,'collaboration_agreement',a.id,replay);
 perform command._idempotency_end(actor,'collaboration.amendAgreement',replay_key,replay); return replay;
end $$;

create function command.collaboration_amend_session(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid; sid uuid; expected integer; request_id uuid; replay_key uuid; replay jsonb; s public.collaboration_sessions%rowtype; c public.castings%rowtype;
  amendment private.collaboration_session_amendments%rowtype; a public.collaboration_agreements%rowtype; proposed uuid; base_id uuid; signing_party text; audit_id uuid;
  starts timestamptz; ends timestamptz; ids uuid[]; delta interval; allocations jsonb; terms jsonb; swapped boolean:=false; conflict boolean:=false;
  fields text[]:=array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
begin
 actor:=command._require_authenticated_actor('collaboration.amendSession');
 if jsonb_typeof(req)<>'object' or not(req ?& fields) or req-fields<>'{}'::jsonb or req->>'command'<>'collaboration.amendSession' or jsonb_typeof(req->'expected_version')<>'number' or jsonb_typeof(req->'payload')<>'object'
   or not ((req->'payload')-array['starts_at','ends_at','agreement_ids']='{}'::jsonb or (req->'payload')-array['amendment_id','agreement_id','agreement_version_id']='{}'::jsonb) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SESSION_AMENDMENT_REQUEST'); end if;
 sid:=(req->>'aggregate_id')::uuid; expected:=(req->>'expected_version')::integer; request_id:=(req->>'request_id')::uuid; replay_key:=(req->>'idempotency_key')::uuid;
 perform 1 from public.profiles where user_id=actor for no key update; perform command._assert_active_actor(actor); perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
 select * into s from public.collaboration_sessions where id=sid; if not found then perform public.raise_command_error('NOT_FOUND','COLLABORATION_SESSION_NOT_FOUND'); end if;
 select * into c from public.castings where id=s.casting_id for update; select * into s from public.collaboration_sessions where id=s.id for update;
 replay:=command._idempotency_begin(actor,'collaboration.amendSession',replay_key,encode(sha256(convert_to(jsonb_build_array(sid,expected,req->'payload')::text,'UTF8')),'hex')); if replay is not null then return replay; end if;
 if s.version<>expected or s.session_status<>'SCHEDULED' or s.starts_at<=clock_timestamp() then perform public.raise_command_error('ILLEGAL_TRANSITION','SESSION_CANNOT_BE_AMENDED'); end if;
 if req->'payload' ? 'agreement_ids' then
   if not command._casting_can_write(actor,s.brand_id,s.branch_id) then perform public.raise_command_error('FORBIDDEN_SCOPE','SESSION_AMENDMENT_PERMISSION_REQUIRED'); end if;
   begin starts:=(req->'payload'->>'starts_at')::timestamptz; ends:=(req->'payload'->>'ends_at')::timestamptz; exception when others then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SESSION_WINDOW'); end;
   if starts is null or ends is null or not isfinite(starts) or not isfinite(ends) or ends<=starts or starts<=clock_timestamp() then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SESSION_WINDOW'); end if;
   select array_agg(x::uuid order by x::uuid) into ids from jsonb_array_elements_text(req->'payload'->'agreement_ids') x;
   if ids is null or cardinality(ids)<>cardinality(array(select distinct x from unnest(ids) x))
      or exists(select 1 from public.collaboration_agreements q where q.session_id=s.id and q.agreement_status in ('CONFIRMED','DISPUTED')
          and not q.id=any(ids)) or exists(select 1 from unnest(ids) x where not exists(select 1 from public.collaboration_agreements q where q.id=x and q.session_id=s.id and q.agreement_status in ('CONFIRMED','DISPUTED'))) then
     perform public.raise_command_error('VALIDATION_ERROR','SESSION_AMENDMENT_AGREEMENTS_REQUIRED'); end if;
   update private.collaboration_session_amendments set status='SUPERSEDED' where session_id=s.id and status='AWAITING_APPROVALS';
   delta:=starts-s.starts_at;
   insert into private.collaboration_session_amendments(session_id,starts_at,ends_at,created_by) values(s.id,starts,ends,actor) returning * into amendment;
   perform 1 from public.model_profiles mp join public.collaboration_agreements q on q.model_user_id=mp.user_id
     where q.id=any(ids) order by mp.user_id for no key update of mp;
   for a in select * from public.collaboration_agreements where id=any(ids) order by id for update loop
     if a.model_user_id=actor or not command._collaboration_can_sign(actor,a) then perform public.raise_command_error('ILLEGAL_TRANSITION','SESSION_AMENDMENT_NOT_SIGNABLE'); end if;
     base_id:=a.confirmed_version_id; proposed:=command._collaboration_copy_shifted_amendment_version(a.id,actor,base_id,delta);
     select v.terms into terms from public.agreement_versions v where v.id=proposed;
     if (terms#>>'{model_window,starts_at}')::timestamptz<starts or (terms#>>'{model_window,ends_at}')::timestamptz>ends then perform public.raise_command_error('VALIDATION_ERROR','MODEL_WINDOW_OUTSIDE_SESSION'); end if;
     insert into private.collaboration_session_amendment_agreements(amendment_id,agreement_id,agreement_version_id,base_confirmed_version_id) values(amendment.id,a.id,proposed,base_id);
     insert into public.agreement_signatures(agreement_version_id,party,actor_user_id) values(proposed,'BRAND',actor);
   end loop;
 else
   select * into amendment from private.collaboration_session_amendments where id=(req->'payload'->>'amendment_id')::uuid and session_id=s.id and status='AWAITING_APPROVALS' for update;
   if not found then perform public.raise_command_error('TERMS_VERSION_CHANGED','SESSION_AMENDMENT_CHANGED'); end if;
   select q.agreement_version_id,q.base_confirmed_version_id into proposed,base_id from private.collaboration_session_amendment_agreements q where q.amendment_id=amendment.id and q.agreement_id=(req->'payload'->>'agreement_id')::uuid and q.agreement_version_id=(req->'payload'->>'agreement_version_id')::uuid;
   if not found then perform public.raise_command_error('TERMS_VERSION_CHANGED','AMENDMENT_VERSION_CHANGED'); end if;
   select * into a from public.collaboration_agreements where id=(req->'payload'->>'agreement_id')::uuid;
   signing_party:=command._collaboration_amendment_party(actor,a);
   insert into public.agreement_signatures(agreement_version_id,party,actor_user_id) values(proposed,signing_party,actor) on conflict(agreement_version_id,party) do nothing;
 end if;
 if exists(select 1 from private.collaboration_session_amendment_agreements q where q.amendment_id=amendment.id)
  and not exists(select 1 from private.collaboration_session_amendment_agreements q where q.amendment_id=amendment.id and not exists(select 1 from public.agreement_signatures z where z.agreement_version_id=q.agreement_version_id group by z.agreement_version_id having count(distinct z.party)=2 and count(distinct z.actor_user_id)=2)) then
   -- Re-read the complete occupant set while holding the session lock.  A
   -- proposal may never move a later confirmation/cancellation silently.
   if exists(select 1 from public.collaboration_agreements q where q.session_id=s.id and q.agreement_status in ('CONFIRMED','DISPUTED') and not exists(select 1 from private.collaboration_session_amendment_agreements x where x.amendment_id=amendment.id and x.agreement_id=q.id))
     or exists(select 1 from private.collaboration_session_amendment_agreements x join public.collaboration_agreements q on q.id=x.agreement_id where x.amendment_id=amendment.id and (q.agreement_status not in ('CONFIRMED','DISPUTED') or q.confirmed_version_id is distinct from x.base_confirmed_version_id)) then perform public.raise_command_error('TERMS_VERSION_CHANGED','SESSION_AMENDMENT_CHANGED');
   else begin
     perform 1 from public.model_profiles mp join public.collaboration_agreements q on q.model_user_id=mp.user_id
       join private.collaboration_session_amendment_agreements x on x.agreement_id=q.id
       where x.amendment_id=amendment.id order by mp.user_id for no key update of mp;
     for a in select q.* from public.collaboration_agreements q join private.collaboration_session_amendment_agreements x on x.agreement_id=q.id
       where x.amendment_id=amendment.id order by q.id for update of q loop
       update public.model_busy_slots set status='RELEASED' where agreement_id=a.id and status='ACTIVE';
       select x.agreement_version_id into proposed from private.collaboration_session_amendment_agreements x where x.amendment_id=amendment.id and x.agreement_id=a.id;
       select v.terms into terms from public.agreement_versions v where v.id=proposed;
       insert into public.model_busy_slots(agreement_id,model_user_id,period) values(a.id,a.model_user_id,tstzrange((terms#>>'{model_window,starts_at}')::timestamptz,(terms#>>'{model_window,ends_at}')::timestamptz,'[)'));
       update public.collaboration_agreements set active_version_id=proposed,confirmed_version_id=proposed,version=version+1 where id=a.id;
     end loop;
     select coalesce(jsonb_agg(jsonb_build_object('resource_id',r.resource_id,'units',r.units,'start_at',amendment.starts_at,'end_at',amendment.ends_at) order by r.resource_id),'[]'::jsonb) into allocations from public.session_resource_requirements r where r.session_id=s.id;
     perform command._lock_reservation_source('SESSION_REQUIREMENT',s.id);
     perform command._lock_reservation_scope(array(select distinct resource_id from (select r.resource_id from public.resource_reservations r where r.source_type='SESSION_REQUIREMENT' and r.source_id=s.id and r.reservation_status='ACTIVE' union select r.resource_id from public.session_resource_requirements r where r.session_id=s.id) u order by resource_id));
     if least(s.starts_at,amendment.starts_at)<=clock_timestamp() then
       perform public.raise_command_error('ILLEGAL_TRANSITION','SESSION_CANNOT_BE_AMENDED');
     end if;
     perform command._release_reservations('SESSION_REQUIREMENT',s.id,'RELEASED');
     if jsonb_array_length(allocations)>0 then perform command._reserve_resources(allocations,'CONFIRMED_SESSION',null,'SESSION_REQUIREMENT',s.id); end if;
     update public.collaboration_sessions set starts_at=amendment.starts_at,ends_at=amendment.ends_at,version=version+1 where id=s.id returning * into s;
     update public.castings set starts_at=amendment.starts_at,ends_at=amendment.ends_at,version=version+1 where id=c.id;
     update private.collaboration_session_amendments set status='APPLIED',applied_at=clock_timestamp() where id=amendment.id returning * into amendment; swapped:=true;
   exception when exclusion_violation then conflict:=true; end; end if;
 end if;
 if conflict then perform public.raise_command_error('SLOT_UNAVAILABLE','AMENDMENT_SLOT_UNAVAILABLE'); end if;
 audit_id:=command._audit(request_id,actor,'USER','collaboration.amendSession','collaboration_session',s.id,null,null,'{}'::jsonb,jsonb_build_object('amendment_id',amendment.id,'applied',swapped));
 replay:=jsonb_build_object('request_id',request_id,'entity_id',s.id,'state',case when swapped then 'SCHEDULED' else 'AWAITING_APPROVALS' end,'version',s.version,'next_action',jsonb_build_object('amendment_id',amendment.id,'status',amendment.status)::text,'audit_event_id',audit_id);
 perform command._outbox('collaboration.session_amendment_'||case when swapped then 'applied' else 'proposed' end,'collaboration_session',s.id,replay); perform command._idempotency_end(actor,'collaboration.amendSession',replay_key,replay); return replay;
end $$;

revoke all on function command._collaboration_write_amendment_version(uuid,uuid,jsonb), command._collaboration_amendment_party(uuid,public.collaboration_agreements), command._collaboration_amendment_obligations_pristine(uuid), command._collaboration_replace_obligations(uuid,jsonb,jsonb), command._collaboration_copy_shifted_amendment_version(uuid,uuid,uuid,interval), command.collaboration_amend_agreement(jsonb), command.collaboration_amend_session(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.collaboration_amend_agreement(jsonb),command.collaboration_amend_session(jsonb) to edge_command;
