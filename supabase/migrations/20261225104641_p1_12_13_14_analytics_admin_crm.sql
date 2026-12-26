-- P1-12, P1-13, P1-14: Advanced Analytics, Admin P1 Governance & CRM P1 (all flag-gated OFF).
-- No Commerce entities.

-- ============================================================================
-- P1-12: Advanced campaign analytics and cohorts (FR-A20, AT-61 P1)
-- Privacy-safe aggregates only; zero promo-as-revenue.
-- ============================================================================
create function authz._admin_p1_campaign_funnels()
returns table (
  campaign_id uuid,
  target_role text,
  invites_claimed bigint,
  activated_count bigint,
  first_action_count bigint,
  week4_retained_count bigint,
  promo_revenue_egp numeric
)
language sql stable security definer set search_path = '' as $$
  select
    ci.campaign_id,
    ci.target_role,
    count(cic.id)::bigint as invites_claimed,
    count(cic.activated_at)::bigint as activated_count,
    0::bigint as first_action_count,
    0::bigint as week4_retained_count,
    0::numeric(10, 2) as promo_revenue_egp
  from public.campaign_invites ci
  left join public.campaign_invite_claims cic on cic.invite_id = ci.id
  left join public.profiles p on p.user_id = cic.user_id
  where (select authz.auth_admin_can('AUDIT_READ'))
    and command._flag_enabled('advanced_analytics')
    and (p.user_id is null or not p.is_test)
  group by ci.campaign_id, ci.target_role;
$$;

revoke all on function authz._admin_p1_campaign_funnels()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._admin_p1_campaign_funnels() to authenticated;

create or replace view public.v_admin_p1_campaign_funnels
with (security_invoker = true, security_barrier = true) as
  select * from authz._admin_p1_campaign_funnels();

revoke all on public.v_admin_p1_campaign_funnels
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_admin_p1_campaign_funnels to authenticated;

-- ============================================================================
-- P1-13: Extra admin roles, dual-approval bulk grants & SSO (FR-A19 P1, AT-60)
-- ============================================================================
create table public.p1_admin_role_capabilities (
  role_code text not null check (role_code in ('CONTENT_MANAGER', 'GROWTH_MARKETER', 'SUPPORT', 'FINANCE_READ')),
  permission_code text not null check (btrim(permission_code) <> ''),
  primary key (role_code, permission_code)
);

insert into public.p1_admin_role_capabilities(role_code, permission_code) values
  ('CONTENT_MANAGER', 'CMS_PUBLISH'),
  ('GROWTH_MARKETER', 'INVITES_MANAGE'),
  ('GROWTH_MARKETER', 'GRANTS_MANAGE'),
  ('SUPPORT', 'AUDIT_READ'),
  ('FINANCE_READ', 'AUDIT_READ')
on conflict do nothing;

create table public.admin_action_requests (
  id uuid primary key default gen_random_uuid(),
  action_type text not null check (action_type in ('BULK_PROMO_GRANT', 'SSO_CONFIG_UPDATE')),
  payload jsonb not null default '{}'::jsonb,
  estimated_cost_egp numeric(10, 2) not null default 0 check (estimated_cost_egp >= 0),
  cost_cap_egp numeric(10, 2) not null check (cost_cap_egp >= 0 and estimated_cost_egp <= cost_cap_egp),
  requested_by uuid not null references public.profiles(user_id),
  approved_by uuid references public.profiles(user_id),
  request_status text not null default 'PENDING_SECOND_APPROVAL'
    check (request_status in ('PENDING_SECOND_APPROVAL', 'APPROVED', 'REJECTED')),
  reason_text text not null check (btrim(reason_text) <> '' and char_length(reason_text) <= 500),
  created_at timestamptz not null default clock_timestamp(),
  check (approved_by is null or approved_by <> requested_by)
);

create index admin_action_requests_requested_by_idx on public.admin_action_requests(requested_by);
create index admin_action_requests_approved_by_idx on public.admin_action_requests(approved_by);

