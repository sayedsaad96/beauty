alter table public.benefit_bundles
  add column revision integer not null default 1 check (revision > 0),
  add column approval_ref text check (char_length(btrim(approval_ref)) between 1 and 500);

-- Record the Owner's OD-11 decision through a reviewed database change.
-- An application session can reference this evidence but cannot record it.
create table private.benefit_bundle_od11_approvals (
  bundle_id uuid primary key references public.benefit_bundles(id),
  limits jsonb not null check (private.valid_benefit_limits(limits)),
  approval_ref text not null check (char_length(btrim(approval_ref)) between 1 and 500),
  decision_date date not null,
  decided_by text not null check (char_length(btrim(decided_by)) between 1 and 200)
);
alter table private.benefit_bundle_od11_approvals enable row level security;
revoke all on private.benefit_bundle_od11_approvals from public,anon,authenticated,service_role,edge_command;

create or replace function private.guard_benefit_bundle() returns trigger
language plpgsql set search_path='' as $$
begin
  if (new.code,new.version) is distinct from (old.code,old.version)
    or (old.status<>'DRAFT' and (new.limits,new.approved_at,new.approval_ref) is distinct from
      (old.limits,old.approved_at,old.approval_ref)) then
    perform public.raise_command_error('ILLEGAL_TRANSITION','BENEFIT_BUNDLE_IMMUTABLE');
  end if;
  if (old.status<>'DRAFT' and new.status='DRAFT') or (old.status='RETIRED' and new.status<>'RETIRED') then
    perform public.raise_command_error('ILLEGAL_TRANSITION','BENEFIT_BUNDLE_STATE_INVALID');
  end if;
  return new;
end;
$$;

