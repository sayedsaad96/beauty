create table private.safety_appeal_statements (
  case_id uuid primary key references public.moderation_cases(id) on delete cascade,
  statement text not null check (btrim(statement)<>'' and char_length(statement)<=500)
);
alter table private.safety_appeal_statements enable row level security;
revoke all on private.safety_appeal_statements from public,anon,authenticated,service_role,edge_command;

create function authz._admin_safety_appeals()
returns table(case_id uuid,statement text)
language sql stable security definer set search_path='' as $$
  select a.case_id,a.statement from private.safety_appeal_statements a
  where (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
revoke all on function authz._admin_safety_appeals() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_safety_appeals() to authenticated;
create view public.v_admin_safety_appeals with (security_invoker=true) as
select * from authz._admin_safety_appeals();
revoke all on public.v_admin_safety_appeals from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_safety_appeals to authenticated;

-- Report authorization uses the same scoped reads as the booking and
-- collaboration surfaces. The actor is installed from the trusted Edge context.
create function command._safety_user_visible(actor uuid,target uuid)
returns boolean language sql stable set search_path='' as $$
  select actor=target or exists (
    select 1 from private.v_model_directory d
    where d.user_id=target and exists (
      select 1 from public.brand_memberships m
      where m.user_id=actor and m.status='ACTIVE'
        and command._directory_brand_error(actor,m.brand_id) is null
        and not command._directory_blocked(actor,m.brand_id,target)
    )
  ) or exists (
    select 1 from public.service_bookings b
    where (b.client_user_id=target and authz.booking_brand_access(b.id,'BOOKINGS_VIEW'))
      or (b.client_user_id=actor and exists (
        select 1 from public.brand_memberships m where m.brand_id=b.brand_id and m.user_id=target
          and m.member_role='OWNER' and m.status='ACTIVE'
      ))
  ) or exists (
    select 1 from public.collaboration_agreements a
    where (a.model_user_id=target and authz._agreement_reader(a.id))
      or (a.model_user_id=actor and authz._agreement_was_sent(a.id) and exists (
        select 1 from public.brand_memberships m where m.brand_id=a.brand_id and m.user_id=target
          and m.member_role='OWNER' and m.status='ACTIVE'
      ))
  );
$$;

create function command._safety_target_visible(actor uuid,kind text,target uuid)
returns boolean language sql stable set search_path='' as $$
  select coalesce(case kind
    when 'USER' then command._safety_user_visible(actor,target)
    when 'MODEL_PROFILE' then exists (select 1 from public.model_profiles m where m.user_id=target)
      and command._safety_user_visible(actor,target)
    when 'BRAND' then exists (select 1 from public.v_public_brands b where b.id=target)
      or authz.auth_brand_role(target) is not null
      or exists (select 1 from public.service_bookings b where b.brand_id=target and b.client_user_id=actor)
      or exists (select 1 from public.collaboration_agreements a where a.brand_id=target
        and a.model_user_id=actor and authz._agreement_was_sent(a.id))
    when 'PORTFOLIO_ITEM' then exists (select 1 from public.v_public_portfolio l where l.id=target)
    when 'CASTING' then command._casting_model_visible(actor,target)
      or exists (select 1 from public.castings c where c.id=target
        and (authz.auth_brand_can(c.brand_id,c.branch_id,'COLLAB_CASTING_WRITE')
          or authz.auth_brand_can(c.brand_id,c.branch_id,'SIGN_COLLABORATION')))
      or exists (select 1 from authz._model_casting_applications() a where a.casting_id=target)
    when 'SERVICE_REVIEW' then exists (select 1 from public.v_public_service_reviews r where r.id=target)
    when 'COLLAB_REVIEW' then exists (
      select 1 from public.collaboration_reviews r
      where r.id=target and (r.from_user_id=actor or (r.status='PUBLISHED' and authz._agreement_reader(r.agreement_id)))
    )
    when 'BOOKING' then authz.booking_access(target,'BOOKINGS_VIEW')
    when 'SESSION' then exists (
      select 1 from public.collaboration_sessions s where s.id=target
        and (authz.auth_brand_can(s.brand_id,s.branch_id,'COLLAB_CASTING_WRITE')
          or authz.auth_brand_can(s.brand_id,s.branch_id,'SIGN_COLLABORATION'))
    ) or exists (select 1 from authz._session_shared() s where s.session_id=target)
    when 'AGREEMENT' then authz._agreement_reader(target)
    else false end,false);
$$;

create function command.safety_command(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope text := req->>'command';
  actor uuid;
  p jsonb := req->'payload';
  kind text := p->>'target_type';
  target uuid;
  person uuid;
  req_id uuid;
  idem uuid;
  reason text := p->>'reason_code';
  note_text text := nullif(btrim(p->>'note'),'');
  triage_severity public.severity;
  triage_category public.moderation_category;
  subject uuid;
  target_case public.moderation_cases%rowtype;
  case_id uuid;
  output_id uuid;
  state text;
  audit_id uuid;
  result jsonb;
  fields text[];
begin
  fields := case scope
    when 'safety.report' then array['target_type','reason_code','note']
    when 'safety.block' then array['target_type']
    when 'safety.unblock' then array['target_type']
    when 'safety.appeal' then array['note']
    else null end;
  if fields is null then perform public.raise_command_error('FORBIDDEN_SCOPE','SAFETY_COMMAND_NOT_ALLOWED'); end if;
  actor := command._require_authenticated_actor(scope);
  if not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
    or jsonb_typeof(p) is distinct from 'object' or p-fields<>'{}'::jsonb
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string' or req->'expected_version'<>'null'::jsonb
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or (p ? 'note' and (jsonb_typeof(p->'note')<>'string' or char_length(p->>'note')>500)) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_SAFETY_REQUEST');
  end if;
  target := (req->>'aggregate_id')::uuid;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;

  if scope='safety.report' and (
    coalesce(kind,'') not in ('USER','BRAND','MODEL_PROFILE','PORTFOLIO_ITEM','CASTING','SERVICE_REVIEW','COLLAB_REVIEW','BOOKING','SESSION','AGREEMENT')
    or coalesce(reason,'') not in ('IMPERSONATION','UNSAFE_LOCATION','HARASSMENT','MINOR_RISK',
      'RIGHTS_VIOLATION','FAKE_REVIEW','SPAM','OTHER','HOME_VISIT_SAFETY')
    or (reason='HOME_VISIT_SAFETY' and kind<>'BOOKING')
  ) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SAFETY_REPORT'); end if;
  if scope in ('safety.block','safety.unblock')
    and coalesce(kind,'') not in ('USER','MODEL_PROFILE','BRAND') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_BLOCK_TARGET');
  end if;
  if scope='safety.appeal' and note_text is null then
    perform public.raise_command_error('VALIDATION_ERROR','APPEAL_REASON_REQUIRED');
  end if;

  result := command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(jsonb_build_array(target,p)::text,'UTF8')),'hex'));
  perform 1 from public.profiles where user_id=actor for no key update;
  -- Restricted users may appeal their own decisions. The other commands need
  -- an active account, and all commands reject deleted accounts.
  if scope='safety.appeal' then
    if not exists(select 1 from public.profiles profile join auth.users u on u.id=profile.user_id
      where u.id=actor and u.deleted_at is null and profile.account_status in ('ACTIVE','RESTRICTED','SUSPENDED')) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','ACTOR_INACTIVE');
    end if;
  else
    perform command._assert_active_actor(actor);
  end if;
  if result is not null then return result; end if;
  perform command._rate_limit(scope || ':' || actor::text,
    case when scope in ('safety.report','safety.appeal') then 3600 else 60 end,
    case scope when 'safety.report' then 10 when 'safety.appeal' then 5 else 20 end);
  perform set_config('request.jwt.claim.sub',actor::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',actor,'role','authenticated','aal','aal1')::text,true);

  if scope='safety.report' then
    if reason='HOME_VISIT_SAFETY' then
      if not exists(select 1 from public.service_bookings b where b.id=target and b.location_mode='CLIENT_HOME'
        and (b.client_user_id=actor or authz.booking_brand_access(b.id,'BOOKINGS_MANAGE'))) then
        perform public.raise_command_error('NOT_FOUND','HOME_VISIT_REPORT_TARGET_NOT_FOUND');
      end if;
    elsif not command._safety_target_visible(actor,kind,target) then
      perform public.raise_command_error('NOT_FOUND','SAFETY_REPORT_TARGET_NOT_FOUND');
    end if;
    select r.id,r.report_status::text into output_id,state from public.content_reports r
    where r.reporter_user_id=actor and r.target_type=kind and r.target_id=target
    order by r.created_at,r.id limit 1;
    triage_severity := case
      when reason='MINOR_RISK' then 'CRITICAL'::public.severity
      when reason in ('IMPERSONATION','HOME_VISIT_SAFETY','UNSAFE_LOCATION','HARASSMENT','RIGHTS_VIOLATION') then 'HIGH'
      else 'NORMAL' end;
    triage_category := case reason when 'HOME_VISIT_SAFETY' then 'HOME_VISIT_SAFETY'::public.moderation_category
      when 'RIGHTS_VIOLATION' then 'RIGHTS' when 'IMPERSONATION' then 'IMPERSONATION' else 'REPORT' end;
    if triage_severity in ('CRITICAL','HIGH') and not exists (
      select 1 from public.content_reports r join public.moderation_cases c on c.id=r.moderation_case_id
      where r.id=output_id and c.category=triage_category and c.severity<=triage_severity
    ) then
      subject := case kind
        when 'USER' then target
        when 'MODEL_PROFILE' then target
        when 'SERVICE_REVIEW' then (select r.client_user_id from public.service_reviews r where r.id=target)
        when 'COLLAB_REVIEW' then (select r.from_user_id from public.collaboration_reviews r where r.id=target)
        when 'CASTING' then (select c.created_by from public.castings c where c.id=target)
        when 'BRAND' then (select m.user_id from public.brand_memberships m
          where m.brand_id=target and m.status='ACTIVE' and m.member_role='OWNER')
      end;
      insert into public.moderation_cases(case_code,category,severity,target_type,target_id,subject_user_id)
      values ('RPT-' || gen_random_uuid(),triage_category,triage_severity,kind,target,subject)
      returning id into case_id;
    end if;
    if output_id is null then
      insert into public.content_reports(reporter_user_id,target_type,target_id,reason_code,note,moderation_case_id,report_status)
      values (actor,kind,target,reason,note_text,case_id,case when case_id is null then 'SUBMITTED'::public.report_status else 'LINKED_TO_CASE' end)
      returning id,report_status::text into output_id,state;
    elsif case_id is not null then
      update public.content_reports r set reason_code=reason,note=coalesce(note_text,r.note),
        moderation_case_id=case_id,report_status='LINKED_TO_CASE' where r.id=output_id;
      state := 'LINKED_TO_CASE';
    end if;
  elsif scope in ('safety.block','safety.unblock') then
    if kind='BRAND' then
      select m.user_id into person from public.brand_memberships m
      where m.brand_id=target and m.member_role='OWNER' and m.status='ACTIVE';
    else
      person := target;
    end if;
    if person=actor then perform public.raise_command_error('VALIDATION_ERROR','CANNOT_BLOCK_SELF'); end if;
    if scope='safety.block' then
      if person is null or not (
        command._safety_target_visible(actor,kind,target)
        or exists(select 1 from public.user_blocks b where b.blocker_user_id=actor and b.blocked_user_id=person)
      ) then
        perform public.raise_command_error('NOT_FOUND','SAFETY_BLOCK_TARGET_NOT_FOUND');
      end if;
      insert into public.user_blocks(blocker_user_id,blocked_user_id) values (actor,person) on conflict do nothing;
      state := 'BLOCKED';
    else
      delete from public.user_blocks b where b.blocker_user_id=actor and b.blocked_user_id=person;
      state := 'UNBLOCKED';
    end if;
    output_id := target;
  else
    select * into target_case from public.moderation_cases c where c.id=target
      and c.subject_user_id=actor and c.category<>'APPEAL'
      and c.case_status in ('DECIDED','CLOSED') and c.decision_code is not null
    for update;
    if not found then perform public.raise_command_error('NOT_FOUND','APPEAL_DECISION_NOT_FOUND'); end if;
    select c.id,c.case_status::text into output_id,state from public.moderation_cases c
    where c.appeal_of_case_id=target and c.subject_user_id=actor order by c.created_at,c.id limit 1;
    if not found then
      insert into public.moderation_cases(case_code,category,severity,target_type,target_id,subject_user_id,
        appeal_of_case_id)
      values ('APL-' || gen_random_uuid(),'APPEAL','NORMAL',target_case.target_type,target_case.target_id,actor,target)
      returning id,case_status::text into output_id,state;
      insert into private.safety_appeal_statements(case_id,statement) values (output_id,note_text);
    end if;
  end if;

  audit_id := command._audit(req_id,actor,'USER',scope,
    case scope when 'safety.report' then 'content_report' when 'safety.appeal' then 'moderation_appeal' else 'user_block' end,
    output_id,null,null,null,jsonb_build_object('state',state));
  result := jsonb_build_object('request_id',req_id,'entity_id',output_id,'state',state,'version',1,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_SAFETY_REQUEST');
  return null;
end;
$$;

create or replace function authz._model_casting_applications()
returns setof public.casting_applications language sql stable security definer set search_path='' as $$
  select a.* from public.casting_applications a join public.castings c on c.id=a.casting_id
  where (select authz.auth_is_active()) and a.model_user_id=(select auth.uid())
    and not command._directory_blocked(c.created_by,c.brand_id,a.model_user_id)
    and (c.published_at is not null or not exists (
      select 1 from public.collaboration_agreements ag join public.rebook_source_links l on l.new_agreement_id=ag.id
      where ag.application_id=a.id
    ));
$$;

create or replace function authz._brand_casting_applications()
returns setof public.casting_applications language sql stable security definer set search_path='' as $$
  select a.* from public.casting_applications a join public.castings c on c.id=a.casting_id
  where (authz.auth_brand_can(c.brand_id,c.branch_id,'COLLAB_CASTING_WRITE')
    or authz.auth_brand_can(c.brand_id,c.branch_id,'SIGN_COLLABORATION'))
    and not command._directory_blocked((select auth.uid()),c.brand_id,a.model_user_id)
    and not command._directory_blocked(c.created_by,c.brand_id,a.model_user_id);
$$;

revoke all on function command._safety_user_visible(uuid,uuid),command._safety_target_visible(uuid,text,uuid),
  command.safety_command(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.safety_command(jsonb) to edge_command;
