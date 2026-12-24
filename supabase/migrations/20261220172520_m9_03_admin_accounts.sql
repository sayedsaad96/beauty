-- Keep the user's current standing visible without exposing staff identifiers.
revoke select on public.account_restrictions from authenticated;
grant select(id,subject_type,subject_id,scope,reason_code,starts_at,ends_at,created_at)
  on public.account_restrictions to authenticated;

create view public.v_my_account_restrictions with (security_invoker=true) as
select id,scope,reason_code,starts_at,ends_at,created_at from public.account_restrictions;
revoke all on public.v_my_account_restrictions from public,anon,authenticated,service_role,edge_command;
grant select on public.v_my_account_restrictions to authenticated;

create function command._account_scope_restricted(p_user uuid,p_scope public.restriction_scope,p_at timestamptz)
returns boolean language sql stable set search_path='' as $$
  select exists (select 1 from public.account_restrictions r
    where r.subject_type='USER' and r.subject_id=p_user and r.scope=p_scope
      and r.starts_at<=p_at and (r.ends_at is null or r.ends_at>p_at));
$$;
revoke all on function command._account_scope_restricted(uuid,public.restriction_scope,timestamptz)
from public,anon,authenticated,service_role,edge_command;

-- These actions share the established authenticated command guard. A content
-- restriction does not disable hiding existing content or pausing a brand.
create or replace function command._assert_active_actor(p_actor uuid)
returns void language plpgsql security definer set search_path='' as $$
declare
  ctx jsonb := nullif(current_setting('beauty.command_context',true),'')::jsonb;
  action_scope public.restriction_scope;
  checked_at timestamptz := clock_timestamp();
begin
  if not exists (
    select 1 from public.profiles p join auth.users u on u.id=p.user_id
    where p.user_id=p_actor and p.account_status='ACTIVE' and u.deleted_at is null
  ) or command._account_scope_restricted(p_actor,'ACCOUNT',checked_at) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','ACTOR_INACTIVE');
  end if;
  if ctx->>'principal_kind'='authenticated' and ctx->>'actor_id'=p_actor::text then
    action_scope := case ctx->>'scope'
      when 'brand.publish' then 'CONTENT_PUBLISH'::public.restriction_scope
      when 'portfolio.publish' then 'CONTENT_PUBLISH'
      when 'collaboration.confirmAgreement' then 'COLLAB_CONFIRM'
      else null end;
    if action_scope is not null and command._account_scope_restricted(p_actor,action_scope,checked_at) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','ACCOUNT_ACTION_RESTRICTED');
    end if;
  end if;
end;
$$;

create function private.guard_restricted_model_content()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if ((TG_TABLE_NAME='model_portfolio_items' and not (to_jsonb(new)->>'is_hidden')::boolean)
    or (TG_TABLE_NAME='model_open_calls' and (to_jsonb(new)->>'is_active')::boolean))
    and command._account_scope_restricted(new.model_user_id,'CONTENT_PUBLISH',clock_timestamp()) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','ACCOUNT_ACTION_RESTRICTED');
  end if;
  return new;
end;
$$;
create trigger moderation_model_portfolio before insert or update on public.model_portfolio_items
  for each row execute function private.guard_restricted_model_content();
create trigger moderation_model_open_call before insert or update on public.model_open_calls
  for each row execute function private.guard_restricted_model_content();
revoke all on function private.guard_restricted_model_content() from public,anon,authenticated,service_role,edge_command;

create or replace function command._collaboration_ready_to_confirm_at(p_model uuid,p_at timestamptz)
returns boolean language sql stable set search_path='' as $$
  select not command._account_scope_restricted(p_model,'ACCOUNT',p_at)
    and not command._account_scope_restricted(p_model,'COLLAB_CONFIRM',p_at)
    and exists (
      select 1 from public.model_profiles m join public.verification_checks v on v.subject_user_id=m.user_id
      where m.user_id=p_model and m.status='ACTIVE' and m.eligibility_state='ELIGIBLE'
        and v.result='PASSED' and v.checked_at<=p_at and v.expires_at>p_at
        and v.reference_media_version=m.profile_photo_version
        and v.provider='FAKE_LOCAL'
        and current_setting('beauty.seed_environment',true)='local'
        and exists(select 1 from private.local_verification_subjects s where s.user_id=m.user_id)
        and not exists (
          select 1 from public.verification_checks newer
          where newer.subject_user_id=v.subject_user_id
            and newer.reference_media_version=v.reference_media_version
            and newer.result in ('PASSED','FAILED','EXPIRED')
            and (coalesce(newer.checked_at,newer.created_at),newer.id) >
                (coalesce(v.checked_at,v.created_at),v.id)
        )
    );
