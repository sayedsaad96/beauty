create index moderation_queue_idx on public.moderation_cases(category,severity,created_at,id)
  where case_status not in ('DECIDED','CLOSED');
create index moderation_unassigned_reports_idx on public.content_reports(created_at,id)
  where moderation_case_id is null and report_status='SUBMITTED';
create index moderation_audit_target_idx on public.audit_events(target_id,created_at,id)
  where target_type='moderation_case';
create index moderation_restrictions_case_idx on public.account_restrictions(moderation_case_id)
  where moderation_case_id is not null;

insert into public.app_config(key,value,value_type,description,client_visible)
values ('moderation_sla_hours','{}','object','Draft moderation response hours by category and severity, pending OD-08',false)
on conflict (key) do nothing;

create table private.moderation_content_holds (
  case_id uuid primary key references public.moderation_cases(id),
  target_type text not null check (target_type in ('PORTFOLIO_ITEM','CASTING','SERVICE_REVIEW','COLLAB_REVIEW')),
  target_id uuid not null,
  created_at timestamptz not null default clock_timestamp(),
  released_at timestamptz,
  direct_restore_reason text
);
create unique index moderation_active_content_hold_idx on private.moderation_content_holds(target_type,target_id)
  where released_at is null;
alter table private.moderation_content_holds enable row level security;
revoke all on private.moderation_content_holds from public,anon,authenticated,service_role,edge_command;

-- Derive the subject and all relevant brand conflicts from the target instead
-- of relying solely on the subject recorded by the initial report.
create function private.moderation_target(p_type text,p_id uuid)
returns table(subject_user_id uuid,brand_id uuid,snapshot jsonb)
language sql stable set search_path='' as $$
  select p.user_id,null::uuid,jsonb_build_object('display_name',p.display_name)
    from public.profiles p where p_type='USER' and p.user_id=p_id
  union all
  select m.user_id,null,jsonb_build_object('display_name',m.display_name)
    from public.model_profiles m where p_type='MODEL_PROFILE' and m.user_id=p_id
  union all
  select null,b.id,jsonb_build_object('name',b.name,'slug',b.slug,'status',b.brand_status)
    from public.brands b where p_type='BRAND' and b.id=p_id
  union all
  select null,p.brand_id,jsonb_build_object('title',p.title,'caption',p.caption,'status',p.publish_status)
    from public.portfolio_items p where p_type='PORTFOLIO_ITEM' and p.id=p_id
  union all
  select c.created_by,c.brand_id,jsonb_build_object('title',c.title,'work_type',c.work_type,'status',c.casting_status)
    from public.castings c where p_type='CASTING' and c.id=p_id
  union all
  select r.client_user_id,r.brand_id,jsonb_build_object('rating',r.rating,'body',r.body,'status',r.status)
    from public.service_reviews r where p_type='SERVICE_REVIEW' and r.id=p_id
  union all
  select r.from_user_id,a.brand_id,jsonb_build_object('status',r.status) ||
    case when r.published_at is null then '{}'::jsonb else jsonb_build_object('rating',r.rating,'body',r.body) end
    from public.collaboration_reviews r join public.collaboration_agreements a on a.id=r.agreement_id
    where p_type='COLLAB_REVIEW' and r.id=p_id
  union all
  select b.client_user_id,b.brand_id,null from public.service_bookings b where p_type='BOOKING' and b.id=p_id
  union all
  select null,s.brand_id,null from public.collaboration_sessions s where p_type='SESSION' and s.id=p_id
  union all
  select a.model_user_id,a.brand_id,null from public.collaboration_agreements a where p_type='AGREEMENT' and a.id=p_id;
$$;

create function private.moderation_conflict(p_actor uuid,p_case public.moderation_cases)
returns boolean language sql stable set search_path='' as $$
  select coalesce(p_case.subject_user_id=p_actor,false)
    or exists (
      select 1 from private.moderation_target(p_case.target_type,p_case.target_id) t
      where t.subject_user_id=p_actor or exists (
        select 1 from public.brand_memberships m
        where m.brand_id=t.brand_id and m.user_id=p_actor and m.status='ACTIVE'
      )
    )
    or exists (
      select 1 from public.collaboration_agreements a
      where p_case.target_type='SESSION' and a.session_id=p_case.target_id and a.model_user_id=p_actor
    )
    or exists (
      select 1 from public.content_reports r where r.moderation_case_id=p_case.id and r.reporter_user_id=p_actor
    );