alter table public.p1_admin_role_capabilities enable row level security;
alter table public.admin_action_requests enable row level security;
revoke all on public.p1_admin_role_capabilities, public.admin_action_requests
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function command.admin_request_dual_action(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.requestDualAction';
  actor uuid := command._require_admin(scope, 'GRANTS_MANAGE', true);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  action_kind text := btrim(coalesce(p->>'action_type', ''));
  est_cost numeric(10, 2) := coalesce((p->>'estimated_cost_egp')::numeric, 0);
  cap_cost numeric(10, 2) := coalesce((p->>'cost_cap_egp')::numeric, 0);
  reason text := btrim(coalesce(p->>'reason_text', ''));
  action_payload jsonb := coalesce(p->'action_payload', '{}'::jsonb);
  action_id uuid;
  audit_id uuid;
begin
  if not command._flag_enabled('p1_admin_roles_sso') then
    perform public.raise_command_error('FEATURE_DISABLED', 'P1_ADMIN_ROLES_SSO_DISABLED');
  end if;
  if action_kind not in ('BULK_PROMO_GRANT', 'SSO_CONFIG_UPDATE')
    or reason = '' or est_cost < 0 or cap_cost < 0 or est_cost > cap_cost then
    perform public.raise_command_error('BUDGET_EXCEEDED', 'DUAL_ACTION_INVALID_OR_OVER_CAP');
  end if;
  if action_kind = 'SSO_CONFIG_UPDATE' and coalesce((action_payload->>'totp_required')::boolean, false) is not true then
    perform public.raise_command_error('VALIDATION_ERROR', 'SSO_MUST_KEEP_TOTP_REQUIRED');
  end if;

  insert into public.admin_action_requests(
    action_type, payload, estimated_cost_egp, cost_cap_egp, requested_by, reason_text
  ) values (
    action_kind, action_payload, est_cost, cap_cost, actor, reason
  ) returning id into action_id;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'admin_action_request', action_id,
    null, reason, null,
    jsonb_build_object('action_type', action_kind, 'estimated_cost_egp', est_cost, 'cost_cap_egp', cap_cost)
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', action_id, 'state', 'PENDING_SECOND_APPROVAL',
    'version', 1, 'next_action', 'second_approver_required', 'audit_event_id', audit_id
  );
end;
$$;

create function command.admin_approve_dual_action(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.approveDualAction';
  actor uuid := command._require_admin(scope, 'GRANTS_MANAGE', true);
  action_id uuid := (req->>'aggregate_id')::uuid;
  req_id uuid := (req->>'request_id')::uuid;
  row_data public.admin_action_requests;
  audit_id uuid;
begin
  if not command._flag_enabled('p1_admin_roles_sso') then
    perform public.raise_command_error('FEATURE_DISABLED', 'P1_ADMIN_ROLES_SSO_DISABLED');
  end if;
  select * into row_data from public.admin_action_requests where id = action_id for update;
  if not found or row_data.request_status <> 'PENDING_SECOND_APPROVAL' then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'DUAL_ACTION_NOT_PENDING');
  end if;
  if row_data.requested_by = actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'SELF_APPROVAL_NOT_ALLOWED');
  end if;

  update public.admin_action_requests
  set request_status = 'APPROVED', approved_by = actor
  where id = action_id;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'admin_action_request', action_id,
    null, null,
    jsonb_build_object('request_status', 'PENDING_SECOND_APPROVAL'),
    jsonb_build_object('request_status', 'APPROVED', 'approved_by', actor)
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', action_id, 'state', 'APPROVED',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

-- ============================================================================
-- P1-14: CRM bulk import & consent-based account linking (FR-C06, FR-C02)
-- AT-15, AT-34 extensions. Never auto-links accounts.
-- ============================================================================
create table public.crm_import_batches (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id),
  imported_by uuid not null references public.profiles(user_id),
  purpose_notice_acked boolean not null check (purpose_notice_acked),
  total_rows integer not null check (total_rows >= 0),
  accepted_rows integer not null check (accepted_rows >= 0),
  rejected_rows integer not null check (rejected_rows >= 0),
  created_at timestamptz not null default clock_timestamp()
);

create index crm_import_batches_brand_idx on public.crm_import_batches(brand_id);
create index crm_import_batches_imported_by_idx on public.crm_import_batches(imported_by);

create table public.crm_account_link_requests (
  id uuid primary key default gen_random_uuid(),
  brand_customer_id uuid not null references public.brand_customers(id),
  client_user_id uuid not null references public.profiles(user_id),
  initiated_by text not null check (initiated_by = 'CLIENT'),
  otp_verified_at timestamptz,
  consent_granted boolean not null default false,
  link_status text not null default 'PENDING_OTP' check (link_status in ('PENDING_OTP', 'LINKED', 'REJECTED')),
  created_at timestamptz not null default clock_timestamp()
);

create index crm_link_requests_customer_idx on public.crm_account_link_requests(brand_customer_id);
create index crm_link_requests_client_idx on public.crm_account_link_requests(client_user_id);