$$;

-- The inner projection is not an API. Only the authorized, narrow wrappers
-- below can read it. There are no raw phones, addresses or verification data.
create view private.admin_account_projection as
select p.user_id as id,p.display_name,public.ar_normalize(coalesce(p.display_name,'')) as name_norm,
  case when p.phone_e164 is not null then '••••' || right(p.phone_e164,2) end as masked_phone,
  u.phone_confirmed_at is not null and p.phone_e164 is not null as phone_verified,
  case when p.account_status='ACTIVE' and command._account_scope_restricted(p.user_id,'ACCOUNT',statement_timestamp())
    then 'SUSPENDED'::public.account_status
    when p.account_status='ACTIVE' and exists (
      select 1 from public.account_restrictions r where r.subject_type='USER' and r.subject_id=p.user_id
        and r.starts_at<=statement_timestamp() and (r.ends_at is null or r.ends_at>statement_timestamp())
    ) then 'RESTRICTED'::public.account_status else p.account_status end as account_status,
  p.created_at,p.version,p.is_test,
  array(select r.role from public.user_roles r where r.user_id=p.user_id order by r.role) as roles,
  coalesce(coverage.area_ids,'{}'::uuid[]) as area_ids,
  coalesce(coverage.area_search,'') as area_search
from public.profiles p join auth.users u on u.id=p.user_id and u.deleted_at is null
left join lateral (
  select array_agg(a.id order by a.id) as area_ids,string_agg(a.name_norm,' ' order by a.id) as area_search
  from public.areas a where a.id in (
    select m.area_id from public.model_profiles m where m.user_id=p.user_id
    union
    select b.area_id from public.brand_memberships m
    join public.branches b on b.brand_id=m.brand_id and b.status='ACTIVE'
    where m.user_id=p.user_id and m.status='ACTIVE'
    union
    (select b.client_area_id from public.service_bookings b
      where b.client_user_id=p.user_id and b.client_area_id is not null
      order by b.created_at desc,b.id limit 1)
  )
) coverage on true;
revoke all on private.admin_account_projection from public,anon,authenticated,service_role,edge_command;

create function authz._admin_accounts()
returns setof private.admin_account_projection language sql stable security definer set search_path='' as $$
  select p.* from private.admin_account_projection p where (select authz.auth_admin_can('ACCOUNT_RESTRICT'));
$$;

