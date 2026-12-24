create function command._require_m9_13_owner(p_scope text,p_permission text) returns uuid
language plpgsql set search_path='' as $$
declare actor uuid := command._require_admin(p_scope,p_permission,true);
begin
  if not exists (select 1 from authz._admin_access(actor) a where a.role='OWNER_SUPERADMIN') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','OWNER_REQUIRED');
  end if;
  return actor;
end;
$$;
revoke all on function command._require_m9_13_owner(text,text) from public,anon,authenticated,service_role,edge_command;

-- Enforce independence even if a future operator path writes a review row.
-- Older records with no linked review case predate this workflow.
alter table public.brand_ownership_recovery_requests add constraint recovery_reviewers_independent
check (case_id is null or (
  (first_reviewer_id is null or (first_reviewer_id<>requester_user_id and first_reviewer_id is distinct from owner_at_submission))
  and (second_reviewer_id is null or (first_reviewer_id is not null and second_reviewer_id<>first_reviewer_id
    and second_reviewer_id<>requester_user_id and second_reviewer_id is distinct from owner_at_submission))
)) not valid;

create function authz._admin_recovery_review_queue()
returns table(id uuid,brand_id uuid,case_id uuid,status text,version integer,first_recommendation text,
  review_step text,can_review boolean,evidence_types text[],created_at timestamptz)
language sql stable security definer set search_path='' as $$
  select r.id,r.brand_id,r.case_id,r.status,r.version,r.first_recommendation,s.step,
    s.step is not null and viewer.id<>r.requester_user_id and viewer.id is distinct from r.owner_at_submission
    and viewer.id is distinct from r.first_reviewer_id and not exists (
      select 1 from public.brand_memberships m where m.brand_id=r.brand_id and m.user_id=viewer.id
        and m.member_role='OWNER' and m.status='ACTIVE'
    ),
    array(select e->>'type' from jsonb_array_elements(case when jsonb_typeof(r.evidence_refs)='array'
      then r.evidence_refs else '[]'::jsonb end) e
      where e->>'type' in ('BRAND_OWNERSHIP','PREVIOUS_BRAND_CONTROL','ADDITIONAL_REFERENCE')),
    r.created_at
  from public.brand_ownership_recovery_requests r
  cross join (select auth.uid() as id) viewer
  cross join lateral (select case
    when r.status in ('SUBMITTED','IN_REVIEW') and r.first_reviewer_id is null then 'FIRST'
    when r.status='PENDING_SECOND_REVIEW' and r.first_reviewer_id is not null then 'SECOND'
  end as step) s
  where r.case_id is not null and r.owner_at_submission is not null
    and (select authz.auth_admin_can('RECOVERY_REVIEW') and authz.auth_is_active());
$$;
create view public.v_admin_recovery_review_queue with (security_invoker=true) as
select * from authz._admin_recovery_review_queue();

create table private.withdrawn_founder_batches (
  batch_id uuid primary key,
  withdrawn_at timestamptz not null default clock_timestamp()
);
create table private.editorial_placement_controls (
  id uuid primary key default gen_random_uuid(),
  placement text not null unique check (placement in ('HOME_HERO','HOME_BANNER','COLLECTION')),
  paused boolean not null default false,
  version integer not null default 1 check (version>0)
);
insert into private.editorial_placement_controls(placement) values ('HOME_HERO'),('HOME_BANNER'),('COLLECTION');
alter table private.withdrawn_founder_batches enable row level security;
alter table private.editorial_placement_controls enable row level security;
revoke all on private.withdrawn_founder_batches,private.editorial_placement_controls
from public,anon,authenticated,service_role,edge_command;

create function private.check_founder_batch_open() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if new.invitation_batch_id is null then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended(new.invitation_batch_id::text,913));
  if exists (select 1 from private.withdrawn_founder_batches w where w.batch_id=new.invitation_batch_id) then
    perform public.raise_command_error('ILLEGAL_TRANSITION','FOUNDER_BATCH_WITHDRAWN');
  end if;
  return new;