create function command._admin_benefit_bundle(req jsonb,p_scope text) returns jsonb
language plpgsql set search_path='' as $$
declare
  actor uuid := command._require_admin(p_scope,'GRANTS_MANAGE',true);
  payload jsonb := req->'payload';
  reason_value text := btrim(payload->>'reason_text');
  bundle_code text := payload->>'code';
  approval_reference text := btrim(payload->>'approval_ref');
  proposed_limits jsonb := payload->'limits';
  draft_write boolean := p_scope='admin.upsertBenefitBundleDraft';
  approve_write boolean := p_scope='admin.approveBenefitBundle';
  create_draft boolean := draft_write and req->'aggregate_id'='null'::jsonb;
  target_id uuid;
  expected integer;
  rid uuid;
  idem uuid;
  plan_id_value uuid;
  mapped_bundle_id uuid;
  selected_bundle public.benefit_bundles%rowtype;
  before_state jsonb;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from p_scope or jsonb_typeof(payload) is distinct from 'object'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or jsonb_typeof(payload->'reason_text') is distinct from 'string' or char_length(reason_value) not between 1 and 500 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
  end if;
  if create_draft then
    if req->'expected_version' is distinct from 'null'::jsonb then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
    end if;
  else
    if jsonb_typeof(req->'aggregate_id') is distinct from 'string'
      or jsonb_typeof(req->'expected_version') is distinct from 'number'
      or req->>'expected_version' !~ '^[1-9][0-9]{0,9}$' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
    end if;
    target_id := (req->>'aggregate_id')::uuid;
    expected := (req->>'expected_version')::integer;
  end if;
  if draft_write then
    if jsonb_typeof(payload->'code') is distinct from 'string' or bundle_code not in ('FREE','PRO')
      or not private.valid_benefit_limits(proposed_limits)
      or payload-array['code','limits','reason_text']<>'{}' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
    end if;
  elsif approve_write then
    if jsonb_typeof(payload->'apply_to_plan') is distinct from 'boolean'
      or (payload ? 'approval_ref' and (jsonb_typeof(payload->'approval_ref') is distinct from 'string'
        or char_length(approval_reference) not between 1 and 500))
      or payload-array['apply_to_plan','approval_ref','reason_text']<>'{}' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
    end if;
  elsif payload-'reason_text'<>'{}' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
  end if;

  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,p_scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target_id,expected,payload)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  if not create_draft then
    select b.code into bundle_code from public.benefit_bundles b where b.id=target_id and b.code in ('FREE','PRO');
    if not found then perform public.raise_command_error('NOT_FOUND','BENEFIT_BUNDLE_NOT_FOUND'); end if;
  end if;
  -- Serialize versions and mapping updates for this plan before locking a bundle.
  select p.id into plan_id_value from public.pricing_plans p
  where p.code=case bundle_code when 'PRO' then 'PROFESSIONAL_PRO' else 'FREE' end and p.status='ACTIVE'
  for update;
  if not found then perform public.raise_command_error('NOT_FOUND','PRICING_PLAN_NOT_FOUND'); end if;
  select e.benefit_bundle_id into mapped_bundle_id from public.plan_entitlements e where e.plan_id=plan_id_value;

  if create_draft then
    insert into public.benefit_bundles(code,version,limits)
    select bundle_code,coalesce(max(b.version),0)+1,proposed_limits
    from public.benefit_bundles b where b.code=bundle_code
    returning * into selected_bundle;
  else
    select * into selected_bundle from public.benefit_bundles b where b.id=target_id for update;
    if not found then perform public.raise_command_error('NOT_FOUND','BENEFIT_BUNDLE_NOT_FOUND'); end if;
    if selected_bundle.revision<>expected then
      perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
    end if;
    before_state := to_jsonb(selected_bundle) || jsonb_build_object('mapped_bundle_id',mapped_bundle_id);
    if draft_write or approve_write then
      if selected_bundle.status<>'DRAFT' then
        perform public.raise_command_error('ILLEGAL_TRANSITION','BENEFIT_BUNDLE_IMMUTABLE');
      end if;
    end if;

    if draft_write then
      if payload->>'code'<>bundle_code then
        perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
      end if;
      update public.benefit_bundles b set limits=proposed_limits,revision=b.revision+1
      where b.id=target_id returning * into selected_bundle;
    elsif approve_write then
      if bundle_code='PRO' then
        perform 1 from private.benefit_bundle_od11_approvals a
        where a.bundle_id=target_id and a.limits=selected_bundle.limits and a.approval_ref=approval_reference
          and a.decision_date<=(statement_timestamp() at time zone 'Africa/Cairo')::date
        for share;
        if not found then
          perform public.raise_command_error('ILLEGAL_TRANSITION','OD11_APPROVAL_REQUIRED');
        end if;
      end if;
      update public.benefit_bundles b
      set status='APPROVED',approved_by=actor,approved_at=clock_timestamp(),
        approval_ref=approval_reference,revision=b.revision+1
      where b.id=target_id returning * into selected_bundle;
      if (payload->>'apply_to_plan')::boolean then
        insert into public.plan_entitlements(plan_id,benefit_bundle_id) values (plan_id_value,target_id)
        on conflict (plan_id) do update set benefit_bundle_id=excluded.benefit_bundle_id;
        mapped_bundle_id := target_id;
      end if;
    else
      if selected_bundle.status='RETIRED' then
        perform public.raise_command_error('ILLEGAL_TRANSITION','BENEFIT_BUNDLE_STATE_INVALID');
      end if;
      if exists (select 1 from public.plan_entitlements e where e.benefit_bundle_id=target_id) then
        perform public.raise_command_error('ILLEGAL_TRANSITION','BENEFIT_BUNDLE_MAPPED');
      end if;
      update public.benefit_bundles b set status='RETIRED',revision=b.revision+1
      where b.id=target_id returning * into selected_bundle;
    end if;
  end if;

  audit_id := command._audit(rid,actor,'ADMIN',p_scope,'benefit_bundle',selected_bundle.id,null,reason_value,before_state,
    to_jsonb(selected_bundle) || jsonb_build_object('mapped_bundle_id',mapped_bundle_id));
  result := jsonb_build_object('request_id',rid,'entity_id',selected_bundle.id,'state',selected_bundle.status,
    'version',selected_bundle.revision,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,p_scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_BENEFIT_BUNDLE_REQUEST');
  return null;
end;
$$;

create function command.admin_upsert_benefit_bundle_draft(req jsonb) returns jsonb
language sql security definer set search_path='' as $$
  select command._admin_benefit_bundle(req,'admin.upsertBenefitBundleDraft');
$$;
create function command.admin_approve_benefit_bundle(req jsonb) returns jsonb
language sql security definer set search_path='' as $$
  select command._admin_benefit_bundle(req,'admin.approveBenefitBundle');
$$;
create function command.admin_retire_benefit_bundle(req jsonb) returns jsonb
language sql security definer set search_path='' as $$
  select command._admin_benefit_bundle(req,'admin.retireBenefitBundle');
$$;
revoke all on function command._admin_benefit_bundle(jsonb,text),command.admin_upsert_benefit_bundle_draft(jsonb),
  command.admin_approve_benefit_bundle(jsonb),command.admin_retire_benefit_bundle(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_upsert_benefit_bundle_draft(jsonb),command.admin_approve_benefit_bundle(jsonb),
  command.admin_retire_benefit_bundle(jsonb) to edge_command;

create function authz._admin_pricing_plans()
returns table(id uuid,code text,audience text,status text,bundle_id uuid,bundle_version integer,
  bundle_status public.benefit_bundle_status,billing_enabled boolean)
language sql stable security definer set search_path='' as $$
  select p.id,p.code,p.audience,p.status,b.id,b.version,b.status,command._flag_enabled('PAID_SUBSCRIPTIONS')
  from public.pricing_plans p left join public.plan_entitlements e on e.plan_id=p.id
  left join public.benefit_bundles b on b.id=e.benefit_bundle_id
  where (select authz.auth_admin_can('GRANTS_MANAGE') and authz.auth_is_active());
$$;

create function authz._admin_benefit_bundles()
returns table(id uuid,code text,version integer,revision integer,status public.benefit_bundle_status,
  limits jsonb,approved_by uuid,approved_at timestamptz,approval_ref text)
language sql stable security definer set search_path='' as $$
  select b.id,b.code,b.version,b.revision,b.status,b.limits,b.approved_by,b.approved_at,b.approval_ref
  from public.benefit_bundles b where b.code in ('FREE','PRO')
    and (select authz.auth_admin_can('GRANTS_MANAGE') and authz.auth_is_active());
$$;

-- Counts current brand usage against a candidate. Existing grants stay pinned to
-- their original version; this projection has no side effects.
create function authz._admin_benefit_bundle_impact(p_bundle uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare
  bundle public.benefit_bundles%rowtype;
  impact jsonb;
begin
  if not (authz.auth_admin_can('GRANTS_MANAGE') and authz.auth_is_active()) then return null; end if;
  select * into bundle from public.benefit_bundles b where b.id=p_bundle and b.code in ('FREE','PRO');
  if not found then return null; end if;
  with compared as (
    select (select count(*) from public.branches b where b.brand_id=brand.id)
        >(bundle.limits->>'branches_max')::int as branches_over,
      (select count(*) from public.brand_memberships m where m.brand_id=brand.id and m.member_role='MANAGER'
        and (m.status='ACTIVE' or (m.status='INVITED' and m.invite_expires_at>now())))
        >(bundle.limits->>'managers_max')::int as managers_over,
      (select count(*) from public.portfolio_items i where i.brand_id=brand.id and i.publish_status='PUBLISHED')
        >(bundle.limits->>'portfolio_published_max')::int as portfolio_over,
      private.brand_castings_this_month(brand.id)>(bundle.limits->>'castings_published_per_month')::int as castings_over
    from public.brands brand
  )
  select jsonb_build_object('bundle_id',bundle.id,'bundle_version',bundle.version,'limits',bundle.limits,
    'brands_above_any_limit',count(*) filter (where branches_over or managers_over or portfolio_over or castings_over),
    'over_limit_counts',jsonb_build_object('branches_max',count(*) filter (where branches_over),
      'managers_max',count(*) filter (where managers_over),
      'portfolio_published_max',count(*) filter (where portfolio_over),
      'castings_published_per_month',count(*) filter (where castings_over))) into impact
  from compared;
  return impact;
end;
$$;
create function public.admin_benefit_bundle_impact(p_bundle uuid) returns jsonb
language sql stable security invoker set search_path='' as $$
  select authz._admin_benefit_bundle_impact(p_bundle);
$$;
create view public.v_admin_pricing_plans with (security_invoker=true) as select * from authz._admin_pricing_plans();
create view public.v_admin_benefit_bundles with (security_invoker=true) as select * from authz._admin_benefit_bundles();
revoke all on public.v_admin_pricing_plans,public.v_admin_benefit_bundles
from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_pricing_plans,public.v_admin_benefit_bundles to authenticated;
revoke all on function authz._admin_pricing_plans(),authz._admin_benefit_bundles(),
  authz._admin_benefit_bundle_impact(uuid),public.admin_benefit_bundle_impact(uuid)
from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_pricing_plans(),authz._admin_benefit_bundles(),
  authz._admin_benefit_bundle_impact(uuid),public.admin_benefit_bundle_impact(uuid) to authenticated;