create function authz._admin_account_detail(p_user_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object(
    'account',to_jsonb(p)-array['name_norm','area_search'],
    'restrictions',coalesce((
      select jsonb_agg(to_jsonb(r) order by r.starts_at desc,r.id) from (
        select id,scope,reason_code,starts_at,ends_at from public.account_restrictions
        where subject_type='USER' and subject_id=p.id order by starts_at desc,id limit 50
      ) r
    ),'[]'),
    'brands',coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',b.id,'name',b.name,'status',b.brand_status,'trust_status',b.trust_status,'member_role',m.member_role,
        'branches',(select count(*) from public.branches branch where branch.brand_id=b.id and branch.status='ACTIVE'),
        'services',(select count(*) from public.services s where s.brand_id=b.id and s.is_active),
        'benefit_source',entitlement.value->>'source','benefit_expires_at',entitlement.value->'expires_at'
      ) order by b.name,b.id)
      from public.brand_memberships m join public.brands b on b.id=m.brand_id
      cross join lateral (select command._effective_entitlement(b.id) as value) entitlement
      where m.user_id=p.id and m.status='ACTIVE'
    ),'[]'),
    'model',(
      select jsonb_build_object('status',m.status,'eligibility',m.eligibility_state,'directory_visible',m.directory_visible,
        'verification_status',(
          select case when v.result='PASSED' and v.expires_at<=statement_timestamp() then 'EXPIRED' else v.result::text end
          from public.verification_checks v where v.subject_user_id=p.id and v.reference_media_version=m.profile_photo_version
          order by v.created_at desc,v.id desc limit 1
        ))
      from public.model_profiles m where m.user_id=p.id
    ),
    'booking_counts',coalesce((
      select jsonb_object_agg(b.booking_status,b.total) from (
        select booking_status,count(*) as total from public.service_bookings
        where client_user_id=p.id or created_by_user_id=p.id group by booking_status
      ) b
    ),'{}'),
    'collaboration_counts',coalesce((
      select jsonb_object_agg(a.agreement_status,a.total) from (
        select agreement_status,count(*) as total from public.collaboration_agreements c
        where c.model_user_id=p.id or c.brand_id in (
          select m.brand_id from public.brand_memberships m where m.user_id=p.id and m.status='ACTIVE' and m.member_role='OWNER'
        ) group by agreement_status
      ) a
    ),'{}'),
    'moderation',coalesce((
      select jsonb_agg(to_jsonb(c) order by c.created_at desc,c.id) from (
        select id,case_code,category,severity,case_status,decision_code,appeal_of_case_id,created_at,decided_at
        from public.moderation_cases where subject_user_id=p.id
        order by created_at desc,id limit 50
      ) c
    ),'[]'),
    'audit',coalesce((
      select jsonb_agg(to_jsonb(a) order by a.created_at desc,a.id) from (
        select e.id,e.action_code,e.target_type,e.target_id,e.reason_code,e.created_at from public.audit_events e
        where (e.target_type='account' and e.target_id=p.id) or exists (
          select 1 from public.account_restrictions r where r.subject_type='USER' and r.subject_id=p.id
            and e.target_type='account_restriction' and r.id=e.target_id
        )
        order by e.created_at desc,e.id limit 50
      ) a
    ),'[]')
  )
  from private.admin_account_projection p
  where p.id=p_user_id and (select authz.auth_admin_can('ACCOUNT_RESTRICT'));
$$;
revoke all on function authz._admin_accounts(),authz._admin_account_detail(uuid)
  from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_accounts(),authz._admin_account_detail(uuid) to authenticated;

create view public.v_admin_accounts with (security_invoker=true) as select * from authz._admin_accounts();
revoke all on public.v_admin_accounts from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_accounts to authenticated;