alter table public.crm_import_batches enable row level security;
alter table public.crm_account_link_requests enable row level security;
revoke all on public.crm_import_batches, public.crm_account_link_requests
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function command.p1_import_crm_batch(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'crm.importBatch';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  target_brand uuid := (req->>'aggregate_id')::uuid;
  notice_acked boolean := coalesce((p->>'purpose_notice_acked')::boolean, false);
  rows_json jsonb := coalesce(p->'rows', '[]'::jsonb);
  seen_phones text[] := '{}'::text[];
  row_item jsonb;
  phone_val text;
  name_val text;
  total_cnt integer := 0;
  accepted_cnt integer := 0;
  rejected_cnt integer := 0;
  batch_id uuid;
  audit_id uuid;
begin
  if not command._flag_enabled('crm_bulk_import') then
    perform public.raise_command_error('FEATURE_DISABLED', 'CRM_BULK_IMPORT_DISABLED');
  end if;
  if target_brand is null or authz.auth_brand_role(target_brand) not in ('OWNER', 'MANAGER') then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'BRAND_ACCESS_REQUIRED');
  end if;
  if not notice_acked or jsonb_typeof(rows_json) is distinct from 'array' then
    perform public.raise_command_error('VALIDATION_ERROR', 'PURPOSE_NOTICE_AND_ROWS_REQUIRED');
  end if;

  for row_item in select value from jsonb_array_elements(rows_json) loop
    total_cnt := total_cnt + 1;
    phone_val := btrim(coalesce(row_item->>'phone_e164', ''));
    name_val := btrim(coalesce(row_item->>'display_name', ''));
    if name_val = '' or phone_val !~ '^\+201[0125][0-9]{8}$' or phone_val = any(seen_phones) then
      rejected_cnt := rejected_cnt + 1;
    else
      seen_phones := array_append(seen_phones, phone_val);
      insert into public.brand_customers(brand_id, display_name, phone_e164, phone_source, collection_purpose, created_via)
      values (target_brand, name_val, phone_val, 'CSV_IMPORT', 'BOOKING_CRM', 'BUSINESS_APP');
      accepted_cnt := accepted_cnt + 1;
    end if;
  end loop;

  insert into public.crm_import_batches(brand_id, imported_by, purpose_notice_acked, total_rows, accepted_rows, rejected_rows)
  values (target_brand, actor, true, total_cnt, accepted_cnt, rejected_cnt)
  returning id into batch_id;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'crm_import_batch', batch_id,
    null, null, null,
    jsonb_build_object('total_rows', total_cnt, 'accepted_rows', accepted_cnt, 'rejected_rows', rejected_cnt)
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', batch_id, 'state', 'IMPORTED',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

create function command.p1_confirm_crm_account_link(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'crm.confirmAccountLink';
  actor uuid := command._require_authenticated_actor(scope);
  link_req_id uuid := (req->>'aggregate_id')::uuid;
  req_id uuid := (req->>'request_id')::uuid;
  p jsonb := req->'payload';
  consent_ok boolean := coalesce((p->>'consent_granted')::boolean, false);
  link_row public.crm_account_link_requests;
  audit_id uuid;
begin
  if not command._flag_enabled('crm_bulk_import') then
    perform public.raise_command_error('FEATURE_DISABLED', 'CRM_BULK_IMPORT_DISABLED');
  end if;
  select * into link_row from public.crm_account_link_requests where id = link_req_id for update;
  if not found or link_row.client_user_id <> actor or link_row.initiated_by <> 'CLIENT' then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'CLIENT_INITIATED_LINK_REQUIRED');
  end if;
  if link_row.otp_verified_at is null or not consent_ok then
    perform public.raise_command_error('VALIDATION_ERROR', 'OTP_AND_CONSENT_REQUIRED');
  end if;

  update public.crm_account_link_requests
  set consent_granted = true, link_status = 'LINKED'
  where id = link_req_id;

  update public.brand_customers
  set linked_user_id = actor
  where id = link_row.brand_customer_id and linked_user_id is null;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'crm_account_link_request', link_req_id,
    null, null, null, jsonb_build_object('link_status', 'LINKED')
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', link_req_id, 'state', 'LINKED',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

revoke all on function command.admin_request_dual_action(jsonb),
  command.admin_approve_dual_action(jsonb),
  command.p1_import_crm_batch(jsonb),
  command.p1_confirm_crm_account_link(jsonb)
  from public, anon, authenticated, service_role, edge_command, edge_verification;

grant execute on function command.admin_request_dual_action(jsonb),
  command.admin_approve_dual_action(jsonb),
  command.p1_import_crm_batch(jsonb),
  command.p1_confirm_crm_account_link(jsonb)
  to edge_command;