$$;

create function authz._admin_moderation_queue()
returns table(id uuid,entry_type text,category public.moderation_category,severity public.severity,
  status text,target_type text,target_id uuid,assigned_to uuid,version integer,created_at timestamptz,
  sla_due_at timestamptz)
language sql stable security definer set search_path='' as $$
  with queue as (
    select c.id,'CASE'::text as entry_type,c.category,c.severity,c.case_status::text as status,
      c.target_type,c.target_id,c.assigned_to,c.version,c.created_at
    from public.moderation_cases c
    where c.case_status not in ('DECIDED','CLOSED')
    union all
    select r.id,'REPORT','REPORT','NORMAL',r.report_status::text,r.target_type,r.target_id,null,null,r.created_at
    from public.content_reports r
    where r.report_status='SUBMITTED' and r.moderation_case_id is null
  )
  select q.*,case when deadline.hours ~ '^[1-9][0-9]{0,3}$' then q.created_at+make_interval(hours=>deadline.hours::integer) end
  from queue q left join public.app_config cfg on cfg.key='moderation_sla_hours'
  cross join lateral (select cfg.value->q.category::text->>q.severity::text as hours) deadline
  where (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
create view public.v_admin_moderation_queue with (security_invoker=true) as
select * from authz._admin_moderation_queue();
revoke all on public.v_admin_moderation_queue from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_moderation_queue to authenticated;

create function authz._admin_moderation_case_detail(p_case uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object(
    'id',c.id,'case_code',c.case_code,'category',c.category,'severity',c.severity,'status',c.case_status,
    'version',c.version,'created_at',c.created_at,'assigned_to',c.assigned_to,'decided_by',c.decided_by,
    'decided_at',c.decided_at,'decision_code',c.decision_code,'decision_reason',c.decision_reason,
    'target_type',c.target_type,'target_id',c.target_id,'target_snapshot',t.snapshot,
    'appeal_of_case_id',c.appeal_of_case_id,'appeal_statement',appeal.statement,
    'original_decision',case when original.id is not null then jsonb_build_object(
      'decision_code',original.decision_code,'reason',original.decision_reason,'decided_by',original.decided_by) end,
    'content_hidden',exists (select 1 from private.moderation_content_holds h where
      h.target_type=c.target_type and h.target_id=c.target_id and h.released_at is null),
    'reports',coalesce((select jsonb_agg(to_jsonb(r) order by r.created_at,r.id) from (
      select r.id,r.reason_code,r.report_status,r.created_at,true as reporter_masked
      from public.content_reports r where r.moderation_case_id in (c.id,c.appeal_of_case_id)
      order by r.created_at,r.id limit 100
    ) r),'[]'::jsonb),
    'evidence',coalesce((select jsonb_agg(to_jsonb(e) order by e.kind,e.id) from (
      select 'RIGHTS_RECORD' as kind,rights.evidence_id as id,null::text as statement
      from private.portfolio_rights_reports rights where rights.case_id in (c.id,c.appeal_of_case_id)
      union all
      select 'REPORT_STATEMENT',r.id,r.note from (
        select r.id,r.note from public.content_reports r
        where r.moderation_case_id in (c.id,c.appeal_of_case_id) and r.note is not null
        order by r.created_at,r.id limit 100
      ) r
    ) e),'[]'::jsonb),
    'timeline',coalesce((select jsonb_agg(to_jsonb(a) order by a.created_at,a.id) from (
      select a.id,a.action_code,a.actor_user_id,a.reason_code,a.created_at,a.target_id as case_id
      from public.audit_events a where a.target_type='moderation_case' and a.target_id in (c.id,c.appeal_of_case_id)
        and a.actor_kind='ADMIN'
      order by a.created_at desc,a.id desc limit 100
    ) a),'[]'::jsonb)
  )
  from public.moderation_cases c
  left join public.moderation_cases original on original.id=c.appeal_of_case_id
  left join private.safety_appeal_statements appeal on appeal.case_id=c.id
  left join lateral private.moderation_target(c.target_type,c.target_id) t on true
  where c.id=p_case and (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
create function public.admin_moderation_case_detail(p_case uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select authz._admin_moderation_case_detail(p_case);
$$;
revoke all on function authz._admin_moderation_queue(),authz._admin_moderation_case_detail(uuid),
  public.admin_moderation_case_detail(uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_moderation_queue(),authz._admin_moderation_case_detail(uuid),
  public.admin_moderation_case_detail(uuid) to authenticated;

revoke all on function private.moderation_target(text,uuid),private.moderation_conflict(uuid,public.moderation_cases)
  from public,anon,authenticated,service_role,edge_command;

create function private.moderation_casting_application_guard()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform 1 from public.castings where id=new.casting_id for share;
  if exists (select 1 from private.moderation_content_holds h
    where h.target_type='CASTING' and h.target_id=new.casting_id and h.released_at is null) then
    perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_APPLICATIONS_CLOSED');
  end if;
  return new;
end;
$$;
create trigger moderation_casting_application_guard before insert on public.casting_applications
  for each row execute function private.moderation_casting_application_guard();

create function private.moderation_set_content(p_case public.moderation_cases,p_hide boolean)
returns void language plpgsql set search_path='' as $$
declare
  item_id uuid := p_case.target_id;
  agreement_id uuid;
begin
  if not p_hide then
    perform 1 from private.moderation_content_holds h where h.case_id=p_case.id and h.released_at is null for update;
    if not found then
      perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_CONTENT_HOLD_NOT_ACTIVE');
    end if;
  end if;
  case p_case.target_type
    when 'PORTFOLIO_ITEM' then
      -- The withdrawal trigger retires the old generation. Restore only
      -- releases the moderation hold. Publishing anew checks current rights.
      perform pg_advisory_xact_lock(73024002);
      update public.portfolio_items p
      set publish_status=case when p_hide then 'REMOVED_BY_MODERATION'::public.portfolio_publish_status else 'HIDDEN' end,
        version=p.version+1
      where p.id=item_id and ((p_hide and p.publish_status='PUBLISHED')
        or (not p_hide and p.publish_status='REMOVED_BY_MODERATION' and not private.portfolio_asset_blocked(p.media_asset_id)));
    when 'CASTING' then
      perform 1 from public.castings c where c.id=item_id and (not p_hide or c.casting_status='PUBLISHED') for update;
    when 'SERVICE_REVIEW' then
      update public.service_reviews r set status=case when p_hide then 'HIDDEN_BY_MODERATION' else 'PUBLISHED' end
      where r.id=item_id and r.status=case when p_hide then 'PUBLISHED' else 'HIDDEN_BY_MODERATION' end;
    when 'COLLAB_REVIEW' then
      select r.agreement_id into agreement_id from public.collaboration_reviews r where r.id=item_id;
      perform 1 from public.collaboration_agreements a where a.id=agreement_id for update;
      update public.collaboration_reviews r
      set status=case when p_hide then 'HIDDEN_BY_MODERATION'::public.collab_review_status else 'FROZEN_BY_DISPUTE' end
      where r.id=item_id and (p_hide and r.status in ('PUBLISHED','FROZEN_BY_DISPUTE','SUBMITTED_HIDDEN')
        or not p_hide and r.status='HIDDEN_BY_MODERATION');
    else
      perform public.raise_command_error('VALIDATION_ERROR','MODERATION_CONTENT_TARGET_REQUIRED');
  end case;
  if not found then
    perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_CONTENT_STATE_CHANGED');
  end if;
  if p_hide then
    insert into private.moderation_content_holds(case_id,target_type,target_id)
    values (p_case.id,p_case.target_type,item_id) on conflict do nothing;
    if not found then
      perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_CONTENT_ALREADY_HIDDEN');
    end if;
  else
    update private.moderation_content_holds set released_at=clock_timestamp() where case_id=p_case.id;
    if agreement_id is not null then
      perform command._recompute_collab_review_gate(agreement_id,clock_timestamp());
    end if;
  end if;
end;
$$;

-- Reuse the effective restrictions and profile locking used by M9-03. The
-- restriction is attributed to this case, so an appeal can undo just its effect.
create function private.moderation_account_effect(p_actor uuid,p_case public.moderation_cases,
  p_original uuid,p_scope public.restriction_scope,p_reason text)
returns void language plpgsql set search_path='' as $$
declare
  subject uuid := p_case.subject_user_id;
  restriction public.account_restrictions%rowtype;
  checked_at timestamptz;
  deadline timestamptz;
  changed boolean := false;
begin
  if subject is null then
    perform public.raise_command_error('VALIDATION_ERROR','MODERATION_ACCOUNT_SUBJECT_REQUIRED');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('admin.manageStaff',0));
  perform 1 from public.profiles p join auth.users u on u.id=p.user_id and u.deleted_at is null
  where p.user_id=subject for update of p;
  if not found then perform public.raise_command_error('NOT_FOUND','ACCOUNT_NOT_FOUND'); end if;
  if subject=p_actor or (p_scope is not null and exists (
    select 1 from public.admin_staff_memberships s where s.user_id=subject and s.status='ACTIVE'
  )) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','ACCOUNT_MODERATION_TARGET_PROTECTED');
  end if;

  checked_at := clock_timestamp();
  if p_original is not null then
    select * into restriction from public.account_restrictions r
    where r.moderation_case_id=p_original and r.subject_type='USER' and r.subject_id=subject
    order by r.created_at,r.id limit 1 for update;
    if not found then
      perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_ORIGINAL_EFFECT_NOT_FOUND');
    end if;
    if p_scope='ACCOUNT' then
      perform public.raise_command_error('VALIDATION_ERROR','MODERATION_APPEAL_SCOPE_NOT_ALLOWED');
    end if;
    deadline := restriction.ends_at;
    if restriction.starts_at<=checked_at and coalesce(restriction.ends_at,'infinity')>checked_at then
      update public.account_restrictions r
      set ends_at=greatest(checked_at,restriction.starts_at+interval '1 microsecond') where r.id=restriction.id;
      changed := true;
    elsif p_scope is not null then
      perform public.raise_command_error('ILLEGAL_TRANSITION','ACCOUNT_RESTRICTION_NOT_ACTIVE');
    end if;
  end if;
  if p_scope is not null then
    checked_at := clock_timestamp();
    if deadline is not null and deadline<=checked_at then
      perform public.raise_command_error('ILLEGAL_TRANSITION','ACCOUNT_RESTRICTION_NOT_ACTIVE');
    end if;
    if command._account_scope_restricted(subject,p_scope,checked_at) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','ACCOUNT_SCOPE_ALREADY_RESTRICTED');
    end if;
    insert into public.account_restrictions(subject_type,subject_id,scope,reason_code,starts_at,ends_at,moderation_case_id,created_by)
    values ('USER',subject,p_scope,p_reason,checked_at,deadline,p_case.id,p_actor);
    changed := true;
  end if;
  if changed then
    update public.profiles p set version=p.version+1 where p.user_id=subject;
  end if;
end;
$$;

revoke all on function private.moderation_casting_application_guard(),
  private.moderation_set_content(public.moderation_cases,boolean),
  private.moderation_account_effect(uuid,public.moderation_cases,uuid,public.restriction_scope,text)
  from public,anon,authenticated,service_role,edge_command;

create or replace function authz._my_moderation_decisions()
returns table(id uuid,case_code text,decision_code text,decision_reason text,decided_at timestamptz)
language sql stable security definer set search_path='' as $$
  select c.id,c.case_code,
    case when h.direct_restore_reason is not null then 'RESTORE_CONTENT' else c.decision_code end,
    coalesce(h.direct_restore_reason,c.decision_reason),
    case when h.direct_restore_reason is not null then h.released_at else c.decided_at end
  from public.moderation_cases c left join private.moderation_content_holds h on h.case_id=c.id
  where c.subject_user_id=(select auth.uid())
    and c.case_status in ('CHANGES_REQUESTED','DECIDED','CLOSED') and c.decision_code is not null;
$$;

create function authz._my_moderation_appeal_routes()
returns table(id uuid,appeal_case_id uuid,appeal_status public.moderation_case_status,appeal_command text)
language sql stable security definer set search_path='' as $$
  select c.id,appeal.id,appeal.case_status,
    case when appeal.id is null and h.direct_restore_reason is null then 'safety.appeal' end
  from public.moderation_cases c
  left join private.moderation_content_holds h on h.case_id=c.id
  left join lateral (
    select a.id,a.case_status from public.moderation_cases a
    where a.appeal_of_case_id=c.id and a.subject_user_id=c.subject_user_id
    order by a.created_at,a.id limit 1
  ) appeal on true
  where c.subject_user_id=(select auth.uid()) and c.category<>'APPEAL'
    and c.case_status in ('DECIDED','CLOSED') and c.decision_code is not null;
$$;
revoke all on function authz._my_moderation_appeal_routes() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._my_moderation_appeal_routes() to authenticated;
create or replace view public.v_my_moderation_decisions with (security_invoker=true) as
select d.*,r.appeal_case_id,r.appeal_status,r.appeal_command
from authz._my_moderation_decisions() d left join authz._my_moderation_appeal_routes() r on r.id=d.id;

create function private.moderation_notify_subject(p_case public.moderation_cases,p_event text)
returns void language plpgsql set search_path='' as $$
declare
  event_id uuid;
begin
  if p_case.subject_user_id is null then return; end if;
  event_id := command._outbox(p_event,'moderation_case',p_case.id,'{}');
  insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
  select profile.user_id,event_id,'SAFETY_ALERT','safety_case_decided','moderation_decision',p_case.id
  from public.profiles profile join auth.users u on u.id=profile.user_id and u.deleted_at is null
  where profile.user_id=p_case.subject_user_id and profile.account_status in ('ACTIVE','RESTRICTED','SUSPENDED');
end;
$$;

create function command._moderation_action(req jsonb,p_command text)
returns jsonb language plpgsql set search_path='' as $$
declare
  actor uuid := command._require_admin(p_command,'MODERATION_DECIDE',true);
  p jsonb := req->'payload';
  report_entry boolean := p_command='admin.assignCase' and p->>'target_type'='REPORT';
  aggregate_id uuid;
  expected integer;
  req_id uuid;
  idem uuid;
  c public.moderation_cases%rowtype;
  original public.moderation_cases%rowtype;
  report public.content_reports%rowtype;
  report_subject uuid;
  assignee uuid;
  decision text := p->>'decision';
  content_action text := p->>'action';
  reason text := p->>'reason_code';
  explanation text := btrim(p->>'reason_text');
  account_scope public.restriction_scope;
  restriction_decision boolean;
  next_status public.moderation_case_status := 'DECIDED';
  prior_status public.moderation_case_status;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from p_command or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or (report_entry and req->'expected_version' is distinct from 'null'::jsonb)
    or (not coalesce(report_entry,false) and (jsonb_typeof(req->'expected_version') is distinct from 'number'
      or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,9}$')) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODERATION_REQUEST');
  end if;
  aggregate_id := (req->>'aggregate_id')::uuid;
  expected := (req->>'expected_version')::integer;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;

  if p_command='admin.assignCase' then
    if coalesce(p->>'target_type','') not in ('CASE','REPORT') or p-array['target_type','assignee_id']<>'{}'
      or (p ? 'assignee_id' and jsonb_typeof(p->'assignee_id') is distinct from 'string') then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODERATION_REQUEST');
    end if;
    assignee := coalesce((p->>'assignee_id')::uuid,actor);
  else
    if reason is null or reason !~ '^[A-Z][A-Z0-9_]{2,63}$'
      or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(explanation) not between 3 and 500 then
      perform public.raise_command_error('VALIDATION_ERROR','MODERATION_REASON_REQUIRED');
    end if;
    if p_command='admin.decideCase' then
      if coalesce(decision,'') not in ('NO_ACTION','HIDE_CONTENT','REQUEST_CHANGES','RESTRICT_SCOPE','SUSPEND_ACCOUNT',
        'ESCALATE','UPHOLD','MODIFY','REVERSE') or p-array['decision','reason_code','reason_text','scope']<>'{}'
        or ((decision in ('RESTRICT_SCOPE','MODIFY')) is distinct from (p ? 'scope')) then
        perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODERATION_DECISION');
      end if;
      if p ? 'scope' then
        account_scope := (p->>'scope')::public.restriction_scope;
        if account_scope is null or account_scope='ACCOUNT' then
          perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESTRICTION_SCOPE');
        end if;
      elsif decision='SUSPEND_ACCOUNT' then
        account_scope := 'ACCOUNT';
      end if;
    elsif coalesce(content_action,'') not in ('HIDE','RESTORE') or p-array['action','reason_code','reason_text']<>'{}' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODERATION_REQUEST');
    end if;
  end if;
  if account_scope is not null or decision='REVERSE' then
    -- Replays check account permission as well when they reverse an account decision.
    if account_scope is not null or exists (
      select 1 from public.moderation_cases appeal join public.moderation_cases source on source.id=appeal.appeal_of_case_id
      where appeal.id=aggregate_id and source.decision_code in ('RESTRICT_SCOPE','SUSPEND_ACCOUNT')
    ) then
      perform command._require_admin(p_command,'ACCOUNT_RESTRICT',true);
    end if;
  end if;
  result := command._idempotency_begin(actor,p_command,idem,encode(sha256(
    convert_to(jsonb_build_array(aggregate_id,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  if report_entry then
    select * into report from public.content_reports r where r.id=aggregate_id for update;
    if not found then perform public.raise_command_error('NOT_FOUND','MODERATION_REPORT_NOT_FOUND'); end if;
    if report.report_status<>'SUBMITTED' or report.moderation_case_id is not null then
      perform public.raise_command_error('VERSION_CONFLICT','MODERATION_REPORT_ALREADY_TRIAGED');
    end if;
    select coalesce(t.subject_user_id,owner.user_id) into report_subject
    from private.moderation_target(report.target_type,report.target_id) t
    left join public.brand_memberships owner on owner.brand_id=t.brand_id and owner.status='ACTIVE' and owner.member_role='OWNER'
      and report.target_type in ('BRAND','PORTFOLIO_ITEM');
    insert into public.moderation_cases(case_code,category,severity,target_type,target_id,subject_user_id)
    values ('RPT-'||gen_random_uuid(),'REPORT','NORMAL',report.target_type,report.target_id,report_subject)
    returning * into c;
    update public.content_reports r set moderation_case_id=c.id,report_status='LINKED_TO_CASE' where r.id=report.id;
  else
    select * into c from public.moderation_cases row where row.id=aggregate_id for update;
    if not found then perform public.raise_command_error('NOT_FOUND','MODERATION_CASE_NOT_FOUND'); end if;
    if c.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','MODERATION_CASE_VERSION_CHANGED'); end if;
  end if;
  prior_status := c.case_status;
  if c.category='APPEAL' then
    select * into original from public.moderation_cases source where source.id=c.appeal_of_case_id;
    if not found or original.case_status not in ('DECIDED','CLOSED') or original.category='APPEAL'
      or original.subject_user_id is distinct from c.subject_user_id or original.target_type<>c.target_type
      or original.target_id<>c.target_id then
      perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_ORIGINAL_DECISION_MISSING');
    end if;
  end if;
  if private.moderation_conflict(actor,c) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','MODERATION_TARGET_CONFLICT');
  end if;

  if p_command='admin.assignCase' then
    if c.case_status not in ('OPEN','IN_REVIEW','CHANGES_REQUESTED','PENDING_SECOND_REVIEW') then
      perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_CASE_NOT_OPEN');
    end if;
    if not exists (select 1 from authz._admin_access(assignee) a where 'MODERATION_DECIDE'=any(a.permissions)
      and 'ACTIVE'=(select profile.account_status::text from public.profiles profile where profile.user_id=assignee))
      or command._account_scope_restricted(assignee,'ACCOUNT',clock_timestamp()) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','MODERATION_ASSIGNEE_NOT_ELIGIBLE');
    end if;
    if private.moderation_conflict(assignee,c) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','MODERATION_TARGET_CONFLICT');
    end if;
    if (c.category='APPEAL' and original.decided_by=assignee)
      or (c.case_status='PENDING_SECOND_REVIEW' and c.decided_by=assignee) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','MODERATION_INDEPENDENT_REVIEW_REQUIRED');
    end if;
    update public.moderation_cases row set assigned_to=assignee,version=row.version+1,
      case_status=case when c.case_status='OPEN' then 'IN_REVIEW'::public.moderation_case_status else c.case_status end
    where row.id=c.id returning * into c;
  else
    if c.category in ('FIRST_CASTING_REVIEW','BRAND_TRUST_REVIEW','OWNERSHIP_RECOVERY')
      or exists(select 1 from private.portfolio_rights_reports rights where rights.case_id=c.id) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_SPECIALIZED_REVIEW_REQUIRED');
    end if;
    if content_action='RESTORE' then
      if c.case_status not in ('DECIDED','CLOSED') or c.decision_code is distinct from 'HIDE_CONTENT'
        or exists (select 1 from public.moderation_cases appeal where appeal.appeal_of_case_id=c.id
          and appeal.case_status not in ('DECIDED','CLOSED')) then
        perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_RESTORE_NOT_ALLOWED');
      end if;
      perform private.moderation_set_content(c,false);
      update private.moderation_content_holds set direct_restore_reason=explanation where case_id=c.id;
      update public.moderation_cases row set version=row.version+1 where row.id=c.id returning * into c;
      perform private.moderation_notify_subject(c,'safety.content_restored');
    else
      if c.case_status not in ('OPEN','IN_REVIEW','CHANGES_REQUESTED','PENDING_SECOND_REVIEW') then
        perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_CASE_NOT_OPEN');
      end if;
      if (c.category='APPEAL' and original.decided_by=actor)
        or (c.case_status='PENDING_SECOND_REVIEW' and c.decided_by=actor) then
        perform public.raise_command_error('FORBIDDEN_SCOPE','MODERATION_INDEPENDENT_REVIEW_REQUIRED');
      end if;
      if content_action='HIDE' then decision := 'HIDE_CONTENT'; end if;
      if ((c.category='APPEAL') is distinct from (decision in ('UPHOLD','MODIFY','REVERSE')))
        and decision<>'ESCALATE' then
        perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODERATION_DECISION');
      end if;
      if decision='ESCALATE' then
        if c.case_status='PENDING_SECOND_REVIEW' then
          perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_ALREADY_ESCALATED');
        end if;
        next_status := 'PENDING_SECOND_REVIEW';
      elsif decision='REQUEST_CHANGES' then
        if c.case_status='CHANGES_REQUESTED' or c.subject_user_id is null then
          perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_CHANGES_NOT_REQUESTABLE');
        end if;
        next_status := 'CHANGES_REQUESTED';
      elsif decision='HIDE_CONTENT' then
        if c.subject_user_id is null then
          select coalesce(t.subject_user_id,owner.user_id) into c.subject_user_id
          from private.moderation_target(c.target_type,c.target_id) t
          left join public.brand_memberships owner on owner.brand_id=t.brand_id
            and owner.status='ACTIVE' and owner.member_role='OWNER' and c.target_type='PORTFOLIO_ITEM';
        end if;
        perform private.moderation_set_content(c,true);
      elsif decision in ('RESTRICT_SCOPE','SUSPEND_ACCOUNT') then
        perform private.moderation_account_effect(actor,c,null,account_scope,reason);
      elsif decision in ('REVERSE','MODIFY') then
        restriction_decision := original.decision_code in ('RESTRICT_SCOPE','SUSPEND_ACCOUNT');
        if restriction_decision then
          perform command._require_admin(p_command,'ACCOUNT_RESTRICT',true);
          perform private.moderation_account_effect(actor,c,original.id,account_scope,reason);
        elsif decision='REVERSE' and original.decision_code='HIDE_CONTENT' then
          if exists (select 1 from private.moderation_content_holds h where h.case_id=original.id and h.released_at is null) then
            perform private.moderation_set_content(original,false);
          end if;
        elsif decision<>'REVERSE' or original.decision_code<>'NO_ACTION' then
          perform public.raise_command_error('ILLEGAL_TRANSITION','MODERATION_APPEAL_EFFECT_UNSUPPORTED');
        end if;
      end if;
      update public.moderation_cases row set case_status=next_status,version=row.version+1,
        subject_user_id=c.subject_user_id,
        decision_code=decision,decision_reason=explanation,decided_at=clock_timestamp(),decided_by=actor,
        second_reviewer_id=case when c.category='APPEAL' or prior_status='PENDING_SECOND_REVIEW' then actor end,
        assigned_to=case when next_status='PENDING_SECOND_REVIEW' then null else c.assigned_to end
      where row.id=c.id returning * into c;
      if next_status='CHANGES_REQUESTED' then perform private.moderation_notify_subject(c,'safety.changes_requested'); end if;
    end if;
  end if;

  audit_id := command._audit(req_id,actor,'ADMIN',p_command,'moderation_case',c.id,reason,explanation,
    jsonb_build_object('status',prior_status),jsonb_strip_nulls(jsonb_build_object('status',c.case_status,
      'decision',decision,'content_action',content_action,'assigned_to',c.assigned_to,'scope',account_scope,
      'report_id',report.id,'appeal_of_case_id',c.appeal_of_case_id)));
  result := jsonb_build_object('request_id',req_id,'entity_id',c.id,'state',c.case_status,
    'version',c.version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,p_command,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_MODERATION_REQUEST');
  return null;
end;
$$;

create function command.admin_assign_case(req jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._moderation_action(req,'admin.assignCase'); $$;
create function command.admin_decide_case(req jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._moderation_action(req,'admin.decideCase'); $$;
create function command.admin_moderate_content(req jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._moderation_action(req,'admin.moderateContent'); $$;
revoke all on function private.moderation_notify_subject(public.moderation_cases,text),command._moderation_action(jsonb,text),
  command.admin_assign_case(jsonb),command.admin_decide_case(jsonb),command.admin_moderate_content(jsonb)
  from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_assign_case(jsonb),command.admin_decide_case(jsonb),command.admin_moderate_content(jsonb)
  to edge_command;
create or replace function command._casting_model_visible(actor uuid, casting_id uuid)
returns boolean language sql stable set search_path = ''
as $$
  select exists (
    select 1 from public.castings c
    join public.model_profiles m on m.user_id = actor and m.status = 'ACTIVE'
    join public.profiles p on p.user_id = actor and p.account_status = 'ACTIVE'
    join auth.users u on u.id = actor and u.deleted_at is null
    where c.id = casting_id and c.casting_status = 'PUBLISHED' and c.starts_at > statement_timestamp()
      and not exists (select 1 from private.moderation_content_holds h
        where h.target_type='CASTING' and h.target_id=c.id and h.released_at is null)
      and command._casting_access_open(c.created_by,c.brand_id)
      and not exists (
        select 1 from public.account_restrictions r where r.subject_type = 'USER' and r.subject_id = actor
          and r.scope in ('ACCOUNT','MODEL_DIRECTORY') and r.starts_at <= statement_timestamp()
          and (r.ends_at is null or r.ends_at > statement_timestamp())
      )
      and (not c.review_required or exists (
        select 1 from private.casting_revision_reviews r where r.casting_id = c.id
          and r.revision = c.revision and r.decision = 'APPROVED'
      ))
      and not command._directory_blocked(c.created_by,c.brand_id,actor)
      and (c.visibility = 'PUBLIC_PROFESSIONAL' or exists (
        select 1 from public.casting_applications a where a.casting_id = c.id
          and a.model_user_id = actor and a.origin = 'INVITED'
          and a.application_status not in ('WITHDRAWN','DECLINED','EXPIRED')
      ))
  );
$$;