end;
$$;
create trigger guard_founder_batch before insert or update of invitation_batch_id on public.campaign_invites
for each row execute function private.check_founder_batch_open();

create function private.cms_placement_is_live(p_placement text) returns boolean
language sql stable security definer set search_path='' as $$
  select coalesce((select not c.paused from private.editorial_placement_controls c where c.placement=p_placement),false);
$$;
create policy home_placement_available on public.public_home_projection
as restrictive for select to anon,authenticated
using (private.cms_placement_is_live(placement));

create function authz._admin_emergency_targets()
returns table(id uuid,action text,label text,version integer,status text)
language plpgsql stable security definer set search_path='' as $$
begin
  if not (authz.auth_admin_can('FLAGS_MANAGE') and authz.auth_is_active()) or not exists (
    select 1 from authz._current_admin_access() a where a.role='OWNER_SUPERADMIN'
  ) then return; end if;
  return query
    select i.invitation_batch_id,'WITHDRAW_FOUNDER_BATCH','FOUNDER_BATCH',null::integer,'AVAILABLE'
    from public.campaign_invites i where i.invitation_batch_id is not null
      and not exists (select 1 from private.withdrawn_founder_batches w where w.batch_id=i.invitation_batch_id)
    group by i.invitation_batch_id
    union all
    select i.id,'REVOKE_FOUNDER_INVITE','FOUNDER_INVITE',i.version,i.invite_status::text
    from public.campaign_invites i where i.invite_status<>'REVOKED'
    union all
    select g.id,'REVOKE_PROMO_GRANT','PRO_GRANT',g.version,g.grant_status::text
    from public.promotion_grants g where g.target_type='BRAND' and g.grant_status='ACTIVE' and g.expires_at>now()
    union all
    select c.id,case when c.paused then 'RESUME_CMS_PLACEMENT' else 'PAUSE_CMS_PLACEMENT' end,c.placement,c.version,
      case when c.paused then 'PAUSED' else 'ACTIVE' end
    from private.editorial_placement_controls c
    union all
    select f.id,'DISABLE_FLAG',f.key,f.version,'ENABLED'
    from public.feature_flags f join private.flag_installation i on i.environment=f.environment
    where f.key='model_registration_enabled' and f.enabled
      and private.admin_flag_lock(f,i.environment,private.billing_is_approved()) is null;
end;
$$;
create view public.v_admin_emergency_targets with (security_invoker=true) as select * from authz._admin_emergency_targets();