create function public.admin_account_detail(p_user_id uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select authz._admin_account_detail(p_user_id);
$$;
revoke all on function public.admin_account_detail(uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function public.admin_account_detail(uuid) to authenticated;

create function authz._admin_search_accounts(
  p_query text,p_role text,p_area uuid,p_status public.account_status,p_limit integer,p_offset integer
)
returns setof private.admin_account_projection language sql stable security definer set search_path='' as $$
  with search as (select nullif(btrim(left(p_query,120)),'') as term)
  select a.* from private.admin_account_projection a cross join search s
  where (select authz.auth_admin_can('ACCOUNT_RESTRICT'))
    and (p_role is null or p_role=any(a.roles))
    and (p_area is null or p_area=any(a.area_ids))
    and (p_status is null or p_status=a.account_status)
    and (s.term is null or strpos(a.id::text,lower(s.term))=1
      or strpos(a.name_norm,nullif(public.ar_normalize(s.term),''))>0
      or strpos(a.area_search,nullif(public.ar_normalize(s.term),''))>0)
  order by a.created_at desc,a.id
  limit greatest(1,least(coalesce(p_limit,30),100)) offset greatest(0,least(coalesce(p_offset,0),10000));
$$;
revoke all on function authz._admin_search_accounts(text,text,uuid,public.account_status,integer,integer)
  from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_search_accounts(text,text,uuid,public.account_status,integer,integer)
  to authenticated;
create function public.admin_search_accounts(
  p_query text default null,p_role text default null,p_area uuid default null,
  p_status public.account_status default null,p_limit integer default 30,p_offset integer default 0
)
returns setof public.v_admin_accounts language sql stable security invoker set search_path='' as $$
  select * from authz._admin_search_accounts(p_query,p_role,p_area,p_status,p_limit,p_offset);
$$;
revoke all on function public.admin_search_accounts(text,text,uuid,public.account_status,integer,integer)
  from public,anon,authenticated,service_role,edge_command;
grant execute on function public.admin_search_accounts(text,text,uuid,public.account_status,integer,integer) to authenticated;

-- New statements in a still-open transaction must see a committed restriction
-- immediately instead of comparing it with the start of that transaction.
create or replace function authz.auth_is_active()
returns boolean language sql stable security definer set search_path='' as $$
  select exists (
    select 1 from public.profiles p join auth.users u on u.id=p.user_id
    where p.user_id=(select auth.uid()) and p.account_status='ACTIVE' and u.deleted_at is null
  ) and not command._account_scope_restricted((select auth.uid()),'ACCOUNT',statement_timestamp());
$$;
alter policy account_restrictions_read_own_active on public.account_restrictions using (
  subject_type='USER' and subject_id=(select authz.auth_uid())
    and starts_at<=statement_timestamp() and (ends_at is null or ends_at>statement_timestamp())
);

create function command.admin_account_action(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  action text := req->>'command';
  actor uuid;
  p jsonb := req->'payload';
  target uuid;
  expected integer;
  req_id uuid;
  idem uuid;
  reason text := p->>'reason_code';
  explanation text := btrim(p->>'reason_text');
  account public.profiles%rowtype;
  restriction public.account_restrictions%rowtype;
  target_scope public.restriction_scope;
  deadline timestamptz;
  checked_at timestamptz;
  case_id uuid;
  audit_id uuid;
  outcome text;
  result jsonb;
begin
  if coalesce(action,'') not in ('admin.restrictAccount','admin.unrestrictAccount') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','ADMIN_ACCOUNT_COMMAND_REQUIRED');
  end if;
  actor := command._require_admin(action,'ACCOUNT_RESTRICT',true);
  if jsonb_typeof(p) is distinct from 'object' or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'expected_version') is distinct from 'number' or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,9}$'
    or jsonb_typeof(req->'request_id') is distinct from 'string' or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or reason is null or reason !~ '^[A-Z][A-Z0-9_]{2,63}$'
    or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(explanation) not between 3 and 500 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_ACCOUNT_ACTION');
  end if;
  target := (req->>'aggregate_id')::uuid;
  expected := (req->>'expected_version')::int;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  if action='admin.restrictAccount' then
    if p-array['scope','reason_code','reason_text','ends_at']<>'{}'::jsonb
      or jsonb_typeof(p->'scope') is distinct from 'string'
      or (p ? 'ends_at' and jsonb_typeof(p->'ends_at') not in ('string','null')) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESTRICTION_SCOPE');
    end if;
    target_scope := (p->>'scope')::public.restriction_scope;
    deadline := (p->>'ends_at')::timestamptz;
  elsif p-array['restriction_id','reason_code','reason_text']<>'{}'::jsonb
    or jsonb_typeof(p->'restriction_id') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_ACCOUNT_ACTION');
  end if;

  result := command._idempotency_begin(actor,action,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;
  perform pg_advisory_xact_lock(hashtextextended('admin.manageStaff',0));
  select p.* into account from public.profiles p join auth.users u on u.id=p.user_id and u.deleted_at is null
  where p.user_id=target for update of p;
  if not found then perform public.raise_command_error('NOT_FOUND','ACCOUNT_NOT_FOUND'); end if;
  if target=actor or (action='admin.restrictAccount' and exists (
    select 1 from public.admin_staff_memberships s where s.user_id=target and s.status='ACTIVE'
  )) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','ACCOUNT_MODERATION_TARGET_PROTECTED');
  end if;
  if account.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','ACCOUNT_VERSION_CHANGED'); end if;
  checked_at := clock_timestamp();
  if action='admin.restrictAccount' then
    if deadline is not null and (not isfinite(deadline) or deadline<=checked_at) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESTRICTION_EXPIRY');
    end if;
    if command._account_scope_restricted(target,target_scope,checked_at) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','ACCOUNT_SCOPE_ALREADY_RESTRICTED');
    end if;
    insert into public.moderation_cases(case_code,category,severity,target_type,target_id,subject_user_id)
    values ('ACT-'||gen_random_uuid(),'REPORT',
      case when target_scope='ACCOUNT' then 'HIGH'::public.severity else 'MEDIUM' end,'USER',target,target)
    returning id into case_id;
    insert into public.account_restrictions(subject_type,subject_id,scope,reason_code,starts_at,ends_at,moderation_case_id,created_by)
    values ('USER',target,target_scope,reason,checked_at,deadline,case_id,actor) returning * into restriction;
    update public.moderation_cases c set case_status='DECIDED',decided_at=checked_at,decided_by=actor,
      decision_code=case when target_scope='ACCOUNT' then 'SUSPEND_ACCOUNT' else 'RESTRICT_SCOPE' end,
      decision_reason=reason,version=c.version+1 where c.id=case_id;
    outcome := 'RESTRICTED';
  else
    select * into restriction from public.account_restrictions r
    where r.id=(p->>'restriction_id')::uuid and r.subject_type='USER' and r.subject_id=target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','ACCOUNT_RESTRICTION_NOT_FOUND'); end if;
    checked_at := clock_timestamp();
    if restriction.starts_at>checked_at or coalesce(restriction.ends_at,'infinity'::timestamptz)<=checked_at then
      perform public.raise_command_error('ILLEGAL_TRANSITION','ACCOUNT_RESTRICTION_NOT_ACTIVE');
    end if;
    update public.account_restrictions r
    set ends_at=greatest(checked_at,restriction.starts_at+interval '1 microsecond') where r.id=restriction.id
    returning * into restriction;
    case_id := command._outbox('safety.account_restriction_lifted','account_restriction',restriction.id,'{}');
    insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
    values (target,case_id,'SAFETY_ALERT','safety_account_restriction_lifted','account_restriction',restriction.id);
    outcome := 'UNRESTRICTED';
  end if;

  update public.profiles p set version=p.version+1 where p.user_id=target returning * into account;
  audit_id := command._audit(req_id,actor,'ADMIN',action,'account_restriction',restriction.id,reason,explanation,null,
    jsonb_build_object('scope',restriction.scope,'ends_at',restriction.ends_at,'state',outcome));
  result := jsonb_build_object('request_id',req_id,'entity_id',restriction.id,'state',outcome,
    'version',account.version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,action,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_ACCOUNT_ACTION');
  return null;
end;
$$;
revoke all on function command.admin_account_action(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_account_action(jsonb) to edge_command;

create table private.admin_sensitive_reveals (
  audit_event_id uuid primary key,
  actor_id uuid not null,
  account_id uuid not null,
  kind text not null check (kind in ('ACCOUNT_PHONE','VERIFICATION_REFERENCE','CRM_PHONE')),
  resource_id uuid,
  source_revision text not null,
  expires_at timestamptz not null
);
create index admin_sensitive_reveals_expiry_idx on private.admin_sensitive_reveals(expires_at,audit_event_id);
alter table private.admin_sensitive_reveals enable row level security;
revoke all on private.admin_sensitive_reveals from public,anon,authenticated,service_role,edge_command;

create function command.admin_reveal_sensitive(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  action constant text := 'admin.revealSensitive';
  actor uuid := command._require_admin(action,'SENSITIVE_REVEAL',true);
  p jsonb := req->'payload';
  reveal_kind text := p->>'kind';
  target uuid;
  resource uuid;
  req_id uuid;
  idem uuid;
  reason text := p->>'reason_code';
  explanation text := btrim(p->>'reason_text');
  revealed_value text;
  source_revision text;
  reveal private.admin_sensitive_reveals%rowtype;
  result jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' or p-array['kind','resource_id','reason_code','reason_text']<>'{}'::jsonb
    or req->'expected_version' is distinct from 'null'::jsonb
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'request_id') is distinct from 'string' or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or coalesce(reveal_kind,'') not in ('ACCOUNT_PHONE','VERIFICATION_REFERENCE','CRM_PHONE')
    or (reveal_kind='ACCOUNT_PHONE' and p ? 'resource_id')
    or (reveal_kind<>'ACCOUNT_PHONE' and jsonb_typeof(p->'resource_id') is distinct from 'string')
    or reason is null or reason !~ '^[A-Z][A-Z0-9_]{2,63}$'
    or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(explanation) not between 3 and 500 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_SENSITIVE_REVEAL');
  end if;
  target := (req->>'aggregate_id')::uuid;
  resource := (p->>'resource_id')::uuid;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,action,idem,encode(sha256(
    convert_to(jsonb_build_array(target,p)::text,'UTF8')),'hex'));

  if result is not null then
    select * into reveal from private.admin_sensitive_reveals r
    where r.audit_event_id=(result->>'audit_event_id')::uuid and r.actor_id=actor and r.account_id=target
      and r.kind=reveal_kind and r.resource_id is not distinct from resource;
    if not found or reveal.expires_at<=clock_timestamp() then
      perform public.raise_command_error('FORBIDDEN_SCOPE','SENSITIVE_REVEAL_EXPIRED');
    end if;
  else
    perform command._rate_limit(action || ':' || actor::text,60,10);
    delete from private.admin_sensitive_reveals r where r.audit_event_id in (
      select prior.audit_event_id from private.admin_sensitive_reveals prior
      where prior.expires_at<=clock_timestamp() order by prior.expires_at,prior.audit_event_id
      for update skip locked limit 100
    );
  end if;

  if not exists(select 1 from auth.users u where u.id=target and u.deleted_at is null) then
    perform public.raise_command_error('NOT_FOUND','SENSITIVE_RECORD_UNAVAILABLE');
  end if;
  case reveal_kind
    when 'ACCOUNT_PHONE' then
      select p.phone_e164,p.version::text into revealed_value,source_revision
      from public.profiles p where p.user_id=target and p.account_status<>'DELETION_PENDING';
    when 'VERIFICATION_REFERENCE' then
      select v.evidence_ref,v.checked_at::text into revealed_value,source_revision
      from public.verification_checks v where v.id=resource and v.subject_user_id=target and v.checked_at is not null;
    when 'CRM_PHONE' then
      select c.phone_e164,c.version::text into revealed_value,source_revision
      from public.brand_customers c join public.brand_memberships m on m.brand_id=c.brand_id
      where c.id=resource and c.erased_at is null and m.user_id=target and m.member_role='OWNER' and m.status='ACTIVE';
  end case;
  if revealed_value is null or source_revision is null then
    perform public.raise_command_error('NOT_FOUND','SENSITIVE_RECORD_UNAVAILABLE');
  end if;
  if result is not null then
    if reveal.expires_at<=clock_timestamp() or reveal.source_revision is distinct from source_revision then
      perform public.raise_command_error('FORBIDDEN_SCOPE','SENSITIVE_REVEAL_EXPIRED');
    end if;
  else
    reveal.expires_at := clock_timestamp()+interval '60 seconds';
    reveal.audit_event_id := command._audit(req_id,actor,'ADMIN',action,'account',target,reason,
      replace(explanation,revealed_value,'[redacted]'),null,
      jsonb_build_object('kind',reveal_kind,'resource_id',resource,'expires_at',reveal.expires_at));
    insert into private.admin_sensitive_reveals(audit_event_id,actor_id,account_id,kind,resource_id,source_revision,expires_at)
    values (reveal.audit_event_id,actor,target,reveal_kind,resource,source_revision,reveal.expires_at);
    result := jsonb_build_object('request_id',req_id,'entity_id',target,'state','REVEALED',
      'version',1,'next_action',null,'audit_event_id',reveal.audit_event_id);
    perform command._idempotency_end(actor,action,idem,result);
  end if;
  return jsonb_set(result,'{next_action}',to_jsonb(jsonb_build_object(
    'kind',reveal_kind,'value',revealed_value,'expires_at',reveal.expires_at)::text));
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_SENSITIVE_REVEAL');
  return null;
end;
$$;
revoke all on function command.admin_reveal_sensitive(jsonb)
  from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_reveal_sensitive(jsonb) to edge_command;