create function command.admin_emergency_withdraw(req jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.emergencyWithdraw';
  actor uuid := command._require_m9_13_owner(scope,'FLAGS_MANAGE');
  p jsonb := req->'payload';
  action_value text := p->>'action';
  action_reason text := btrim(p->>'reason_text');
  rid uuid;
  idem uuid;
  target uuid;
  expected integer;
  installed_environment text;
  inv public.campaign_invites%rowtype;
  promo public.promotion_grants%rowtype;
  cms private.editorial_placement_controls%rowtype;
  flag public.feature_flags%rowtype;
  brand_id_value uuid;
  audit_target_type text;
  before_state jsonb;
  after_state jsonb;
  next_state text;
  next_version integer;
  removed_count integer;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from scope or jsonb_typeof(p) is distinct from 'object'
    or p-array['action','reason_text']<>'{}' or coalesce(action_value,'') not in (
      'WITHDRAW_FOUNDER_BATCH','REVOKE_FOUNDER_INVITE','REVOKE_PROMO_GRANT','PAUSE_CMS_PLACEMENT','RESUME_CMS_PLACEMENT','DISABLE_FLAG')
    or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(action_reason) not between 1 and 500
    or action_reason !~ '[^[:space:]]' or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_EMERGENCY_ACTION');
  end if;
  if action_value='WITHDRAW_FOUNDER_BATCH' then
    if req->'expected_version' is distinct from 'null'::jsonb then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_EMERGENCY_ACTION');
    end if;
  else
    if jsonb_typeof(req->'expected_version') is distinct from 'number'
      or req->>'expected_version' !~ '^[1-9][0-9]{0,9}$' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_EMERGENCY_ACTION');
    end if;
    expected := (req->>'expected_version')::integer;
  end if;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  target := (req->>'aggregate_id')::uuid;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  case action_value
  when 'WITHDRAW_FOUNDER_BATCH' then
    perform pg_advisory_xact_lock(hashtextextended(target::text,913));
    if not exists (select 1 from public.campaign_invites i where i.invitation_batch_id=target) then
      perform public.raise_command_error('NOT_FOUND','FOUNDER_BATCH_NOT_FOUND');
    end if;
    insert into private.withdrawn_founder_batches(batch_id) values (target) on conflict do nothing;
    if not found then perform public.raise_command_error('ILLEGAL_TRANSITION','FOUNDER_BATCH_WITHDRAWN'); end if;
    update public.campaign_invites i set invite_status='REVOKED',revoked_at=clock_timestamp(),version=i.version+1
      where i.invitation_batch_id=target and i.invite_status<>'REVOKED';
    get diagnostics removed_count = row_count;
    audit_target_type := 'founder_invite_batch';
    next_state := 'REVOKED';
    next_version := 1;
    before_state := jsonb_build_object('state','ACTIVE');
    after_state := jsonb_build_object('affected_invites',removed_count);
  when 'REVOKE_FOUNDER_INVITE' then
    select * into inv from public.campaign_invites i where i.id=target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','FOUNDER_INVITE_NOT_FOUND'); end if;
    if inv.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
    if inv.invite_status='REVOKED' then perform public.raise_command_error('ILLEGAL_TRANSITION','FOUNDER_INVITE_REVOKED'); end if;
    update public.campaign_invites i set invite_status='REVOKED',revoked_at=clock_timestamp(),version=i.version+1
      where i.id=target returning i.version into next_version;
    audit_target_type := 'campaign_invite';
    next_state := 'REVOKED';
    before_state := jsonb_build_object('state',inv.invite_status,'version',inv.version);
  when 'REVOKE_PROMO_GRANT' then
    perform pg_advisory_xact_lock_shared(73024002);
    select g.target_id into brand_id_value from public.promotion_grants g where g.id=target and g.target_type='BRAND';
    if not found then perform public.raise_command_error('NOT_FOUND','PROMO_GRANT_NOT_FOUND'); end if;
    perform 1 from public.brands b where b.id=brand_id_value for no key update;
    select * into promo from public.promotion_grants g where g.id=target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','PROMO_GRANT_NOT_FOUND'); end if;
    if promo.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
    if promo.grant_status<>'ACTIVE' or promo.expires_at<=clock_timestamp() then
      perform public.raise_command_error('ILLEGAL_TRANSITION','PROMO_GRANT_NOT_ACTIVE');
    end if;
    update public.promotion_grants g set grant_status='REVOKED',revoked_by=actor,revoked_reason=action_reason,
      revoked_at=clock_timestamp(),version=g.version+1 where g.id=target returning g.version into next_version;
    audit_target_type := 'promotion_grant';
    next_state := 'REVOKED';
    before_state := jsonb_build_object('state',promo.grant_status,'version',promo.version);
  when 'DISABLE_FLAG' then
    select i.environment into installed_environment from private.flag_installation i where i.singleton for share;
    select * into flag from public.feature_flags f where f.id=target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','FLAG_NOT_FOUND'); end if;
    if flag.key<>'model_registration_enabled' or private.admin_flag_lock(flag,installed_environment,private.billing_is_approved()) is not null then
      perform public.raise_command_error('FORBIDDEN_SCOPE','EMERGENCY_FLAG_NOT_ALLOWED');
    end if;
    if flag.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
    if not flag.enabled then perform public.raise_command_error('ILLEGAL_TRANSITION','FLAG_ALREADY_DISABLED'); end if;
    update public.feature_flags f set enabled=false,version=f.version+1,updated_by=actor,updated_at=clock_timestamp()
      where f.id=target returning f.version into next_version;
    audit_target_type := 'feature_flag';
    next_state := 'DISABLED';
    before_state := jsonb_build_object('state','ENABLED','version',flag.version,'key',flag.key,'environment',flag.environment,'enabled',true);
    after_state := jsonb_build_object('key',flag.key,'environment',flag.environment,'enabled',false);
  else
    select * into cms from private.editorial_placement_controls c where c.id=target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','CMS_PLACEMENT_NOT_FOUND'); end if;
    if cms.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
    if cms.paused=(action_value='PAUSE_CMS_PLACEMENT') then
      perform public.raise_command_error('ILLEGAL_TRANSITION','CMS_PLACEMENT_UNCHANGED');
    end if;
    update private.editorial_placement_controls c set paused=not cms.paused,version=c.version+1
      where c.id=target returning c.version into next_version;
    audit_target_type := 'cms_placement';
    next_state := case when cms.paused then 'ACTIVE' else 'PAUSED' end;
    before_state := jsonb_build_object('state',case when cms.paused then 'PAUSED' else 'ACTIVE' end,
      'version',cms.version,'placement',cms.placement);
    after_state := jsonb_build_object('placement',cms.placement);
  end case;

  audit_id := command._audit(rid,actor,'ADMIN',scope,audit_target_type,target,null,
    regexp_replace(action_reason,'[0-9A-Fa-f]{32}','[redacted]','g'),before_state,
    coalesce(after_state,'{}'::jsonb)||jsonb_build_object('action',action_value,'state',next_state,'version',next_version));
  result := jsonb_build_object('entity_id',target,'request_id',rid,'state',next_state,'version',next_version,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when invalid_text_representation or numeric_value_out_of_range then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_EMERGENCY_ACTION');
  return null;
end;
$$;

revoke all on function authz._admin_recovery_review_queue(),private.check_founder_batch_open(),
  private.cms_placement_is_live(text),authz._admin_emergency_targets(),command.admin_emergency_withdraw(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function private.cms_placement_is_live(text) to anon,authenticated;
grant execute on function authz._admin_recovery_review_queue(),authz._admin_emergency_targets() to authenticated;
grant execute on function command.admin_emergency_withdraw(jsonb) to edge_command;
revoke all on public.v_admin_recovery_review_queue,public.v_admin_emergency_targets from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_recovery_review_queue,public.v_admin_emergency_targets to authenticated;

create or replace function command.admin_review_recovery(req jsonb)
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
  before_state jsonb;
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
  before_state := jsonb_build_object('state',recovery.status,'version',recovery.version);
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
    reason,null,before_state,jsonb_build_object('state',state,'step',review_step,'decision',decision,'version',recovery.version));
  result := jsonb_build_object('request_id',request_id,'entity_id',target,'state',state,
    'version',recovery.version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_RECOVERY_REVIEW');
  return null;
end;
$$;

create or replace function private.admin_audit_snapshot(p_action text,p_state jsonb) returns jsonb
language sql stable set search_path='' as $$
  select case when p_state is null then null else jsonb_strip_nulls(
    jsonb_build_object(
      'version',case when jsonb_typeof(p_state->'version')='number' and p_state->>'version' ~ '^[1-9][0-9]{0,8}$'
        then p_state->'version' end,
      'state', case when p_state->>'state' in ('ACTIVE','PENDING','COMPLETED','EXPIRED','REVOKED',
        'OPEN','IN_REVIEW','DECIDED','CLOSED','APPROVED','REJECTED','SUSPENDED','RETIRED','DRAFT',
        'SUBMITTED','PENDING_SECOND_REVIEW','ENABLED','DISABLED','PAUSED','READY','DOWNLOADED')
        then p_state->>'state' end,
      'status',case when p_state->>'status' in ('ACTIVE','PENDING','PROCESSING','DONE','DEAD','COMPLETED',
        'EXPIRED','REVOKED','OPEN','IN_REVIEW','DECIDED','CLOSED','APPROVED','REJECTED','SUSPENDED','RETIRED','DRAFT','PUBLISHED')
        then p_state->>'status' end
    )
    || case
      when (p_action='admin.setFlag' or p_action='admin.emergencyWithdraw') and p_state->>'key'='model_registration_enabled' then
        jsonb_build_object('key',p_state->>'key',
          'environment',case when p_state->>'environment' in ('dev','staging','prod') then p_state->>'environment' end,
          'enabled',case when jsonb_typeof(p_state->'enabled')='boolean' then p_state->'enabled' end)
      when p_action='admin.setConfig' and exists (select 1 from private.admin_config_policy() p
        where p.key=p_state->>'key' and p.locked_reason is null) then
        jsonb_build_object('key',p_state->>'key',
          'value',case when jsonb_typeof(p_state->'value')='number' then p_state->'value' end)
      when p_action='admin.reviewRecovery' then
        jsonb_build_object(
          'step',case when p_state->>'step' in ('FIRST','SECOND') then p_state->>'step' end,
          'decision',case when p_state->>'decision' in ('APPROVE','REJECT') then p_state->>'decision' end)
      when p_action='admin.emergencyWithdraw' then
        jsonb_build_object(
          'action',case when p_state->>'action' in ('WITHDRAW_FOUNDER_BATCH','REVOKE_FOUNDER_INVITE',
            'REVOKE_PROMO_GRANT','PAUSE_CMS_PLACEMENT','RESUME_CMS_PLACEMENT','DISABLE_FLAG') then p_state->>'action' end,
          'placement',case when p_state->>'placement' in ('HOME_HERO','HOME_BANNER','COLLECTION') then p_state->>'placement' end,
          'affected_invites',case when jsonb_typeof(p_state->'affected_invites')='number' then p_state->'affected_invites' end)
      when p_action in ('admin.exportRestricted','admin.downloadRestrictedExport') then
        jsonb_build_object(
          'kind',case when p_state->>'kind' in ('COUNTS','AUDIT') then p_state->>'kind' end,
          'row_count',case when jsonb_typeof(p_state->'row_count')='number' then p_state->'row_count' end)
      when p_action='admin.retryOutbox' then
        jsonb_build_object('attempts',case when jsonb_typeof(p_state->'attempts')='number' then p_state->'attempts' end)
      else '{}'::jsonb
    end
  ) end;
$$;

create or replace function authz._admin_promo_grant_detail(p_grant uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select to_jsonb(g) || jsonb_build_object('history',coalesce((
    select jsonb_agg(to_jsonb(a) order by a.created_at,a.id) from (
      select a.id,a.action_code,a.actor_user_id,a.reason_text,a.before,a.after,a.created_at
      from public.audit_events a where a.target_type='promotion_grant' and a.target_id=g.id
        and a.action_code in ('admin.grantPromo','admin.extendPromo','admin.revokePromo','admin.emergencyWithdraw')
      order by a.created_at desc,a.id desc limit 100
    ) a
  ),'[]'))
  from authz._admin_promotion_grants() g where g.id=p_grant;
$$;

-- M9-13 restricted exports.  This fragment is appended after the M9-13 owner
-- authorization helper.  Export payloads are deliberately materialized in
-- private storage: neither the Data API nor an audit event may expose them.
create table private.restricted_export_secret (
  singleton boolean primary key default true check (singleton),
  secret bytea not null check (octet_length(secret) = 32),
  created_at timestamptz not null default clock_timestamp()
);
insert into private.restricted_export_secret(singleton,secret)
values (true,extensions.gen_random_bytes(32))
on conflict (singleton) do nothing;

create table private.restricted_exports (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('AUDIT','COUNTS')),
  body jsonb not null check (jsonb_typeof(body)='object'),
  issued_at timestamptz not null default clock_timestamp(),
  expires_at timestamptz not null,
  downloaded_at timestamptz,
  check (expires_at > issued_at and expires_at <= issued_at + interval '10 minutes')
);
create index restricted_exports_expiry_idx on private.restricted_exports(expires_at);
alter table private.restricted_export_secret enable row level security;
alter table private.restricted_exports enable row level security;
revoke all on private.restricted_export_secret,private.restricted_exports
  from public,anon,authenticated,service_role,edge_command;

create function private.restricted_export_signature(p_export uuid,p_owner uuid,p_expires_at timestamptz)
returns text language sql stable security definer set search_path='' as $$
  select encode(extensions.hmac(
    convert_to('restricted-export:' || p_export::text || ':' || p_owner::text || ':' ||
      extract(epoch from p_expires_at)::bigint::text,'UTF8'),secret,'sha256'),'hex')
  from private.restricted_export_secret where singleton;
$$;

create function private.restricted_export_audit_body()
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object('records',coalesce(jsonb_agg(
    jsonb_build_object('date',(r.created_at at time zone 'Africa/Cairo')::date,'actor_kind',r.actor_kind,
      'action_code',r.action_code,'reason_present',r.reason_present)
    order by r.created_at desc),'[]'::jsonb))
  from (
    select a.created_at,a.actor_kind,a.action_code,
      (a.reason_code is not null or a.reason_text is not null) as reason_present
    from public.audit_events a
    where a.created_at >= statement_timestamp()-interval '30 days'
      and a.action_code = any(array[
        'admin.reviewRecovery','admin.restrictAccount','admin.unrestrictAccount',
        'admin.assignCase','admin.decideCase','admin.moderateContent',
        'admin.resolveDispute','admin.resolveBookingDispute','admin.reviewBrandTrust',
        'admin.reviewCasting','admin.retryOutbox','admin.grantPromo','admin.extendPromo',
        'admin.revokePromo','admin.issueFounderInvite','admin.revokeFounderInvite',
        'admin.publishEditorial','admin.archiveEditorial','admin.setFlag','admin.setConfig',
        'admin.emergencyWithdraw','admin.exportRestricted','admin.downloadRestrictedExport'
      ])
    order by a.created_at desc,a.id desc
    limit 500
  ) r;
$$;

create function private.restricted_export_counts_body()
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object('totals',jsonb_build_array(
    jsonb_build_object('metric','audit_events_30d','total',(
      select count(*) from public.audit_events a where a.created_at >= clock_timestamp()-interval '30 days')),
    jsonb_build_object('metric','open_moderation_cases','total',(
      select count(*) from public.moderation_cases c where c.case_status in ('OPEN','IN_REVIEW','PENDING_SECOND_REVIEW'))),
    jsonb_build_object('metric','retention_events_30d','total',(
      select count(*) from private.retention_event_facts f
      where not f.is_test and f.occurred_at >= clock_timestamp()-interval '30 days'))
  ));
$$;

create function authz._admin_restricted_export_preview(p_kind text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
  if not authz._admin_can_read_operations() or not exists (
    select 1 from authz._current_admin_access() a where a.role='OWNER_SUPERADMIN'
  ) then return null; end if;
  if coalesce(p_kind,'') not in ('AUDIT','COUNTS') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESTRICTED_EXPORT_KIND');
  end if;
  if p_kind='AUDIT' then
    return jsonb_build_object('kind','AUDIT','row_count',jsonb_array_length(private.restricted_export_audit_body()->'records'),
      'fields',jsonb_build_array('date','actor_kind','action_code','reason_present'));
  end if;
  return jsonb_build_object('kind','COUNTS','row_count',jsonb_array_length(private.restricted_export_counts_body()->'totals'),
    'fields',jsonb_build_array('metric','total'));
end;
$$;

create function public.admin_restricted_export_preview(p_kind text)
returns jsonb language sql stable security invoker set search_path='' as $$
  select authz._admin_restricted_export_preview(p_kind);
$$;

create function command.admin_export_restricted(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.exportRestricted';
  actor uuid := command._require_m9_13_owner(scope,'AUDIT_READ');
  p jsonb := req->'payload';
  export_kind text := p->>'kind';
  reason_value text := btrim(p->>'reason_text');
  rid uuid;
  idem uuid;
  result jsonb;
  export_id uuid;
  issued timestamptz;
  expires timestamptz;
  export_body jsonb;
  row_count integer;
  audit_id uuid;
begin
  if jsonb_typeof(req) is distinct from 'object'
    or not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
    or req-array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']<>'{}'::jsonb
    or req->>'command' is distinct from scope
    or req->'aggregate_id' is distinct from 'null'::jsonb
    or req->'expected_version' is distinct from 'null'::jsonb
    or jsonb_typeof(p) is distinct from 'object'
    or p-array['kind','reason_text']<>'{}'::jsonb
    or coalesce(export_kind,'') not in ('AUDIT','COUNTS')
    or jsonb_typeof(p->'reason_text') is distinct from 'string'
    or char_length(reason_value) not between 1 and 500 or reason_value !~ '[^[:space:]]'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESTRICTED_EXPORT_REQUEST');
  end if;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(p::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  -- Bound cleanup keeps stale sensitive material from accumulating without a job.
  delete from private.restricted_exports where id in (
    select id from private.restricted_exports where expires_at<=clock_timestamp()
    order by expires_at,id for update skip locked limit 50
  );
  export_body := case export_kind when 'AUDIT' then private.restricted_export_audit_body()
    else private.restricted_export_counts_body() end;
  issued := clock_timestamp();
  expires := issued+interval '10 minutes';
  row_count := jsonb_array_length(coalesce(export_body->'records',export_body->'totals'));
  insert into private.restricted_exports(owner_user_id,kind,body,issued_at,expires_at)
  values(actor,export_kind,export_body,issued,expires) returning id into export_id;
  audit_id := command._audit(rid,actor,'ADMIN',scope,'restricted_export',export_id,null,reason_value,
    null,jsonb_build_object('kind',export_kind,'state','ISSUED','row_count',row_count,'expires_at',expires));
  result := jsonb_build_object('request_id',rid,'entity_id',export_id,'state','ISSUED','version',1,
    'next_action',jsonb_build_object('download_path','/functions/v1/ops-command?export=' || export_id::text ||
      '&signature=' || private.restricted_export_signature(export_id,actor,expires),'expires_at',expires)::text,
    'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when invalid_text_representation then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESTRICTED_EXPORT_REQUEST');
  return null;
end;
$$;

create function command.admin_download_restricted_export(p_export uuid,p_signature text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.downloadRestrictedExport';
  actor uuid := command._require_m9_13_owner(scope,'AUDIT_READ');
  item private.restricted_exports%rowtype;
  expected_signature text;
begin
  if p_export is null or coalesce(p_signature,'') !~ '^[0-9a-f]{64}$' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESTRICTED_EXPORT_DOWNLOAD');
  end if;
  select * into item from private.restricted_exports where id=p_export for update;
  if not found then perform public.raise_command_error('NOT_FOUND','RESTRICTED_EXPORT_NOT_FOUND'); end if;
  if item.owner_user_id is distinct from actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE','RESTRICTED_EXPORT_OWNER_REQUIRED');
  end if;
  if item.expires_at <= clock_timestamp() then
    perform public.raise_command_error('ILLEGAL_TRANSITION','RESTRICTED_EXPORT_EXPIRED');
  end if;
  expected_signature := private.restricted_export_signature(item.id,item.owner_user_id,item.expires_at);
  if extensions.digest(expected_signature,'sha256') is distinct from extensions.digest(p_signature,'sha256') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','RESTRICTED_EXPORT_SIGNATURE_INVALID');
  end if;
  update private.restricted_exports set downloaded_at=clock_timestamp() where id=item.id;
  perform command._audit(gen_random_uuid(),actor,'ADMIN',scope,'restricted_export',item.id,null,null,
    null,jsonb_build_object('kind',item.kind,'state','DOWNLOADED'));
  return item.body;
end;
$$;

revoke all on function private.restricted_export_signature(uuid,uuid,timestamptz),
  private.restricted_export_audit_body(),private.restricted_export_counts_body(),
  authz._admin_restricted_export_preview(text),public.admin_restricted_export_preview(text),command.admin_export_restricted(jsonb),
  command.admin_download_restricted_export(uuid,text)
from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_restricted_export_preview(text),public.admin_restricted_export_preview(text) to authenticated;
grant execute on function command.admin_export_restricted(jsonb),
  command.admin_download_restricted_export(uuid,text) to edge_command;
